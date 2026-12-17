# M08 realism report

M08 is in progress. M07 (`e75c96e`) is the accepted baseline. Capture comparisons and full play-through review are scheduled for M08.6.

## Geography

Checkpoint `13dff80` moved the existing ship to the west bank, increased the channel excursion from 65 to 103 m, added rooftop neighbours and clustered the 46–184 m coastal towers around a low approach corridor. It retained the apartment’s 910 m inland placement, six-lane highway and established weather and observation coordinates. The active wave is shared across perspectives. Its channel remapping estimates arc length and steering with an analytic field. [World geometry](../WORLD_LAYOUT.md)

Apartment, rooftop, ship and unified checks passed headlessly and in Forward+ on Metal. The routed GPU elevation passed the berth sampler check and measured hull crest age was 55.87 s. Rendered 1280 × 720 inspection confirmed the west-bank hull alignment, the approach gap and varied rooftop layers. The shoreline remains a piecewise planar mesh.

- [Coastal approach](../../reports-local/m08/27-wave-between-coastal-towers.png)
- [Rooftop neighbours](../../reports-local/m08/25-rooftop-neighbours.png)
- [River plan](../../reports-local/m08/24-curved-river-plan.png)
- [West-bank berth](../../reports-local/m08/01-wooden-ship-and-river.png)

## Environment assets

Thirteen verified CC0 maps are active across the apartment, city, roof and ship. The project retains precise source and imported sizes, colour space and map usage in the [asset register](../ASSETS.md). Curved hull panels and deck details preserve the established observer constraints. Fine bedding folds and instanced irregular foliage now contribute geometry and material response at the authored cameras. [Environment captures](../../reports-local/m08/environment/)

## Lighting and weather

Low renders at 70% scale, Medium at 92%, and High and Ultra at full scale by default. High uses FXAA and SSAO. Ultra adds TAA, longer blended shadows, SSR and SSIL. Ultra has a local box-projected room reflection probe. The sky supplies broad reflected light at every tier. Layered distance and height fog, AgX exposure, fine glass droplets, wet road patches, and ripple normals on the exposed roof share the evening atmosphere. The ship deck becomes wetter outside the shelter.

Godot 4.8 Forward+ / Metal rendered a 1920 × 1080 test matrix on the M3 Pro. External V-Sync was disabled in the runtime, and some samples still ran near display cadence. Each case sampled three seconds after warm-up. Figures precede the addition of the local probe and revised sky radiance.

| Preset or feature test | Apartment FPS / GPU p50 ms | Wet street FPS / GPU p50 ms |
| --- | ---: | ---: |
| Low | 75.7 / 5.41 | 75.7 / 5.76 |
| Medium | 76.1 / 6.52 | 76.1 / 8.13 |
| High | 76.5 / 9.69 | 67.5 / 14.88 |
| Ultra | 71.7 / 14.00 | 51.9 / 19.11 |
| Ultra without SSIL | 78.4 / 12.64 | 51.4 / 19.38 |
| Ultra without SSR | 72.1 / 13.89 | 50.3 / 20.12 |
| Ultra without TAA | 76.6 / 12.88 | 51.9 / 19.19 |
| Ultra with global volumetric fog | 65.2 / 15.41 | 46.1 / 21.99 |

Global volumetric fog was dropped after adding little useful depth to the wet street while raising the GPU median by 2.88 ms. The Ultra wet-street sample had 22.00 ms p95 frame time. Peak RSS for the full matrix was 809 MiB and macOS reported zero swaps. Reflections through transparent glass still use the sky and the authored glass response. Global illumination beyond SSIL and the local probe remains unbaked. [Godot environment reference](https://docs.godotengine.org/en/4.8/classes/class_environment.html) · [Metal matrix](../../reports-local/m08/lighting-matrix.txt)
