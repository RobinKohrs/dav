#!/usr/bin/env bash
#
# bigfiles: list the N largest files below a directory, pick some with fzf,
# and move them to the Trash (or delete them permanently with --rm).
#
# Usage: bigfiles [-n N] [-x] [--rm] [directory]

set -o pipefail

DEFAULT_N=20

SELF="${BASH_SOURCE[0]}"
SCRIPT_DIR="$(cd "$(dirname "$(readlink "$SELF" || echo "$SELF")")" && pwd)"
SCANNER_SOURCE="$SCRIPT_DIR/dav_bigfiles_scan.c"
SCANNER="$HOME/.cache/dav/dav_bigfiles_scan"

usage() {
  cat <<EOF
Usage: $(basename "$0") [-n N] [-x] [--rm] [directory]

Lists the N largest files below <directory> (default: .) with size,
creation date and last modification date. Select files in fzf and
move them to the Trash.

Options:
  -n N      Number of files to list (default: $DEFAULT_N)
  -x        Stay on one filesystem (don't descend into other volumes)
  --rm      Delete permanently instead of moving to the Trash
  -h        Show this help

Keys in the list:
  SPACE         select / deselect file
  CTRL-A        select all       CTRL-D   deselect all
  ENTER         continue with selected files
  ESC           quit without doing anything
EOF
}

# --- Colors (light purple theme) ----------------------------------------------

FZF_COLORS="light,bg:#f3eefc,bg+:#e2d5fa,fg:#2d2140,fg+:#1d1430,\
hl:#7c3aed:bold,hl+:#6d28d9:bold,header:#8b7ba8,info:#8b7ba8,\
prompt:#7c3aed,pointer:#7c3aed,marker:#7c3aed,spinner:#7c3aed,\
ghost:#b3a6cc,border:#d6c8f2,preview-bg:#f3eefc,preview-fg:#2d2140,\
footer:#6d28d9:bold,gutter:#f3eefc"

PURPLE=$'\033[38;2;109;40;217m'
GREY=$'\033[38;2;139;123;168m'
BOLD=$'\033[1m'
RESET=$'\033[0m'

# --- Helpers -----------------------------------------------------------------

human_size() {
  awk -v b="$1" 'BEGIN {
    split("B KB MB GB TB PB", u, " "); i = 1
    while (b >= 1024 && i < 6) { b /= 1024; i++ }
    printf (i == 1 ? "%d %s" : "%.1f %s"), b, u[i]
  }'
}

time_ago() {
  local seconds=$(( $(date +%s) - $1 ))
  if   (( seconds < 60 ));        then echo "just now"
  elif (( seconds < 3600 ));      then echo "$(( seconds / 60 )) minutes ago"
  elif (( seconds < 86400 ));     then echo "$(( seconds / 3600 )) hours ago"
  elif (( seconds < 86400*60 ));  then echo "$(( seconds / 86400 )) days ago"
  elif (( seconds < 86400*730 )); then echo "$(( seconds / 2592000 )) months ago"
  else                                 echo "$(( seconds / 31536000 )) years ago"
  fi
}

is_macos() { [[ "$(uname)" == "Darwin" ]]; }

format_date() {
  local epoch="$1"
  if [[ "$epoch" -le 0 ]]; then echo "unknown"; return; fi
  if is_macos; then date -r "$epoch" +'%Y-%m-%d %H:%M'; else date -d "@$epoch" +'%Y-%m-%d %H:%M'; fi
}

# The native scanner is compiled on first use (and again when the C file
# changes). It needs the Xcode command line tools; without them we use fd.
ensure_scanner() {
  is_macos || return 1
  [[ -x "$SCANNER" && "$SCANNER" -nt "$SCANNER_SOURCE" ]] && return 0
  command -v cc >/dev/null || return 1
  mkdir -p "$(dirname "$SCANNER")"
  cc -O2 -o "$SCANNER" "$SCANNER_SOURCE" 2>/dev/null
}

