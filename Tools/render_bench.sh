#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app=${RENDER_APP:-../TheWaves.app}
flags=()
if [[ ${TREE_VIEWS:-0} == 1 ]]; then flags+=(-TreeViews); fi
if [[ ${ORIGINAL_TREES:-0} == 1 ]]; then flags+=(-OriginalTrees); fi
codesign --verify --deep --strict "$app"
out=${RENDER_OUT:-Saved/RenderLab}
mkdir -p "$out"
. Tools/render_profile.sh
for mode in "$@"; do
  [[ "$mode" =~ ^[a-z]+[0-9]*$ ]] || exit 2
  probe=${mode%%[0-9]*}
  extra=""
  case "$probe" in
    full|rain|mist|windows|city|water|trees|shader|both|lamps) ;;
    refraction) extra=",r.Water.SingleLayer.Refraction.Culling 1,r.Water.SingleLayer.Refraction.DistanceCulling 6000" ;;
    reflection) extra=",r.Water.SingleLayer.Reflection 0" ;;
    direct) extra=",ShowFlag.DirectLighting 0" ;;
    sky) extra=",ShowFlag.SkyLighting 0" ;;
    volume) extra=",r.TranslucencyLightingVolume 0" ;;
    compact) extra=",r.TranslucencyLightingVolume.Dim 32" ;;
    light) extra=",ShowFlag.Lighting 0" ;;
    shadow) extra=",ShowFlag.DynamicShadows 0" ;;
    clouds) extra=",r.VolumetricCloud 0" ;;
    fog) extra=",ShowFlag.Fog 0" ;;
    opaque) extra=",ShowFlag.Translucency 0" ;;
    *) exit 2 ;;
  esac
  log="$out/$mode.log"
  touch "$out/start"
  "$app/Contents/MacOS/TheWaves" -windowed -ResX=${BENCH_X:-1280} -ResY=${BENCH_Y:-720} -ForceRes -NoSplash -stdout -FullStdOutLogOutput -WaterBench "${flags[@]+"${flags[@]}"}" "-RenderProbe=$probe" "-ExecCmds=$base$extra" > "$log" 2>&1
  shot=$(sed -n 's/^.*Display: RenderShot //p' "$log" | head -1)
  test "$shot" -nt "$out/start"
  cp "$shot" "$out/$mode.png"
  sips -Z 480 "$shot" --out "$out/$mode-small.png" >/dev/null
  if [[ ${TREE_VIEWS:-0} == 1 ]]; then
    for i in 0 1 2 3 ${STREET_VIEWS:+4 5 6 7} ${DISTRICT_VIEWS:+8 9 10} ${FLEET_VIEWS:+11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27}; do
      view="$(dirname "$shot")/TreeView$i.png"
      test "$view" -nt "$out/start"
      cp "$view" "$out/$mode-$i.png"
      sips -Z 480 "$view" --out "$out/$mode-$i-small.png" >/dev/null
    done
  fi
  python3 - "$log" <<'PY'
import sys,statistics as st,re
log=open(sys.argv[1]).read()
assert 'FacadeResponse PASS' in log, 'Building response regression failed or missing'
name,count=re.search(r'Display: RenderProbe (\w+) edits=(\d+)',log).groups()
rows=[]
for line in log.splitlines():
    if 'Display: SurfaceBench ' not in line: continue
    t,start=map(float,line.split('SurfaceBench ')[1].split()[:2])
    if t>=82 or rows and t<rows[-1][0]: break
    if t>=70: rows.append((t,start))
assert rows[0][0]<70.5 and rows[-1][0]>81.5
dt=[(b[1]-a[1])*1000 for a,b in zip(rows,rows[1:])]
print(sys.argv[1],count,'edits',len(dt),'intervals, FPS %.2f mean %.2f p95 %.2f ms'%(1000/st.mean(dt),st.mean(dt),st.quantiles(dt,n=20)[18]))
PY
done
