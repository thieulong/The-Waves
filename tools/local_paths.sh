#!/bin/bash
# Source only from repository entry points. Resolve the checkout physically.
project_dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
local_dir="$project_dir/.local"
runtime_data="$HOME/Library/Application Support/Godot/app_userdata/The Waves"
legacy_data="$HOME/Library/Application Support/Godot/app_userdata/Dream-Simulator"
legacy_preview="/tmp/dream-simulator-m00-preview.png"
legacy_engine="/Applications/Godot.app"

require_local_paths() {
    local path
    for path in "$local_dir" "$local_dir/engine" "$local_dir/downloads" \
        "$local_dir/cache" "$local_dir/runtime"; do
        if [[ -L "$path" || ( -e "$path" && ! -d "$path" ) ]]; then
            printf 'Expected a real project-local directory: %s\n' "$path" >&2
            return 1
        fi
    done
}

isolate_godot() {
    require_local_paths || return 1
    local path
    for path in "$local_dir/runtime/logs" "$local_dir/runtime/tmp"; do
        if [[ -L "$path" ]]; then
            printf 'Refusing a symlink for Godot data: %s\n' "$path" >&2
            return 1
        fi
    done
    mkdir -p "$local_dir/runtime/logs" "$local_dir/runtime/tmp"
    export TMPDIR="$local_dir/runtime/tmp"
}
