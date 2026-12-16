#!/bin/bash
source "$(dirname -- "${BASH_SOURCE[0]}")/local_paths.sh"

# Only top-level targets in this list are eligible for generated-data cleanup.
generated=("$project_dir/.godot" "$local_dir/cache" "$local_dir/downloads"
    "$local_dir/runtime/logs" "$local_dir/runtime/tmp" "$local_dir/engine/editor_data/cache"
    "$local_dir/engine/editor_data/temp" "$project_dir/exports" "$project_dir/build"
    "$project_dir/tmp" "$project_dir/reports-local")

describe_path() {
    local target="$1" size
    if [[ -e "$target" || -L "$target" ]]; then
        size="$(du -sk "$target" | cut -f1)"
        printf '%8s KiB  %s\n' "$size" "$target"
    fi
}

validate_checkout() {
    local physical_home
    physical_home="$(cd -P -- "$HOME" && pwd)" || return 1
    if [[ "$project_dir" == / || "$project_dir" == "$physical_home" ||
        ! -f "$project_dir/project.godot" || -L "$project_dir/project.godot" ||
        ! -f "$project_dir/Launch Dream Simulator.command" || -L "$project_dir/Launch Dream Simulator.command" ]] ||
        ! /usr/bin/grep -Fxq 'config/name="Dream-Simulator"' "$project_dir/project.godot"; then
        printf 'Refusing maintenance outside an identifiable Dream-Simulator checkout.\n' >&2
        return 1
    fi
}

safe_targets() {
    local target ancestor
    for target in "$@"; do
        case "$target" in
            "$project_dir"/*|"$project_dir") ;;
            "$legacy_data") ;;
            *) printf 'Refusing unrecognised target: %s\n' "$target" >&2; return 1 ;;
        esac
        ancestor="$target"
        while [[ "$ancestor" != / ]]; do
            if [[ -L "$ancestor" ]]; then
                printf 'Refusing symlink in removal path: %s\n' "$ancestor" >&2
                return 1
            fi
            ancestor="$(dirname -- "$ancestor")"
        done
    done
}

remove_targets() {
    local target
    validate_checkout && safe_targets "$@" || return 1
    for target in "$@"; do
        if [[ -e "$target" ]]; then
            /bin/rm -r -- "$target" || return 1
        fi
    done
}
