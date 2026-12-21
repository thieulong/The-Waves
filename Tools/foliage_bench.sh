#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export RENDER_OUT=Saved/FoliageLab
TREE_VIEWS=1 Tools/render_bench.sh full
ORIGINAL_TREES=1 Tools/render_bench.sh full2
Tools/render_bench.sh trees lamps shader both
