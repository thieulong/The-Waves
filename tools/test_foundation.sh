#!/bin/bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_dir/tools/find_godot.sh"
find_godot
isolate_godot

source "$project_dir/tools/run_checked.sh"

run_checked --headless --import
run_checked --headless res://laboratories/foundation/foundation.tscn --quit-after 10
run_checked --headless --script res://tests/foundation_smoke.gd
if [[ "${1:-}" == "--graphical" ]]; then
    shift
    run_checked --script res://tests/foundation_smoke.gd -- "$@"
fi
