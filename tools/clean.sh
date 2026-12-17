#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lifecycle.sh"
validate_checkout

if [[ "$#" -gt 1 || ( "$#" -eq 1 && "$1" != --apply ) ]]; then
    printf 'Usage: %s [--apply]\n' "$0" >&2
    exit 2
fi
printf 'Regenerable project data, standalone application exports and local review evidence:\n'
for target in "${generated[@]}"; do describe_path "$target"; done
if [[ "${1:-}" == --apply ]]; then
    remove_targets "${generated[@]}"
else
    printf 'Preview only. Run again with --apply to remove these paths.\n'
fi
