#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/find_godot.sh"

usage() {
    printf 'Usage: %s {apartment|rooftop|ship} [--resolution WIDTHxHEIGHT] [--quality low|medium|high|ultra] [--stills-only] [--video]\n' "$0"
}

if [[ "${1:-}" == --help ]]; then usage; exit 0; fi
case "${1:-}" in
    apartment|rooftop|ship) location="$1"; shift ;;
    *) usage >&2; exit 2 ;;
esac
resolution=1600x900
quality=high
video=false
stills_only=false
while [[ "$#" != 0 ]]; do
    case "$1" in
        --resolution) [[ "${2:-}" =~ ^[1-9][0-9]{1,3}x[1-9][0-9]{1,3}$ ]] || { usage >&2; exit 2; }; resolution="$2"; shift ;;
        --quality)
            case "${2:-}" in
                low|medium|high|ultra) quality="$2"; shift ;;
                *) usage >&2; exit 2 ;;
            esac ;;
        --video) video=true ;;
        --stills-only) stills_only=true ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

find_godot
isolate_godot
parent="$project_dir/reports-local"
review_dir="$parent/visual-review"
if [[ -L "$parent" || -L "$review_dir" ]]; then
    printf 'Refusing a symlink in the visual review output path.\n' >&2
    exit 1
fi
mkdir -p "$review_dir"
output="$(mktemp -d "$review_dir/$location-$quality-$resolution.XXXXXXXX")"
printf 'Visual review folder: %s\n' "$output"
review_args=(--review "$location" "$quality" "$output")
if [[ "$stills_only" == true ]]; then review_args+=(--review-stills-only); fi

run_review() {
    local log="$1"
    shift
    "$GODOT_BIN" --path "$project_dir" --resolution "$resolution" --log-file "$output/$log" \
        "$@" --script res://tools/realism_evidence.gd -- "${review_args[@]}" \
        2>&1 | tee "$output/${log%.log}.txt"
    if /usr/bin/grep -Eq '(^|[[:space:]])((SCRIPT |SHADER |USER )?ERROR:|Parse Error:)' "$output/${log%.log}.txt"; then
        return 1
    fi
}

run_review review.log
if [[ "$video" == true ]]; then
    review_args+=(--review-video)
    run_review motion.log --fixed-fps 30 --write-movie "$output/phase-clips.avi"
    [[ -s "$output/phase-clips.avi" ]]
fi
