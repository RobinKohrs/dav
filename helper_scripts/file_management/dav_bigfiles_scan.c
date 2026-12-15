// Fast scanner for bigfiles (macOS only).
//
// Walks a directory tree with several threads and prints the N largest
// files, biggest first:
//
//   size_bytes <TAB> created YYYY-MM-DD <TAB> modified YYYY-MM-DD <TAB> path
//
// It uses getattrlistbulk(2), which returns the names, sizes and dates of
// all entries of a directory in a few system calls, instead of one stat()
// call per file. That's what makes it several times faster than find or fd.
//
// Usage: dav_bigfiles_scan <directory> <N> [--one-file-system]
// Build: cc -O2 -o dav_bigfiles_scan dav_bigfiles_scan.c

#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/stat.h>
#include <sys/vnode.h>
#include <time.h>
#include <unistd.h>

#ifndef N_THREADS
#define N_THREADS 8
#endif
#define BUFFER_SIZE (256 * 1024)

// --- Queue of directories still to scan --------------------------------------

typedef struct {
  char **paths;
  size_t count, capacity;
  int busy_workers;
  pthread_mutex_t lock;
  pthread_cond_t wake;
} DirQueue;

static DirQueue queue = {
  .lock = PTHREAD_MUTEX_INITIALIZER,
  .wake = PTHREAD_COND_INITIALIZER,
};

static void queue_push(char *path) {
  pthread_mutex_lock(&queue.lock);
  if (queue.count == queue.capacity) {
    queue.capacity = queue.capacity ? queue.capacity * 2 : 1024;
    queue.paths = realloc(queue.paths, queue.capacity * sizeof(char *));
  }
  queue.paths[queue.count++] = path;
  pthread_cond_signal(&queue.wake);
  pthread_mutex_unlock(&queue.lock);
}

// Returns NULL once every directory has been scanned.
static char *queue_pop(void) {
  pthread_mutex_lock(&queue.lock);
  queue.busy_workers--;
  while (queue.count == 0 && queue.busy_workers > 0) {
    pthread_cond_wait(&queue.wake, &queue.lock);
  }
  char *path = NULL;
  if (queue.count > 0) {
    path = queue.paths[--queue.count];
    queue.busy_workers++;
  } else {
    pthread_cond_broadcast(&queue.wake);  // all done, wake the others
  }
  pthread_mutex_unlock(&queue.lock);
  return path;
}

// --- The N largest files so far (a min-heap, smallest on top) ----------------

typedef struct {
  off_t size;
  time_t created, modified;
  char *path;
} File;

static File *largest;
static size_t largest_count, largest_max;
static volatile off_t smallest_kept = -1;  // only bigger files get in
static pthread_mutex_t largest_lock = PTHREAD_MUTEX_INITIALIZER;

static void swap(size_t a, size_t b) {
  File tmp = largest[a];
  largest[a] = largest[b];
  largest[b] = tmp;
}

static void sift_down(size_t i, size_t count) {
  for (;;) {
    size_t smallest = i, left = 2 * i + 1, right = 2 * i + 2;
    if (left < count && largest[left].size < largest[smallest].size) smallest = left;
    if (right < count && largest[right].size < largest[smallest].size) smallest = right;
    if (smallest == i) return;
    swap(i, smallest);
    i = smallest;
  }
}

static void offer_file(off_t size, time_t created, time_t modified,
                       const char *dir, const char *name) {
  if (size <= smallest_kept) return;  // cheap check without locking

  pthread_mutex_lock(&largest_lock);
  if (largest_count < largest_max || size > largest[0].size) {
    size_t len = strlen(dir) + strlen(name) + 2;
    char *path = malloc(len);
    snprintf(path, len, "%s/%s", dir, name);

    if (largest_count < largest_max) {
      size_t i = largest_count++;
      largest[i] = (File){size, created, modified, path};
      while (i > 0 && largest[(i - 1) / 2].size > largest[i].size) {
        swap(i, (i - 1) / 2);
        i = (i - 1) / 2;
      }
    } else {
      free(largest[0].path);
      largest[0] = (File){size, created, modified, path};
      sift_down(0, largest_count);
    }
    if (largest_count == largest_max) smallest_kept = largest[0].size;
  }
  pthread_mutex_unlock(&largest_lock);
}

// --- Scanning ----------------------------------------------------------------

static dev_t root_device;
static int one_file_system;

