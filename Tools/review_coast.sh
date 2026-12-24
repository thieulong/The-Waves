#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="${RENDER_APP:-../TheWaves.app}"
out="$PWD/Saved/Comparison/Coast"
mkdir -p "$out"
touch "$out/run-start"
codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout \
    -FullStdOutLogOutput -WavesPlayabilityReview -ReviewStartMenu \
    -ExecCmds="csvprofile frames=100" > "$out/runtime.log" 2>&1
grep -F '[WavesReview] RESULT PASS' "$out/runtime.log"
if grep -E 'Ensure condition failed|Fatal error:' "$out/runtime.log"; then
    echo "Runtime assertion during the packaged game review" >&2
    exit 1
fi
source_dir=$(sed -n 's/^.*Screenshot directory: //p' "$out/runtime.log" | head -1)
for view in start controls locations settings weather playback ingame returned apartment roof coast approach roof-crest ship ship-crest; do
    test "$source_dir/$view.png" -nt "$out/run-start"
    cp -p "$source_dir/$view.png" "$out/$view.png"
done
profile=$(sed -n 's/^.*Writing CSV to file : //p' "$out/runtime.log" | head -1)
if test -f "$profile" && test "$profile" -nt "$out/run-start"; then
    cp "$profile" "$out/startup.csv"
fi
awk -F '[][]' '/WavesReview.*Screenshot directory|WavesReview.*RESULT PASS/ {
    split($2,t,/[.:-]/)
    seconds=t[4]*3600+t[5]*60+t[6]+t[7]/1000
    if (seen++ && seconds>begin) printf "Review throughput including captures %.2f fps\n",($4-frame+1000)%1000/(seconds-begin)
    begin=seconds
    frame=$4
}' "$out/runtime.log"
