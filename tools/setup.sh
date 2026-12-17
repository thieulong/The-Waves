#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/local_paths.sh"

version='4.8.stable.official.6b1d9928d'
archive_url='https://downloads.godotengine.org/?flavor=stable&platform=macos.arm64&slug=macos.arm64.zip&version=4.8'
archive_sha='dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a'
engine="$local_dir/engine/Godot.app"

if [[ "$#" == 1 && "$1" == "--with-export-template" ]]; then
    "$project_dir/tools/setup.sh"
    exec "$project_dir/tools/setup_macos_template.sh"
fi

verify_engine() {
    [[ -d "$1" && ! -L "$1" ]] || return 1
    codesign --verify --deep --strict -R '=anchor apple generic and certificate leaf[subject.OU] = "6K46PWY5DM" and identifier "org.godotengine.godot"' "$1" &&
        [[ "$("$1/Contents/MacOS/Godot" --version)" == "$version" ]] &&
        [[ "$(lipo -archs "$1/Contents/MacOS/Godot")" == arm64 ]]
}

if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    printf 'This setup uses the official Apple Silicon build. Run it on an arm64 Mac.\n' >&2
    exit 1
fi
isolate_godot
mkdir -p "$local_dir/engine"
if [[ -L "$local_dir/engine/_sc_" ]]; then exit 1; fi
touch "$local_dir/engine/_sc_"
if [[ -e "$engine" || -L "$engine" ]]; then
    verify_engine "$engine" || {
        printf 'Existing engine failed verification: %s\nPreview tools/uninstall.sh, remove the local engine, then retry.\n' "$engine" >&2
        exit 1
    }
    printf 'Verified the installed %s at %s\n' "$version" "$engine"
    exit 0
fi

mkdir -p "$local_dir/engine" "$local_dir/downloads"
stage="$(mktemp -d "$local_dir/downloads/setup.XXXXXXXX")"
trap '/bin/rm -r -- "$stage"' EXIT
if [[ "${1:-}" == --reuse-m00 && "$#" == 1 ]]; then
    verify_engine "$legacy_engine" || { printf 'The M00 bundle failed verification.\n' >&2; exit 1; }
    ditto "$legacy_engine" "$stage/Godot.app"
elif [[ "$#" == 0 ]]; then
    curl --fail --location --silent --show-error --retry 2 "$archive_url" -o "$stage/godot.zip"
    actual_sha="$(shasum -a 256 "$stage/godot.zip")"
    [[ "${actual_sha%% *}" == "$archive_sha" ]] || { printf 'Godot archive checksum mismatch.\n' >&2; exit 1; }
    ditto -x -k "$stage/godot.zip" "$stage"
else
    printf 'Usage: %s [--reuse-m00 | --with-export-template]\n' "$0" >&2
    exit 2
fi
verify_engine "$stage/Godot.app" || { printf 'Staged Godot failed integrity or version check.\n' >&2; exit 1; }
spctl --assess --type execute "$stage/Godot.app"
mv -n "$stage/Godot.app" "$engine"
verify_engine "$engine"
printf 'Installed %s at %s\n' "$version" "$engine"
