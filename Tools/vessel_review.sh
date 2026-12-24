#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
variant=current
app="../TheWaves.app"
codesign --verify --deep --strict "$app"
out="${VESSEL_OUT:-Saved/Vessel/$variant}"
mkdir -p "$out"
touch "$out/start"
"$app/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -VesselReview >"$out/run.log" 2>&1
sed -n 's/^.*Display: VesselImage //p' "$out/run.log" | while IFS= read -r shot; do
  test "$shot" -nt "$out/start"
  cp "$shot" "$out/"
  sips -Z 520 "$shot" --out "$out/s${shot##*/}" >/dev/null
done
python3 - "$out" <<'PY'
import re,sys,pathlib
root=pathlib.Path(sys.argv[1])
data=(root/'run.log').read_text()
rows=[list(map(float,re.findall('=([-0-9.]+)',l))) for l in data.splitlines() if 'VesselDepth t=' in l]
assert len(rows)==101 and len(list(root.glob('Vessel_*.png')))==13
print('Time Deck MidWater Eye Water Clearance (metres)')
for row in rows[::10]: print(*row)
assert all(abs(r[2])<100 and abs(r[4])<100 for r in rows)
for name in ['VesselDepth','RoofDepth']:
    series=[float(l.split('clearance=')[1]) for l in data.splitlines() if name+' t=' in l]
    wet=sum(d<0 for d in series)
    print(name,'wet seconds',wet*.1,'minimum clearance',min(series))
    assert len(series)==101 and series[0]>0 and series[-1]>0 and 2<=wet<=60
print('Minimum',min(rows,key=lambda r:r[-1]),'submerged samples',sum(r[-1]<=0 for r in rows))
PY
test "$(grep -c 'VesselCamera PASS' "$out/run.log")" = 2
grep -q 'UpperRig canvas=' "$out/run.log"
