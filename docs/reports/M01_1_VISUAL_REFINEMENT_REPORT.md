# M01.1 ocean and atmosphere refinement

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

The approved M01 wave evaluator and clock remain unchanged. The visible ocean uses darker blue-green base scattering, darker trough response, depth-dependent attenuation with shallow turquoise transmission, and the existing Fresnel and bounded screen-space refraction. A spatial gust field and offset ripple phases break up uniform highlight bands. Sparse whitecaps depend on wind, positive crest lift, surface slope and drifting patches. Low quality omits the whitecap pass.

The default sky is an artistic 5:30 PM coastal preset. An approximately 11° soft light, a thicker grey-blue cloud deck and muted warm light openings replace the brighter M01 atmosphere. The sky and reflections share the cloud field and light direction. This preset uses no astronomical clock.

## Verification

- Graphical M01 and M00 regressions passed on Godot 4.8, Forward+ and Metal. The wave evaluator still passed the GPU agreement test with a 0.01207 m maximum elevation difference at its readback precision.
- Direct macOS Computer Use verified live deck switching, the control panel, moving the wind slider to 100%, pause and resume, and walking back on the elevated deck. Mouse drag was attempted while captured. The direct screenshot clearly verified movement. Injected look tests cover yaw and pitch reproducibly.
- Matched viewport captures use 1280 × 720 and simulation time 7.25 s. The near-water, elevated, refraction, strong-wind and sky views use the same pose and quality in both versions. The final frames show darker water and a visibly thicker cloud layer. The submerged fixture remains visible. Regular bands can still appear on some wave slopes.
- The equivalent 1920 × 1080 benchmark measured 75.5–75.6 FPS across all eight cases, against 75.2–75.7 FPS for M01. High under significant wind and swell measured 75.5 FPS from each platform. Low retains a 70% internal 3D scale. V-Sync was enabled. See [performance details](../PERFORMANCE.md).

## Evidence and install

`reports-local/m01_1/before/` and `after/` contain paired files for near water (`01-near-surface.png`), elevated (`02-elevated.png`), refraction (`03-refraction.png`), strong wind (`05-high-wind.png`) and sky (`07-sky.png`). The motion preview is `reports-local/m01_1/late-afternoon.mp4`. Files are local and excluded from both Godot imports and Git.

The local engine remained the default. With Paul's explicit approval, the redundant external bundle was verified and removed, freeing about 127 MiB as measured before removal. Project runtime data and shared tools remain registered separately.