static void scan_directory(const char *dir, char *buffer) {
  int fd = open(dir[0] ? dir : "/", O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
  if (fd < 0) return;

  struct attrlist request = {
    .bitmapcount = ATTR_BIT_MAP_COUNT,
    .commonattr = ATTR_CMN_RETURNED_ATTRS | ATTR_CMN_NAME | ATTR_CMN_ERROR |
                  ATTR_CMN_DEVID | ATTR_CMN_OBJTYPE | ATTR_CMN_CRTIME |
                  ATTR_CMN_MODTIME,
    .fileattr = ATTR_FILE_DATALENGTH,
  };

  int entries;
  while ((entries = getattrlistbulk(fd, &request, buffer, BUFFER_SIZE, 0)) > 0) {
    char *entry = buffer;
    for (int i = 0; i < entries; i++) {
      char *field = entry;
      uint32_t length;
      memcpy(&length, field, sizeof(length));
      entry += length;
      field += sizeof(uint32_t);

      attribute_set_t returned;
      memcpy(&returned, field, sizeof(returned));
      field += sizeof(attribute_set_t);

      if (returned.commonattr & ATTR_CMN_ERROR) {
        uint32_t error;
        memcpy(&error, field, sizeof(error));
        field += sizeof(uint32_t);
        if (error) continue;
      }

      attrreference_t name_ref;
      memcpy(&name_ref, field, sizeof(name_ref));
      const char *name = field + name_ref.attr_dataoffset;
      field += sizeof(attrreference_t);

      dev_t device = 0;
      if (returned.commonattr & ATTR_CMN_DEVID) {
        memcpy(&device, field, sizeof(device));
        field += sizeof(dev_t);
      }

      fsobj_type_t type = VNON;
      if (returned.commonattr & ATTR_CMN_OBJTYPE) {
        memcpy(&type, field, sizeof(type));
        field += sizeof(fsobj_type_t);
      }

      struct timespec created = {0}, modified = {0};
      if (returned.commonattr & ATTR_CMN_CRTIME) {
        memcpy(&created, field, sizeof(created));
        field += sizeof(struct timespec);
      }
      if (returned.commonattr & ATTR_CMN_MODTIME) {
        memcpy(&modified, field, sizeof(modified));
        field += sizeof(struct timespec);
      }

      if (type == VDIR) {
        if (one_file_system && device != root_device) continue;
        size_t len = strlen(dir) + strlen(name) + 2;
        char *subdir = malloc(len);
        snprintf(subdir, len, "%s/%s", dir, name);
        queue_push(subdir);
      } else if (type == VREG && (returned.fileattr & ATTR_FILE_DATALENGTH)) {
        off_t size;
        memcpy(&size, field, sizeof(size));
        offer_file(size, created.tv_sec, modified.tv_sec, dir, name);
      }
    }
  }
  close(fd);
}

static void *worker(void *unused) {
  (void)unused;
  char *buffer = malloc(BUFFER_SIZE);
  char *dir;
  while ((dir = queue_pop()) != NULL) {
    scan_directory(dir, buffer);
    free(dir);
  }
  free(buffer);
  return NULL;
}

static int by_size_descending(const void *a, const void *b) {
  off_t x = ((const File *)a)->size, y = ((const File *)b)->size;
  return (x < y) - (x > y);
}

static void print_date(time_t t) {
  char text[16] = "unknown";
  struct tm local;
  if (t > 0 && localtime_r(&t, &local)) strftime(text, sizeof(text), "%Y-%m-%d", &local);
  fputs(text, stdout);
}

int main(int argc, char **argv) {
  if (argc < 3) {
    fprintf(stderr, "Usage: %s <directory> <N> [--one-file-system]\n", argv[0]);
    return 1;
  }
  largest_max = strtoul(argv[2], NULL, 10);
  one_file_system = argc > 3 && strcmp(argv[3], "--one-file-system") == 0;
  if (largest_max == 0) return 1;
  largest = calloc(largest_max, sizeof(File));

  // "dir/" and "/" would otherwise give paths with double slashes
  char *root = strdup(argv[1]);
  size_t root_len = strlen(root);
  while (root_len > 1 && root[root_len - 1] == '/') root[--root_len] = '\0';
  if (strcmp(root, "/") == 0) root[0] = '\0';

  struct stat root_info;
  if (stat(argv[1], &root_info) != 0) {
    perror(argv[1]);
    return 1;
  }
  root_device = root_info.st_dev;

  queue.busy_workers = N_THREADS;
  queue_push(root);

  pthread_t threads[N_THREADS];
  for (int i = 0; i < N_THREADS; i++) pthread_create(&threads[i], NULL, worker, NULL);
  for (int i = 0; i < N_THREADS; i++) pthread_join(threads[i], NULL);

  qsort(largest, largest_count, sizeof(File), by_size_descending);
  for (size_t i = 0; i < largest_count; i++) {
    printf("%lld\t", (long long)largest[i].size);
    print_date(largest[i].created);
    putchar('\t');
    print_date(largest[i].modified);
    printf("\t%s\n", largest[i].path);
  }
  return 0;
}
