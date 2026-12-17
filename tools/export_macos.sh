#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/local_paths.sh"

case "${1:-}" in
    "") ;;
    --replace) [[ "$#" == 1 ]] || exit 2 ;;
    *) printf 'Usage: %s [--replace]\n' "$0" >&2; exit 2 ;;
esac
if [[ "$#" -gt 1 ]]; then exit 2; fi

isolate_godot
"$project_dir/tools/setup.sh" --with-export-template
engine="$local_dir/engine/Godot.app/Contents/MacOS/Godot"
output="$project_dir/exports"
target="$output/Dream-Simulator.app"
if [[ -L "$output" || -L "$target" ]]; then
    printf 'Refusing a symlink in the export destination.\n' >&2
    exit 1
fi
mkdir -p "$output"
lock="$local_dir/runtime/tmp/macos-export.lock"
if ! mkdir "$lock"; then
    printf 'An export is already in progress: %s\n' "$lock" >&2
    exit 1
fi
stage=''
cleanup() {
    if [[ -n "$stage" && -d "$stage" ]]; then
        if [[ -e "$stage/previous.app" && ! -e "$target" ]]; then
            if ! mv -- "$stage/previous.app" "$target"; then
                printf 'The previous app remains at %s.\n' "$stage/previous.app" >&2
                rmdir -- "$lock"
                return
            fi
        fi
        /bin/rm -r -- "$stage"
    fi
    rmdir -- "$lock"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
if [[ -e "$target" && "${1:-}" != --replace ]]; then
    printf 'An export already exists at %s. Use --replace to refresh it.\n' "$target" >&2
    exit 1
fi
stage="$(mktemp -d "$local_dir/runtime/tmp/macos-export.XXXXXXXX")"
bundle="$stage/Dream-Simulator.app"
"$engine" --headless --path "$project_dir" --import
"$engine" --headless --path "$project_dir" --export-release 'macOS Apple Silicon' "$bundle"
cp -- "$project_dir/docs/ASSETS.md" "$project_dir/docs/GODOT_LICENSE.txt" \
    "$project_dir/docs/GODOT_COPYRIGHT.txt" "$bundle/Contents/Resources/"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
exe="$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$bundle/Contents/Info.plist")"
[[ "$(lipo -archs "$bundle/Contents/MacOS/$exe")" == arm64 ]]
if [[ -e "$target" ]]; then
    mv -- "$target" "$stage/previous.app"
fi
mv -- "$bundle" "$target"
printf 'Created the verified Apple Silicon app at %s\n' "$target"
