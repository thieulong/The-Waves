#!/bin/bash
# Publish only a completed Mac stage. Keep the old game until validation succeeds.
set -eu
cd "$(dirname "$0")/.."
stage=Saved/StagedBuilds/Mac/TheWaves.app
game=../TheWaves.app
test -x "$stage/Contents/MacOS/TheWaves"
find "$stage" -name '*.pak' -size +1M | grep -q .
codesign --verify --deep --strict "$stage"
test "$(basename "$PWD")" = "The Waves"
if [[ -e "$game" ]]; then trash "$game"; fi
mv "$stage" "$game"
codesign --verify --deep --strict "$game"
if [[ -d Binaries/Mac/TheWaves.app ]]; then trash Binaries/Mac/TheWaves.app; fi
echo "$PWD/$game"
