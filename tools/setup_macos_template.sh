#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/local_paths.sh"

archive_url='https://downloads.godotengine.org/?flavor=stable&platform=templates&slug=export_templates.tpz&version=4.8'
archive_sha='b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'
editor_data="$local_dir/engine/editor_data"
templates="$editor_data/export_templates"
release="$templates/4.8.stable"
isolate_godot
for path in "$editor_data" "$templates" "$release" "$release/macos.zip" "$release/macos.zip.sha256"; do
    if [[ -L "$path" ]]; then
        printf 'Refusing a symlink in export template path: %s\n' "$path" >&2
        exit 1
    fi
done
if [[ -f "$release/macos.zip" && -f "$release/macos.zip.sha256" ]]; then
    (cd -- "$release" && shasum -a 256 -c macos.zip.sha256)
    exit 0
fi

available_kib="$(df -Pk "$project_dir" | awk 'END {print $4}')"
if [[ "$available_kib" -lt 2400000 ]]; then
    printf 'Allow at least 2.4 GB free for the pinned download and extraction.\n' >&2
    exit 1
fi
mkdir -p "$local_dir/downloads" "$templates"
stage="$(mktemp -d "$local_dir/downloads/export.XXXXXXXX")"
trap '/bin/rm -r -- "$stage"' EXIT
printf 'Downloading the official Godot 4.8 export archive (1.35 GB).\n'
curl --fail --location --silent --show-error --retry 2 "$archive_url" -o "$stage/export.tpz"
actual_sha="$(shasum -a 256 "$stage/export.tpz")"
if [[ "${actual_sha%% *}" != "$archive_sha" ]]; then
    printf 'Godot export archive failed SHA-256 verification.\n' >&2
    exit 1
fi
if [[ "$(/usr/bin/unzip -p "$stage/export.tpz" templates/version.txt)" != 4.8.stable ]]; then
    printf 'Unexpected version inside the export archive.\n' >&2
    exit 1
fi
mkdir -p "$stage/macos" "$release"
/usr/bin/unzip -p "$stage/export.tpz" templates/macos.zip > "$stage/macos/macos.zip"
/usr/bin/unzip -tq "$stage/macos/macos.zip"
(cd -- "$stage/macos" && shasum -a 256 macos.zip > macos.zip.sha256)
mv -- "$stage/macos/macos.zip" "$release/macos.zip"
mv -- "$stage/macos/macos.zip.sha256" "$release/macos.zip.sha256"
printf 'Installed the verified macOS template at %s\n' "$release/macos.zip"
