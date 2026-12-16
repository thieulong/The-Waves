#!/bin/bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$project_dir/tools/find_godot.sh"
find_godot
isolate_godot
exec "$GODOT_BIN" --path "$project_dir" --log-file "$local_dir/runtime/logs/session.log" "$@"
