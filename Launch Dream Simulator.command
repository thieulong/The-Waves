#!/bin/bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$project_dir/tools/find_godot.sh"
find_godot
isolate_godot
case "${1:-}" in
    --apartment) shift; set -- "$@" -- --apartment ;;
    --ship) shift; set -- "$@" -- --ship ;;
    --rooftop) shift; set -- "$@" -- --rooftop ;;
    --foundation) shift; set -- res://laboratories/foundation/foundation.tscn "$@" ;;
    --ocean) shift; set -- res://laboratories/ocean/ocean_lab.tscn "$@" -- --ocean-only ;;
    --tsunami) shift; set -- res://laboratories/ocean/ocean_lab.tscn "$@" ;;
esac
exec "$GODOT_BIN" --path "$project_dir" --log-file "$local_dir/runtime/logs/session.log" "$@"
