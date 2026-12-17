#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lifecycle.sh"

measure() {
    local label="$1" target="$2" size=0
    if [[ -e "$target" || -L "$target" ]]; then size="$(du -sk "$target" | cut -f1)"; fi
    printf '%8s KiB  %-25s %s\n' "$size" "$label" "$target"
}

source_size="$(du -sk -I .git -I .local -I .godot -I exports -I build -I tmp -I reports-local "$project_dir" | cut -f1)"
printf '%8s KiB  Source, docs, fixtures and original assets (assets also itemised below)\n' "$source_size"
measure 'Original dream assets' "$project_dir/dreams/the_waves/assets"
measure 'Shared asset folder' "$project_dir/shared_assets"
measure Engine "$local_dir/engine/Godot.app"
measure 'Local editor data' "$local_dir/engine/editor_data"
measure 'macOS export template *' "$local_dir/engine/editor_data/export_templates/4.8.stable/macos.zip"
printf '* Included in local editor data.\n'
git_dir="$(git -C "$project_dir" rev-parse --absolute-git-dir)"
measure 'Git metadata' "$git_dir"
measure 'Godot import cache' "$project_dir/.godot"
measure 'Project-local cache' "$local_dir/cache"
measure 'Runtime logs and temp' "$local_dir/runtime"
measure Downloads "$local_dir/downloads"
measure Exports "$project_dir/exports"
measure 'Build and temp' "$project_dir/build"
measure 'Other temp' "$project_dir/tmp"
measure 'Visual evidence' "$project_dir/reports-local"
measure 'Checkout total' "$project_dir"
measure 'External M00 app' "$legacy_engine"
measure 'External runtime data' "$runtime_data"
measure 'Legacy runtime data' "$legacy_data"
measure 'External M00 preview' "$legacy_preview"
total=0
for target in "$project_dir" "$legacy_engine" "$runtime_data" "$legacy_data" "$legacy_preview"; do
    if [[ -e "$target" ]]; then
        size="$(du -sk "$target" | cut -f1)"
        total=$((total + size))
    fi
done
printf '%8s KiB  Total attributable footprint (including listed external items)\n' "$total"