# Prints: size_bytes <TAB> created <TAB> modified <TAB> path
# for the N largest files, biggest first.
find_largest_files() {
  if ensure_scanner; then
    "$SCANNER" "$TARGET_DIR" "$N_FILES" ${ONE_FS:+--one-file-system}
    return
  fi

  # Fallback: fd/find. Skipping files below 1 MB makes this much faster;
  # only if that leaves fewer than N files, look at all files.
  local largest
  largest=$(list_files 1 | stat_files | sort -t $'\t' -k1,1nr | head -n "$N_FILES")
  if (( $(printf '%s' "$largest" | grep -c .) < N_FILES )); then
    largest=$(list_files 0 | stat_files | sort -t $'\t' -k1,1nr | head -n "$N_FILES")
  fi
  printf '%s\n' "$largest" | grep .
}

list_files() {
  local min_mb="$1"
  if command -v fd >/dev/null; then
    # --hidden --no-ignore: hidden and git-ignored files take up space too
    fd --type f --hidden --no-ignore --print0 ${ONE_FS:+--one-file-system} \
      --size "+${min_mb}m" . "$TARGET_DIR" 2>/dev/null
  else
    find "$TARGET_DIR" ${ONE_FS:+-xdev} -type f -size "+$(( min_mb * 2048 ))" -print0 2>/dev/null
  fi
}

stat_files() {
  if is_macos; then
    xargs -0 stat -t '%Y-%m-%d' -f $'%z\t%SB\t%Sm\t%N' 2>/dev/null
  else
    xargs -0 stat -c $'%s\t%w\t%y\t%n' 2>/dev/null |
      awk -F'\t' -v OFS='\t' '{ $2 = substr($2, 1, 10); $3 = substr($3, 1, 10); print }'
  fi
}

# Turns scanner output into fzf lines: colored text <TAB> bytes <TAB> path
format_rows() {
  awk -F'\t' '{
    size = $1; b = $1; i = 1
    while (b >= 1024 && i < 6) { b /= 1024; i++ }
    split("B KB MB GB TB PB", u, " ")
    human = sprintf(i == 1 ? "%d %s" : "%.1f %s", b, u[i])

    if      (size >= 1073741824) color = "\033[1;38;2;190;18;60m"   # >= 1 GB
    else if (size >= 104857600)  color = "\033[38;2;194;65;12m"     # >= 100 MB
    else                         color = "\033[38;2;91;73;125m"

    path = $4; for (f = 5; f <= NF; f++) path = path "\t" $f
    shown = path; sub(/^\.\//, "", shown)

    printf "%s%10s\033[0m   \033[38;2;139;123;168m%s   %s\033[0m   %s\t%s\t%s\n",
      color, human, $2, $3, shown, size, path
  }'
}

# --- Called by fzf: preview pane and selection total -------------------------

if [[ "$1" == "--preview" ]]; then
  file="$2"
  if is_macos; then
    read -r created modified < <(stat -f '%B %m' "$file")
  else
    read -r created modified < <(stat -c '%W %Y' "$file")
  fi
  printf '%s%s%s\n' "$BOLD$PURPLE" "${file#./}" "$RESET"
  printf '%screated %s   %s%s%s\n' "$GREY" "$RESET" "$(format_date "$created")" "$GREY  $(time_ago "$created")" "$RESET"
  printf '%sedited  %s   %s%s%s\n' "$GREY" "$RESET" "$(format_date "$modified")" "$GREY  $(time_ago "$modified")" "$RESET"
  printf '%stype    %s   %s\n' "$GREY" "$RESET" "$(file -b "$file" | cut -c1-70)"
  exit 0
fi

if [[ "$1" == "--total" ]]; then
  shift
  if [[ "${FZF_SELECT_COUNT:-0}" -eq 0 ]]; then
    echo "$2"   # nothing selected: show the key hints again
  else
    total=0
    for bytes in "${@:3}"; do total=$(( total + bytes )); done
    echo "$FZF_SELECT_COUNT selected · $(human_size "$total")"
  fi
  exit 0
