#!/usr/bin/env bash
# Compatibility entry point. Discovery belongs to dav_project_registry.py.
set -euo pipefail
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [ "${1:-}" = help ] || [ "${1:-}" = -h ] || [ "${1:-}" = --help ]; then
    echo "Usage: $0 [directory] [--dry-run] [--max-depth N]"
    echo "Discovers R, QGIS, Git and dated story projects; updates the Raycast registry."
    exit 0
fi
exec python3 "$SCRIPT_DIR/dav_project_registry.py" refresh "$@"
