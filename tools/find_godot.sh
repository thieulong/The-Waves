#!/bin/bash
source "$(dirname -- "${BASH_SOURCE[0]}")/local_paths.sh"

find_godot() {
    if [[ -n "${GODOT_BIN:-}" ]]; then
        if [[ "$GODOT_BIN" = /* && -x "$GODOT_BIN" ]]; then
            return 0
        fi
        printf 'GODOT_BIN must be an absolute executable path: %s\n' "$GODOT_BIN" >&2
        return 1
    fi

    GODOT_BIN="$local_dir/engine/Godot.app/Contents/MacOS/Godot"
    if [[ ! -x "$GODOT_BIN" ]]; then
        printf 'Project-local Godot is missing. Run %s/tools/setup.sh\n' "$project_dir" >&2
        return 1
    fi
}