fi

# --- Arguments ---------------------------------------------------------------

N_FILES=$DEFAULT_N
TARGET_DIR="."
ONE_FS=""
PERMANENT=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -n)        N_FILES="$2"; shift 2 ;;
    -x)        ONE_FS=1; shift ;;
    --rm)      PERMANENT=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*)        echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    *)         TARGET_DIR="$1"; shift ;;
  esac
done

if ! [[ "$N_FILES" =~ ^[1-9][0-9]*$ ]]; then
  echo "Error: -n must be a positive integer." >&2
  exit 1
fi

if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Error: '$TARGET_DIR' is not a directory." >&2
  exit 1
fi

if ! command -v fzf >/dev/null; then
  echo "Error: fzf is required (brew install fzf)." >&2
  exit 1
fi

# --- Pick files with fzf -----------------------------------------------------

if $PERMANENT; then
  hints="space select · enter delete permanently · esc quit"
else
  hints="space select · enter move to trash · esc quit"
fi
header=$(printf '%10s   %-10s   %-10s   %s' 'SIZE' 'CREATED' 'EDITED' 'PATH')
self_quoted=$(printf '%q' "$SELF")

# fzf opens right away and shows a spinner until the scan is done.
selected=$(
  find_largest_files |
    format_rows |
    fzf --multi --ansi --no-sort --layout=reverse --exit-0 \
      --color="$FZF_COLORS" \
      --delimiter=$'\t' --with-nth=1 \
      --header="$header" --no-separator --info=inline-right \
      --prompt="› " --ghost="type to filter" \
      --pointer="▌" --marker="✓" \
      --footer="$hints" --footer-border=none \
      --bind="space:toggle+down" \
      --bind="ctrl-a:select-all,ctrl-d:deselect-all" \
      --bind="multi:transform-footer:$self_quoted --total -- $(printf '%q' "$hints") {+2}" \
      --preview="$self_quoted --preview {3..}" \
      --preview-window="down,4,border-top,noinfo" |
    cut -f2-
)

if [[ -z "$selected" ]]; then
  echo "Nothing selected."
  exit 0
fi

# --- Confirm and delete ------------------------------------------------------

files=()
total=0
while IFS=$'\t' read -r bytes path; do
  files+=("$path")
  total=$(( total + bytes ))
done <<< "$selected"

echo
for path in "${files[@]}"; do echo "  ${path#./}"; done
echo

if $PERMANENT; then
  question="Permanently delete ${#files[@]} file(s), $(human_size "$total")?"
else
  question="Move ${#files[@]} file(s), $(human_size "$total"), to the Trash?"
fi
read -r -p "$BOLD$question$RESET [y/N] " answer
if [[ ! "$answer" =~ ^[yY]$ ]]; then
  echo "Cancelled. Nothing was deleted."
  exit 0
fi

failed=0
for path in "${files[@]}"; do
  if $PERMANENT; then
    rm -f -- "$path" || failed=$(( failed + 1 ))
  elif command -v trash >/dev/null; then
    trash "$path" || failed=$(( failed + 1 ))
  elif is_macos; then
    abs_path="$(cd "$(dirname "$path")" && pwd)/$(basename "$path")"
    osascript -e "tell application \"Finder\" to delete POSIX file \"$abs_path\"" >/dev/null ||
      failed=$(( failed + 1 ))
  else
    echo "No trash command found. Use --rm to delete permanently." >&2
    exit 1
  fi
done

done_count=$(( ${#files[@]} - failed ))
if $PERMANENT; then
  echo "Deleted $done_count file(s), freed $(human_size "$total")."
else
  echo "Moved $done_count file(s) to the Trash ($(human_size "$total")). Empty the Trash to free the space."
fi
if (( failed > 0 )); then
  echo "$failed file(s) could not be removed." >&2
  exit 1
fi
