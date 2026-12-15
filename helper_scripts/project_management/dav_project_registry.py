#!/usr/bin/env python3
"""Shared project registry for the shell helpers and Raycast's projects.json.

No third-party dependencies. Discovery never enters a detected project or follows
directory symlinks. Mutations lock, validate, back up, then atomically replace the
registry; malformed registries are never silently reset.
"""

import argparse
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile


IGNORED = {
    "node_modules", "renv", "packrat", "venv", "__pycache__", "data",
    "data_raw", "data-raw", "output", "outputs", "dist", "build",
}


def canonical(value):
    return str(Path(value).expanduser().resolve())


def read_config(file):
    if not file.exists():
        return {"projects": []}
    config = json.loads(file.read_text(encoding="utf-8"))
    validate_config(config, file)
    return config


def validate_config(config, file):
    if not isinstance(config, dict) or not isinstance(config.get("projects"), list):
        raise ValueError(f"Invalid registry structure: {file}")
    for row in config["projects"]:
        if not isinstance(row, dict) or any(
            not isinstance(row.get(key), str) or not row[key].strip()
            for key in ("name", "path")
        ):
            raise ValueError(f"Invalid project entry in {file}: expected name and path")
        if not Path(row["path"]).is_absolute():
            raise ValueError(f"Project path must be absolute: {row['path']}")
        if any(c in row["name"] + row["path"] for c in "\n\r\t|"):
            raise ValueError("Project names and paths cannot contain tabs, newlines or |")


def project_files(directory, previous=None):
    """Keep an explicit existing selection, otherwise choose a stable default."""
    previous = previous or {}
    result = {}
    for key, extensions, folders in (
        ("r_proj_file", {".rproj"}, [directory]),
        ("qgs_file", {".qgs", ".qgz"}, [directory, directory / "qgis"]),
    ):
        configured = previous.get(key)
        if isinstance(configured, str) and configured and Path(configured).is_file():
            result[key] = canonical(configured)
            continue
        candidates = []
        for folder in folders:
            if folder.is_dir():
                candidates.extend(
                    p for p in folder.iterdir()
                    if not p.name.startswith(".") and p.is_file()
                    and p.suffix.lower() in extensions
                )
        candidates.sort(key=lambda p: (p.parent != directory, p.name.casefold(), p.name))
        result[key] = str(candidates[0]) if candidates else ""
    return result


def discover(root, max_depth=7):
    root = Path(canonical(root))
    if not root.is_dir():
        raise ValueError(f"Scan directory does not exist: {root}")
    found = []

    def visit(directory, depth):
        # Fail visibly on permission errors: an incomplete scan must not look complete.
        entries = list(directory.iterdir())
        names = {p.name for p in entries}
        marker = ".git" in names or ".dav-project" in names or any(
            p.is_file() and not p.name.startswith(".")
            and p.suffix.lower() in {".rproj", ".qgs", ".qgz"}
            for p in entries
        )
        # Story folders remain projects even when they contain only notes.
        dated_story = re.match(r"^\d{4}-\d{2}-.+", directory.name)
        qgis_dir = directory / "qgis"
        if not marker and qgis_dir.is_dir():
            marker = any(p.is_file() and p.suffix.lower() in {".qgs", ".qgz"}
                         for p in qgis_dir.iterdir())
        if marker or dated_story:
            found.append(directory)
            return
        if depth >= max_depth:
            return
        for entry in sorted(entries):
            if (entry.name.startswith(".") or entry.name in IGNORED
                    or entry.is_symlink() or not entry.is_dir()):
                continue
            visit(entry, depth + 1)

    visit(root, 0)
    return found


def unique_name(name, directory, projects):
    used = {p["name"] for p in projects}
    if name not in used:
        return name
    # Include enough of the path to distinguish repeated story names/outlets.
    for size in range(2, len(directory.parts) + 1):
        candidate = f"{name} [{'/'.join(directory.parts[-size:])}]"
        if candidate not in used:
            return candidate
    raise ValueError(f"Cannot choose an unambiguous name for {directory}")


def merge_discovered(config, directories):
    projects = config["projects"]
    by_path = {}
    for row in projects:
        key = canonical(row["path"])
        if key in by_path:
            raise ValueError(f"Duplicate registered path: {key}; resolve it before refreshing")
        by_path[key] = row
        # Preserve missing entries: an unmounted volume is not a deletion request.
        if Path(key).is_dir():
            row["path"] = key
            row.update(project_files(Path(key), row))
    added = []
    for directory in directories:
        key = canonical(directory)
        if key in by_path:
            continue
        name = re.sub(r"^\d{4}-\d{2}-", "", directory.name)
        name = unique_name(name, directory, projects)
        row = {"name": name, "path": key, **project_files(directory)}
        projects.append(row)
        by_path[key] = row
        added.append(row)
    return added


