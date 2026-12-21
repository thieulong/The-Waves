# Shared command-line settings for matched benchmarks and the optional launcher.
base="sg.ViewDistanceQuality 3,sg.AntiAliasingQuality 3,sg.ShadowQuality 0,sg.GlobalIlluminationQuality 0,sg.ReflectionQuality 0,sg.PostProcessQuality 0,sg.TextureQuality 3,sg.EffectsQuality 3,sg.FoliageQuality 3,sg.ShadingQuality 3,sg.LandscapeQuality 3,r.ScreenPercentage ${BENCH_SCALE:-100},r.DynamicRes.OperationMode 0,r.VSync 0"
if [[ ${BENCH_BALANCED:-0} == 1 ]]; then
  base+=",r.TSR.History.ScreenPercentage 100,r.TSR.History.UpdateQuality 1,r.VolumetricFog.GridPixelSize 16,r.TranslucencyLightingVolume.Dim 32"
fi
# Mirror the in-game Balanced overrides when explicitly requested.
if [[ ${BENCH_PLAY:-0} == 1 ]]; then
  base+=",sg.AntiAliasingQuality 2,r.Lumen.DiffuseIndirect.Allow 0,r.Lumen.Reflections.Allow 0,r.VolumetricCloud 1,r.VolumetricFog 1"
fi
