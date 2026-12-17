#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/find_godot.sh"
find_godot
isolate_godot

if [[ "$#" -lt 1 ]]; then
    printf 'Usage: %s <local commit or tag> [gameplay-profile options...]\n' "$0" >&2
    exit 2
fi
revision="$(git -C "$project_dir" rev-parse --verify --end-of-options "$1^{commit}")"
shift
app="$project_dir/exports/The Waves.app"
exe="$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")"
binary="$app/Contents/MacOS/$exe"
codesign --verify --deep --strict "$app"

stage="$(mktemp -d "$local_dir/runtime/tmp/packed-profile.XXXXXXXX")"
trap '/bin/rm -r -- "$stage"' EXIT
mkdir "$stage/source" "$stage/run"
git -C "$project_dir" archive "$revision" | tar -xf - -C "$stage/source"
# Use the same diagnostic entry on both revisions. Production pack settings and
# project options are inherited from the requested commit.
cp -- "$project_dir/tools/gameplay_profile.gd" "$project_dir/tools/gameplay_profile.tscn" "$stage/source/tools/"
sed -i '' 's@^run/main_scene=.*@run/main_scene="res://tools/gameplay_profile.tscn"@' "$stage/source/project.godot"
sed -i '' 's@tools/\*, @@' "$stage/source/export_presets.cfg"
if ! "$GODOT_BIN" --headless --path "$stage/source" --import > "$stage/import.txt" 2>&1 ||
    /usr/bin/grep -Eq '(SCRIPT |SHADER )?ERROR:' "$stage/import.txt"; then
    cat "$stage/import.txt" >&2
    exit 1
fi
if ! "$GODOT_BIN" --headless --path "$stage/source" --export-pack 'macOS Apple Silicon' \
    "$stage/run/$exe.pck" > "$stage/export.txt" 2>&1 ||
    /usr/bin/grep -Eq '(SCRIPT |SHADER )?ERROR:' "$stage/export.txt"; then
    cat "$stage/export.txt" >&2
    exit 1
fi
ln -- "$binary" "$stage/run/$exe"
printf 'Profiled source revision %s with signed release runtime\n' "$revision"
/usr/bin/time -l "$stage/run/$exe" --resolution 1920x1080 \
    --log-file "$stage/profile.log" -- "$@"
