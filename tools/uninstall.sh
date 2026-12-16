#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lifecycle.sh"

apply=false
full=false
legacy=false
for argument in "$@"; do
    case "$argument" in
        --apply) apply=true ;;
        --remove-project) full=true ;;
        --include-runtime-data) legacy=true ;;
        *) printf 'Usage: %s [--apply] [--remove-project] [--include-runtime-data]\n' "$0" >&2; exit 2 ;;
    esac
done

targets=("$local_dir" "$project_dir/.godot" "$project_dir/exports" "$project_dir/build"
    "$project_dir/tmp" "$project_dir/reports-local")
if $full; then
    home_dir="$(cd -P -- "$HOME" && pwd)"
    git_root="$(git -C "$project_dir" rev-parse --show-toplevel)"
    if [[ "$project_dir" == / || "$project_dir" == "$home_dir" ||
        "$project_dir" != "$git_root" || ! -d "$project_dir/.git" ||
        ! -f "$project_dir/project.godot" || ! -f "$project_dir/Launch Dream Simulator.command" ]] ||
        ! /usr/bin/grep -Fxq 'config/name="Dream-Simulator"' "$project_dir/project.godot"; then
        printf 'Refusing full removal outside a standalone Dream-Simulator checkout.\n' >&2
        exit 1
    fi
    if [[ "$(git -C "$project_dir" worktree list --porcelain | /usr/bin/grep -c '^worktree ')" != 1 ]]; then
        printf 'Refusing full removal while other worktrees depend on this Git directory.\n' >&2
        exit 1
    fi
    printf 'Full removal deletes the checkout and its Git history.\n'
    changes="$(git -C "$project_dir" status --porcelain)"
    if [[ -n "$changes" ]]; then printf 'WARNING: local changes will be lost.\n%s\n' "$changes"; fi
    local_commits="$(git -C "$project_dir" log --oneline --branches HEAD --not --remotes)"
    if [[ -n "$local_commits" ]]; then
        printf 'WARNING: these commits are absent from local remote-tracking refs (no network check):\n%s\n' "$local_commits"
    fi
    targets=("$project_dir")
fi
if $legacy; then targets+=("$legacy_data"); fi

printf 'Removal targets and estimated allocated size:\n'
for target in "${targets[@]}"; do describe_path "$target"; done
printf 'Retained external items that this script does not manage:\n'
describe_path "$legacy_engine"
describe_path "$legacy_preview"
if ! $legacy; then describe_path "$legacy_data"; fi
if ! $apply; then
    printf 'Preview only. --apply explicitly confirms the selected removal mode.\n'
    exit 0
fi
remove_targets "${targets[@]}"
