# M08 realism report

M08 uses M07 (`e75c96e`) as its accepted comparison baseline. The integrated review includes matched renders, live play and timed Metal runs.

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

## Water physics and production gate

The detached Metal laboratory in `laboratories/water/` advances 2D depth and depth-integrated momentum with a first-order Rusanov flux, hydrostatic reconstruction and ping-pong storage buffers. Reflective faces represent solid obstructions. The 640 m coastal square rasterizes 149 actual exterior building footprints and the authored western river and shoreline. Grass, quay detail, fine drainage, bridge hydraulics and moving vessel dynamics are outside the raster model. The seaward ghost cells take their height from the shared event profile. [Hydrostatic reconstruction reference](https://publications.imp.fu-berlin.de/478/1/file_2004_siam.pdf)

| Verification case | Measured result |
| --- | --- |
| Resting lake with bathymetry and dry cells | Sub-micrometre reported depth drift and 0.0000016 m/s maximum residual speed |
| Dry-bed dam break | 4 cm contour travelled 36.88 m at 128² and 37.81 m at 256², versus 45.26 m analytically at the same contour. Integrated depth error decreased from 9.053 to 6.069 m² |
| Reflective obstacle | Dry cells inside the obstacle and 0.577 m water on the bypass. The downstream centre was still dry at the sample |
| Open inflow and outflow | 2554.87 m³ entered, 128.68 m³ exited and storage grew by 2426.18 m³. Relative budget residual 0.0000010 |
| Coastal bend at 512² over 218 s | 1.25 m cells, 0.0060 s steps, 8.00 MiB buffers. 0.052 ms per step and 1.91 ms full readback. The berth peaked at 46.26 m at 133.77 s and retained 13.05 m after the target had returned to zero |
| Coastal bend at 1024² over 35 s | 0.625 m cells, 0.0030 s steps, 32.01 MiB buffers. 0.281 ms per step and 7.99 ms full readback. Berth elevation was 27.14 m at the end versus the 33.93 m target |

The isolated timings include submission and synchronization. Coast table CFL values were checked on the final grids, and no conservation or stability claim extends beyond the fixtures. The coarse coastal run showed substantial phase and drainage error, the early berth level was resolution-sensitive, and the fine run would consume roughly 12.5 ms per rendered frame at 8× playback and 60 FPS before rendering or readback. These results leave the solver outside production. [Raw Metal log](../../reports-local/m08/solver-metal.txt)

The production build retains one authoritative elevation model. Two offshore directional, dispersive swells taper before the shoreline. The artistic arc-length river profile supplies elevation and shares a bounded transport estimate for directional water detail, roof wash and ship contact. That estimate follows the channel tangent, weakens near its banks and reverses during recession. A rendered Metal channel sample measured (−1.19, 15.25) m/s against the CPU estimate (−1.15, 15.26) m/s. These velocities drive effects and are never fed back into the height field.

## Water rendering and protection

The indexed ocean mesh now refines the coast, rooftop and berth with seam-matched boundary fans. The rooftop transition narrows to 9.2 m outside the footprint, with a 0.88 m protection margin before the blend. The Metal probe 5 m outside the shore-facing edge read 37.22 m where the unrestricted wave measured 40.73 m. The deck remains covered by the separate overflow film while opaque ground and the boat constraints retain their existing collision behavior.

Ocean optics use depth-dependent absorption, cloud-filtered Fresnel reflection, slope-dependent refraction and shading that varies between open water, channel and flooded streets. Ultra adds a short, bounded screen-space reflection trace on flatter visible water. Off-screen scenery and transparent geometry remain limited to the sky fallback and authored response. The visual flood layer samples a 2 m texture derived from actual building and street footprints. It uses it to concentrate whitewater near buildings and stretch the pattern along street and channel headings. Independent geometric wakes and solved foam advection remain outside this implementation.

Position- and time-seeded instanced droplets run on the GPU. There are three glass-side, one rooftop and two hull-side emitters. Each active emitter draws up to 84, 260, 620 or 1200 droplets from Low through Ultra. Playback and pause take the same time as the water. The housing keeps its dry inside and 29.9% sustained glass coverage, while the roof and ship use separate thin overflow films. The ship keeps its fixed mooring and real moving-platform collision. Long white markings remain visible at some steep viewing angles on the height field. The pocketed spray, foam templates and scene colour traces are bounded effects.

- [Offshore wave](../../reports-local/m08/water/offshore-wave.png) · [Coastal impact](../../reports-local/m08/water/coastal-impact.png) · [Urban inundation](../../reports-local/m08/water/urban-inundation.png)
- [Apartment impact](../../reports-local/m08/water/glass-impact.png) · [Rooftop overflow](../../reports-local/m08/water/roof-overflow.png) · [Ship lateral impact](../../reports-local/m08/water/ship-lateral-impact.png)

## Environmental audio

Seven CC0 recordings supply wind, roof and window rain, city traffic, rigging, surf and runoff. The surf has a separate edited low-frequency layer. Eight short loops sit alongside two existing synthesised accents. Environment and water effects feed separate buses with interpolated low-pass filters and independent volume controls. The active listener changes exposure when moving among the three locations. Water and drainage emit from world-space positions, and the vessel plays port and starboard contact through two spatial sources.

The mix follows wave separation, sampled displacement and velocity, retained wetness, traffic and vessel contact. Approach rumble gives way to local rushing water and then drainage. Headless and Metal unified checks verified the transitions, closed-window cutoff and rooftop exposure. The video sampler captured the actual stereo game mix at 48 kHz. Peak was −5.83 dBFS with zero clipped samples. RMS ranged from −51.98 dBFS in the ordinary apartment to −29.95 dBFS during the roof segment. Those findings are objective. The available media channel could not present audio to the reviewing model for subjective listening.

- [Release gameplay with in-game audio](../../reports-local/m09/the-waves-gameplay.mp4) · [Level measurements](../../reports-local/m08/audio-levels.txt) · [Asset sources](../ASSETS.md)

## Integrated review

The left side of each pair is the accepted M07 build, instantiated from a temporary Git archive. The right side is the integrated build, with the same camera poses and equivalent event phases. Ship images preserve the deck-local view and time relative to the local crest. Outdoor static views use the same world coordinates. M07 runs in High, its maximum preset. The later capture uses Ultra.

| Subject | Matched renders |
| --- | --- |
| Apartment and residential district | [Interior](../../reports-local/m08/review/pairs/01-apartment.jpg) · [Opposite residences](../../reports-local/m08/review/pairs/02-residences.jpg) · [Skyline](../../reports-local/m08/review/pairs/03-skyline.jpg) |
| Rooftop and rainy city | [Roof and neighbours](../../reports-local/m08/review/pairs/04-rooftop.jpg) · [Rainy evening](../../reports-local/m08/review/pairs/05-city-rain.jpg) |
| Ship and river | [Sheltered deck](../../reports-local/m08/review/pairs/06-ship-interior.jpg) · [Berth](../../reports-local/m08/review/pairs/07-berth.jpg) · [River bend](../../reports-local/m08/review/pairs/14-river-bend.jpg) |
| Open water and inundation | [Deep ocean](../../reports-local/m08/review/pairs/08-deep-water.jpg) · [Approach](../../reports-local/m08/review/pairs/09-wave-approach.jpg) · [Coast](../../reports-local/m08/review/pairs/10-coastal-impact.jpg) · [Flooded streets](../../reports-local/m08/review/pairs/11-city-inundation.jpg) |
| Local impacts and recovery | [Apartment glass](../../reports-local/m08/review/pairs/12-glass-impact.jpg) · [Roof overflow](../../reports-local/m08/review/pairs/13-roof-overflow.jpg) · [Ship impact](../../reports-local/m08/review/pairs/15-ship-impact.jpg) · [Sustained surge](../../reports-local/m08/review/pairs/16-surge.jpg) · [Recession](../../reports-local/m08/review/pairs/17-recession.jpg) |

Differences are easiest to see in the rooftop sightline, new berth, offshore swell, roof edge, glass whitewater and surf at the coast. The apartment’s overall silhouettes and lighting remain restrained. Visible city modelling is still stylised and several lightly detailed facade types repeat. The visual review identified elongated foam markings on steep faces and prompted a revision to the foam coordinates. The two reflection paths retain their screen-space limits.

### Profile summary

The 1080p High matrix measured 69.2–76.7 FPS and Ultra measured 55.7–75.7 FPS with some cases running near display cadence. These measurements were taken before the final foam-coordinate revision. The 900p subset with the revision held 75.5–75.7 FPS with V-Sync across High and Ultra. Sample p95 and GPU times, memory and reproduction commands are in [Performance](../PERFORMANCE.md).

The final foam layout removes the dominant stretched lines in the coastal comparison. Some edge streaks remain along the vessel and local glass effect. The final 1080p V-Sync endurance run averaged 72.6 FPS in High and 62.9 FPS in Ultra, with p95 frame times of 15.62 and 18.86 ms. Each tier ran for 82 real seconds, covering a complete 4× event with observer changes. [Endurance measurements](../../reports-local/m08/review/endurance-1080p.txt)

Native Desktop Computer Use on the isolated Ultra window exercised movement aboard the ship, manual trigger, pause, the perspective selector, the 8× control, cinematic view and reset. Apartment and rooftop showed the same frozen 8.3-second event. Later the ship showed 34.4 m water and 39.2 m deck at 59.1 seconds. Switching to the apartment during the flood showed the dry carpet and intact glazing over a visible waterline. Reset restored the ordinary apartment before returning to pause.
