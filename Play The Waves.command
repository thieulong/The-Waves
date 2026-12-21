#!/bin/bash
set -eu
cd "$(dirname "$0")"
exec Builds/Mac/TheWaves.app/Contents/MacOS/TheWaves -windowed -ResX=1600 -ResY=900 -ForceRes -NoSplash