def atomic_write(file, content):
    fd, temp_name = tempfile.mkstemp(prefix=f".{file.name}.", dir=file.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp_name, file)
    finally:
        if os.path.exists(temp_name):
            os.unlink(temp_name)


@contextmanager
def locked(file):
    file.parent.mkdir(parents=True, exist_ok=True)
    with file.with_suffix(file.suffix + ".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def save_config(file, config):
    validate_config(config, file)
    content = (json.dumps(config, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    if file.exists():
        old = file.read_bytes()
        if old == content:
            return
        atomic_write(file.with_suffix(file.suffix + ".bak"), old)
    atomic_write(file, content)


def resolve(config, query):
    if not query.strip():
        raise ValueError("Project query cannot be empty")
    rows = config["projects"]
    matches = [p for p in rows if p["name"] == query or p["path"] == query]
    if not matches:
        matches = [p for p in rows if query.casefold() in p["name"].casefold()]
    if not matches:
        raise ValueError(f"Project not found: {query}; run pj refresh")
    if len(matches) > 1:
        raise ValueError("Ambiguous project: " + ", ".join(p["name"] for p in matches))
    if not Path(matches[0]["path"]).is_dir():
        raise ValueError(f"Project directory is missing: {matches[0]['path']}")
    return matches[0]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", default=os.environ.get(
        "PROJECTS_CONFIG_FILE", str(Path.home() / ".config/dav/projects.json")))
    sub = parser.add_subparsers(dest="command", required=True)
    refresh = sub.add_parser("refresh", help="Discover and register existing projects")
    refresh.add_argument("root", nargs="?", default=os.environ.get(
        "PROJECTS_BASE_DIR", str(Path.home() / "projects")))
    refresh.add_argument("--max-depth", type=int, default=7)
    refresh.add_argument("--dry-run", action="store_true")
    add = sub.add_parser("add")
    add.add_argument("name")
    add.add_argument("path")
    remove = sub.add_parser("remove")
    remove.add_argument("name")
    sub.add_parser("check", help="Report missing directories and duplicate identities")
    get = sub.add_parser("get")
    get.add_argument("query")
    get.add_argument("--field", choices=["name", "path", "r_proj_file", "qgs_file"])
    args = parser.parse_args(argv)
    if args.command == "refresh" and args.max_depth < 0:
        parser.error("--max-depth must be nonnegative")
    file = Path(args.config).expanduser().resolve()
    if args.command == "check":
        config = read_config(file)
        issues = [] if file.exists() else [f"Registry does not exist: {file}"]
        for field in ("name", "path"):
            seen = set()
            for row in config["projects"]:
                value = canonical(row[field]) if field == "path" else row[field]
                if value in seen:
                    issues.append(f"Duplicate {field}: {value}")
                seen.add(value)
        issues.extend(f"Missing directory: {p['path']}" for p in config["projects"]
                      if not Path(p["path"]).is_dir())
        print(json.dumps({"projects": len(config["projects"]), "issues": issues}, indent=2))
        return int(bool(issues))
    if args.command == "get":
        row = resolve(read_config(file), args.query)
        row.update(project_files(Path(row["path"]), row))
        print(row.get(args.field, "") if args.field else json.dumps(row, ensure_ascii=False))
        return 0
    # Scan before acquiring the write lock, but re-read the registry inside it.
    directories = discover(args.root, args.max_depth) if args.command == "refresh" else []
    if args.command == "refresh" and args.dry_run:
        config = read_config(file)
        added = merge_discovered(config, directories)
        print(json.dumps({"added": added, "total": len(config["projects"])}, ensure_ascii=False, indent=2))
        return 0
    with locked(file):
        config = read_config(file)
        if args.command == "refresh":
            added = merge_discovered(config, directories)
            result = {"added": len(added), "total": len(config["projects"])}
        elif args.command == "add":
            directory = Path(canonical(args.path))
            if not directory.is_dir():
                raise ValueError(f"Project directory does not exist: {directory}")
            if not args.name.strip() or any(c in args.name + str(directory) for c in "\n\r\t|"):
                raise ValueError("Use a nonempty name and a path without tabs, newlines or |")
            existing = next((p for p in config["projects"] if canonical(p["path"]) == str(directory)), None)
            if existing:
                existing.update(project_files(directory, existing))
                result = {"registered": existing["name"], "path": str(directory)}
            else:
                name = unique_name(args.name, directory, config["projects"])
                config["projects"].append({"name": name, "path": str(directory), **project_files(directory)})
                result = {"registered": name, "path": str(directory)}
        else:
            matches = [p for p in config["projects"] if p["name"] == args.name]
            if len(matches) != 1:
                raise ValueError(f"Expected one exact project name: {args.name}")
            config["projects"].remove(matches[0])
            result = {"removed": args.name}
        save_config(file, config)
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as exc:
        print(f"Project registry: {exc}", file=sys.stderr)
        sys.exit(1)
