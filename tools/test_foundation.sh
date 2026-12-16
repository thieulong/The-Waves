#!/bin/bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_dir/tools/find_godot.sh"
find_godot
isolate_godot

# Godot can report an engine error while returning zero on some startup paths.
run_checked() {
    local log_file exit_code=0
    log_file="$(mktemp "$local_dir/runtime/tmp/test.XXXXXXXX")"
    "$GODOT_BIN" --path "$project_dir" --log-file "$local_dir/runtime/logs/test.log" "$@" >"$log_file" 2>&1 || exit_code=$?
    cat "$log_file"
    if /usr/bin/grep -Eq '(^|[[:space:]])((SCRIPT |SHADER |USER )?ERROR:|Parse Error:)' "$log_file"; then
        exit_code=1
    fi
    unlink "$log_file"
    return "$exit_code"
}

run_checked --headless --import
run_checked --headless --quit-after 10
run_checked --headless --script res://tests/foundation_smoke.gd
if [[ "${1:-}" == "--graphical" ]]; then
    shift
    run_checked --script res://tests/foundation_smoke.gd -- "$@"
fi
