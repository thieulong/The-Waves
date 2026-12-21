#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app=${WATER_APP:-Builds/Mac/TheWaves.app}
codesign --verify --deep --strict "$app"
mkdir -p Saved/WaterLab
for mode in "$@"; do
  case "$mode" in
    full*) arg="-ExecCmds=csvprofile frames=120" ;;
    small*) arg=-SmallSurface ;;
    frozen*) arg=-FreezeSurface ;;
    opaque*) arg='-ExecCmds=ShowFlag.Translucency 0' ;;
    half*) arg='-ExecCmds=r.SeparateTranslucencyScreenPercentage 50' ;;
    scale*) arg='-ExecCmds=r.ScreenPercentage 65' ;;
    both*) arg='-ExecCmds=r.ScreenPercentage 65,r.SeparateTranslucencyScreenPercentage 50' ;;
    *) exit 2 ;;
  esac
  log="Saved/WaterLab/$mode.log"
  "$app/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -WaterBench "$arg" > "$log" 2>&1
  profile=$(sed -n "s/^.*Writing CSV to file : //p" "$log" | head -1)
  if test -f "$profile"; then cp "$profile" "Saved/WaterLab/$mode.csv"; fi
  python3 - "$log" <<'PY'
import sys,statistics as st
data=[line.split('SurfaceBench ')[1].split() for line in open(sys.argv[1]) if 'SurfaceBench ' in line]
assert data and float(data[-1][0])>81.5
rows=[list(map(float,d[:4])) for d in data if 70<=float(d[0])<82]
dt=[(b[1]-a[1])*1000 for a,b in zip(rows,rows[1:])]
print(sys.argv[1],data[-1][-1],len(dt),'intervals, fps %.2f frame mean %.2f p95 %.2f mesh %.2f materials+spray %.2f ms'%(1000/st.mean(dt),st.mean(dt),st.quantiles(dt,n=20)[18],st.mean(r[2] for r in rows),st.mean(r[3] for r in rows)))
PY
done
