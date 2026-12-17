# M03.1 apartment refinement

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

## Design and implementation

The apartment moves to level 11 at 33 m. Room dimensions remain 6 × 6 m with a 3 m ceiling and a 2.84 m glazing opening. The host, spawn, glass, water mask and fixtures use the shared floor definition. The interior has a charcoal carpet, a television facing the bed, a bag, magazines, socks, a charger and cable. The material shader's original hard-edged lattice produced visible grain. Smooth interpolation, smaller contrast and a footprint filter reduce it while retaining textile and wood variation.

The raised front windows face white residential blocks with railings, recessed bays, rooftop services and height variation. The highway now runs along Z between the host and those towers, extending inland in the right-hand view. The left glazing retains the harbour and crest bearing. The user's photo informed the foreground/middle/distant arrangement. See [world layout](../WORLD_LAYOUT.md).

## Water and traffic

The apartment preset uses a 40 m crest, a taller 33.93 m surge, a 65 s hold and a 120 s recession. A 195 m crest width keeps the taller front shaped and continuous. Initial distance and propagation speed remain 2,000 m and 25 m/s. The shared equation still drives geometry, glass and traffic. The mean sustained glass coverage was **29.9%**, with the sampled means ranging from 12.4% to 50.8%. The main crest briefly covered every pane. A darker, greyer ocean retains local translucency. Directional exterior foam is rendered on the actual water near the host, with impact-driven glass foam, clustered bubbles and downward residual streaks.

Traffic samples water on its road positions. Cars stop at 0.22 m of local inundation and disappear only when the sampled level is above the top of the corresponding vehicle. Reset reproduces the original vehicle positions. The default event clears all six lanes, including after recession. This visual state machine holds vehicles in place until obscured.

## Verification and evidence

Headless and Metal graphical tests passed, including the level-11 spawn, bearings, protection at three heights, active exterior water, coverage, residue, the moving road axis, inundation transitions and deterministic reset. I also walked toward the glazing in the live apartment, inspected the higher residential outlook, triggered and paused the event, inspected the calibrated panel and reset. The individual water phases and all window bearings are documented through reproducible viewport capture.

Matched M03 and M03.1 views are under `reports-local/m03_1/before/` and `after/`. Interior framing is translated with the raised floor. The road view is additionally re-aimed along the corrected corridor. The evidence includes TV, foam, peak dry interior, sustained surge, post-event highway and an overhead layout. The High preset remained around 75 FPS at a measured 1920 × 1080 in the ten-case 75 Hz V-Sync run. The raw log is `reports-local/m03_1/performance-vsync.txt`. No external software or assets were required for this milestone.
