# Performance and storage

*The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2. Historical M00–M10.1 measurements below were originally captured under the earlier launcher name; reproduction commands now use `Launch The Waves.command`.*

## Targets

Aim for 60 FPS at approximately 1920 × 1080 on the Apple M3 Pro with 36 GB unified memory, and at least 30 FPS during demanding water effects. Provide adjustable graphics quality. Aim for a finished application of 3–5 GB or smaller and an active project footprint below 10 GB including project caches and one export. Track external development tools separately.

## M10 player configuration

Use **High**, **1920 × 1080**, **Use quality preset**, **V-Sync on** and **FPS limit Unlimited** on the tested 75 Hz monitor. On macOS a selected fixed FPS limit uses software pacing even if the saved V-Sync preference is on. Returning to Unlimited reactivates the saved sync preference. Ultra at 100% keeps the advanced lighting and reflections. A 30 FPS limit is available for steadier maximum-fidelity playback. Source and release measurements are reproduced with the diagnostic scene and native pack commands below.

In full-screen High on the tested 4096 × 2304 drawable, automatic scale is 46.875%, giving approximately 1920 × 1080 internally. The interface remains at the drawable resolution. Ultra and explicit scale settings preserve user control of the pixel budget. The renderer uses MetalFX Spatial when available for sub-native scales. [Godot scaling reference](https://docs.godotengine.org/en/4.8/tutorials/3d/resolution_scaling.html)

```sh
./'Launch The Waves.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn
./'Launch The Waves.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn -- --timing
./tools/profile_macos_pack.sh release/v1.0.0
./tools/profile_macos_pack.sh HEAD
```

Use reusable materials and meshes, instancing, LOD and culling, procedural buildings, texture atlases and compressed textures where they improve measured results. Prefer 1K and 2K textures and justify 4K assets. Limit baked simulations, pre-rendered video and unused asset packages.

## M00 measurement · 17 December 2026

```sh
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --print-fps --quit-after 600
du -sk -I .git -I .godot .
du -sk .godot /Applications/Godot.app
```

| Measurement | Result |
| --- | --- |
| Runtime | 8.60 seconds wall time, including startup |
| Rendering | Forward+ / Metal 4.0 / Apple M3 Pro |
| Resolution | 1920 × 1080 requested window size |
| Frame rate | Five printed samples at 75 FPS (13.33 ms per frame), with V-Sync enabled on the 75 Hz main display |
| Process memory | 284,884,992 bytes peak RSS (271.7 MiB) and 705,987,832 bytes peak macOS memory footprint (673.3 MiB), as reported by `time -l` |
| Source working tree | About 112 KiB allocated, excluding Git and Godot caches |
| Project-local Godot cache | 24 KiB allocated at measurement |
| Combined active source and cache | About 136 KiB allocated, excluding Git metadata |
| Godot application | About 127 MiB allocated separately under Applications |
| Export size | Unmeasured because M00 used the development runtime and created no export |

The run used the idle M00 lab and reached the refresh cap. Frame-time distributions, GPU headroom, and performance under water and city loads remain unmeasured. Use the same camera and resolution for future comparisons and record a representative uncapped run alongside the normal V-Sync run.

## M01 measured · 17 December 2026

Godot 4.8 Forward+ / Metal 4.0 on the 14-core M3 Pro. The profiling harness disabled canvas stretch so the 1920 × 1080 logical window also produced a **1920 × 1080 read-back framebuffer**. Low used a 70% 3D scale (approximately 1344 × 756), and Medium and High used full resolution. Each case spent 1.2 seconds warming up and at least 3 seconds sampling. Stress runs set wind to 95% and swell to 1.75×.

| View and preset | V-Sync FPS | Frame p50 / p95 | GPU p50 | V-Sync disabled FPS |
| --- | ---: | ---: | ---: | ---: |
| Near · Low | 75.5 | 13.37 / 15.35 ms | 3.47 ms | 75.6 |
| Near · Medium | 75.2 | 13.28 / 14.82 ms | 4.61 ms | 76.2 |
| Near · High | 75.6 | 13.35 / 14.40 ms | 4.71 ms | 75.7 |
| Elevated · Low | 75.5 | 13.32 / 14.98 ms | 3.66 ms | 76.2 |
| Elevated · Medium | 75.3 | 13.37 / 16.53 ms | 4.91 ms | 75.7 |
| Elevated · High | 75.6 | 13.30 / 15.40 ms | 5.50 ms | 76.1 |
| Near · High stress | 75.6 | 13.26 / 14.85 ms | 8.38 ms | 76.1 |
| Elevated · High stress | 75.7 | 13.27 / 14.71 ms | 8.56 ms | 75.7 |

Godot reported V-Sync mode 0 in the disabled run, but delivery still clustered around the 75 Hz display cadence. The GPU timings give a separate view of rendering cost. In that run, GPU medians were 3.94–5.48 ms and total frame p95 was 14.26–19.54 ms across the eight cases. These are short laboratory samples. They leave long-session, thermally saturated and shared-city performance open.

Peak process RSS was 324,796,416 bytes (309.8 MiB) with V-Sync and 322,764,800 bytes (307.8 MiB) with it disabled. The separate macOS peak memory footprints were 946,423,104 bytes (902.6 MiB) and 944,801,088 bytes (901.0 MiB). Neither value is a dedicated GPU memory measurement.

```sh
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --script res://tools/ocean_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --disable-vsync --script res://tools/ocean_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

The working checkout including the local engine and visual evidence was about 134 MiB after capture cleanup, and about 264 MiB including the retained external M00 app and registered external artifacts. M01 contains no standalone export. See the [ocean report](reports/M01_OCEAN_REPORT.md) for the footprint breakdown.

## M01.1 · Matched 1080p refinement run

The same V-Sync-on harness, hardware, viewpoints and quality tiers reported 75.5–75.6 FPS across all eight cases. Medium and High used a measured 1920 × 1080 framebuffer. Frame p95 was 13.96–14.93 ms and GPU medians were 3.43–5.31 ms. M01 baseline reported 75.2–75.7 FPS under the same setup. Peak RSS remained 309.8 MiB, with macOS peak memory footprint about 879 MiB. Log `reports-local/m01_1/performance-vsync.txt`.

## M02 · Event phases at 1080p

Actual read-back framebuffer and internal 3D resolution were 1920 × 1080 throughout. High preset, Forward+ / Metal 4.0, V-Sync enabled on the M3 Pro 75 Hz display. Each case warmed for 1.2 seconds and then measured at least 3 seconds of live simulation. Near crest starts measuring at 78.5 s and covers the advancing face and passage. Screenshots and video were collected in separate runs.

| Platform | Phase | FPS | Frame p50 / p95 (ms) | GPU p50 (ms) |
| --- | --- | ---: | ---: | ---: |
| Near | Ordinary | 75.5 | 13.35 / 14.53 | 5.69 |
| Near | Distant | 75.6 | 13.36 / 14.08 | 5.67 |
| Near | Mid distance | 75.6 | 13.32 / 14.17 | 5.38 |
| Near | Near crest | 75.6 | 13.31 / 14.18 | 5.32 |
| Near | Surge | 75.6 | 13.32 / 14.42 | 5.01 |
| Near | Recession | 75.6 | 13.35 / 14.54 | 5.02 |
| Elevated | Ordinary | 75.5 | 13.33 / 14.47 | 5.15 |
| Elevated | Distant | 75.6 | 13.29 / 14.60 | 5.09 |
| Elevated | Mid distance | 75.5 | 13.32 / 13.93 | 5.03 |
| Elevated | Near crest | 75.5 | 13.31 / 14.19 | 6.18 |
| Elevated | Surge | 75.7 | 13.32 / 14.61 | 8.26 |
| Elevated | Recession | 75.6 | 13.32 / 14.65 | 8.39 |

Peak RSS was 340,885,504 bytes (325.1 MiB). The macOS peak memory footprint was 801,309,992 bytes (764.2 MiB). GPU medians ranged from 5.01–8.39 ms. These short runs measured end-to-end rendering without isolating GPU frequency or thermal effects.

```sh
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --script res://tools/ocean_evidence.gd -- --benchmark --event
```

The underlying log is `reports-local/m02/performance-vsync.txt`.

## M03 · Apartment at actual 1080p

Forward+ / Metal 4.0 on the 14-core M3 Pro, High quality, V-Sync enabled at 75 Hz. The benchmark disabled canvas stretch for a measured 1920 × 1080 framebuffer and used full internal 3D scale. Each case warmed for 1.2 seconds and sampled three seconds of live rendering. Viewport captures and video were separate runs.

| View or phase | FPS | Frame p50 / p95 (ms) | GPU p50 (ms) |
| --- | ---: | ---: | ---: |
| Studio interior | 75.6 | 13.35 / 14.31 | 5.99 |
| Front residences | 75.5 | 13.33 / 14.51 | 5.55 |
| Right highway | 75.6 | 13.34 / 14.25 | 5.85 |
| Left ocean | 75.5 | 13.34 / 14.23 | 5.34 |
| Approaching crest | 75.5 | 13.34 / 14.36 | 6.03 |
| Peak glass interaction | 75.7 | 13.32 / 14.57 | 11.14 |
| Sustained surge | 75.7 | 13.35 / 14.69 | 11.31 |
| Recession | 75.7 | 13.27 / 14.56 | 11.04 |

Maximum RSS was 338,722,816 bytes (323.0 MiB). The separate macOS peak memory footprint was 806,454,592 bytes (769.1 MiB). Wet-window GPU cost was higher than the ordinary views. The frame rate remained near the display cap. This is a short run in the apartment blockout.

```sh
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --script res://tools/apartment_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

The raw log is `reports-local/m03/performance-vsync.txt`.

## M04 · Living Coastal City at 1080p

High preset, Forward+ / Metal 4.0, Apple M3 Pro with 36 GB unified memory. The drawable framebuffer and internal 3D resolution both measured 1920 × 1080. Each view warmed for 1.2 s and measured at least 3 s. The V-Sync run used the active 120 Hz display mode. The uncapped run reported V-Sync mode 0.

| View / event phase | V-Sync FPS | V-Sync frame p50 / p95 (ms) | V-Sync GPU p50 (ms) | Uncapped FPS | Uncapped frame p50 / p95 (ms) | Uncapped GPU p50 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Interior | 120.5 | 8.21 / 9.78 | 6.09 | 137.5 | 7.09 / 9.80 | 5.83 |
| Front residential | 120.2 | 8.46 / 9.91 | 6.70 | 134.6 | 7.21 / 9.28 | 6.47 |
| Right highway | 120.4 | 8.34 / 9.47 | 7.51 | 126.7 | 7.94 / 9.38 | 7.39 |
| Left ocean and skyline | 120.4 | 8.29 / 9.66 | 5.64 | 147.0 | 6.27 / 10.43 | 5.21 |
| Distant crest | 119.7 | 8.34 / 10.20 | 5.56 | 146.3 | 6.35 / 9.78 | 5.23 |
| Close crest | 119.3 | 8.28 / 10.62 | 5.71 | 137.5 | 7.01 / 10.72 | 5.49 |
| Peak glass | 120.3 | 8.30 / 10.09 | 5.83 | 132.8 | 7.49 / 10.35 | 5.60 |
| Sustained surge | 120.3 | 8.25 / 9.98 | 5.75 | 145.8 | 6.41 / 9.71 | 5.45 |
| Recession | 119.7 | 8.36 / 10.20 | 5.84 | 143.5 | 6.58 / 9.82 | 5.55 |
| Empty highway | 120.4 | 8.28 / 9.65 | 7.49 | 126.1 | 8.01 / 9.58 | 7.39 |

Peak RSS was 353.2 MiB with V-Sync and 352.9 MiB uncapped. macOS reported peak memory footprints of 820.1 and 822.1 MiB respectively. The highway views had the highest GPU medians. The uncapped and GPU measurements show the tested views clear the 60 FPS target. Timings are aggregated by viewport and do not isolate individual shaders. The M03.1 run used a 75 Hz mode and 325.7 MiB peak RSS. Avoid using the change in display-limited FPS as a before-and-after speedup.

Low sets the internal 3D scale to 70% and reduces water and glass quality. Medium and High render the full framebuffer. High adds FXAA, higher water/interaction quality and city SSAO. The raw logs are `reports-local/m04/performance-vsync.txt` and `performance-uncapped.txt`.

## M04.1 · Continuous city

High, actual 1920 × 1080, Forward+ / Metal. The final M04.1 timing logs are `reports-local/m04_1/performance-vsync-final.txt` and `performance-uncapped.txt`. The uncapped run ranged from 122.1 to 134.3 FPS. See the [M04.1 report](reports/M04_1_CITY_REFINEMENT_REPORT.md).

## M05 · Rooftop and shared city at 1080p

Apple M3 Pro with 36 GB unified memory, Forward+ / Metal 4.0, High. Both the read-back framebuffer and internal rendering scale were 1920 × 1080. Each case warmed for 1.2 s and sampled at least 3 s. The capped run used the active 120 Hz display mode. The other run explicitly recorded V-Sync mode 0.

| View / phase | V-Sync FPS | Frame p50 / p95 (ms) | GPU p50 (ms) | Uncapped FPS | Frame p50 / p95 (ms) | GPU p50 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Apartment · room | 119.7 | 8.32 / 9.32 | 6.37 | 120.8 | 8.23 / 9.09 | 7.64 |
| Apartment · highway | 120.7 | 8.31 / 9.38 | 7.73 | 123.0 | 8.15 / 9.37 | 7.65 |
| Apartment · ocean | 120.4 | 8.31 / 9.38 | 6.59 | 132.1 | 7.73 / 9.13 | 6.91 |
| Roof · ordinary | 120.3 | 8.36 / 9.42 | 5.79 | 130.7 | 7.80 / 10.28 | 5.77 |
| Roof · distant crest | 120.7 | 8.32 / 9.53 | 5.79 | 132.2 | 7.61 / 10.61 | 5.76 |
| Roof · urban flood | 119.7 | 8.36 / 9.56 | 5.77 | 128.4 | 7.82 / 10.88 | 5.90 |
| Roof · peak | 120.6 | 8.22 / 9.62 | 5.59 | 135.7 | 7.64 / 10.08 | 5.62 |
| Roof · hold | 120.3 | 8.25 / 9.57 | 5.80 | 133.3 | 7.71 / 9.71 | 6.08 |
| Roof · recession | 120.6 | 8.30 / 9.65 | 5.48 | 141.4 | 7.09 / 10.65 | 4.86 |

Process peak RSS was 366.8 MiB in the V-Sync run and 366.6 MiB uncapped. The corresponding macOS peak memory footprints were 827.6 and 831.9 MiB. Twelve switches during the active surge measured 8.13 ms median and 52.70 ms maximum to the next drawn frame with V-Sync, and 7.34 ms median and 35.43 ms maximum uncapped. This includes render scheduling and is not a measurement of selector code alone.

Compared with M04 uncapped, the three matched apartment views (room, highway, ocean) went from 137.5 / 126.7 / 147.0 FPS to 120.8 / 123.0 / 132.1 FPS. GPU medians changed from 5.83 / 7.39 / 5.21 ms to 7.64 / 7.65 / 6.91 ms. These cases render a substantially denser shared city, with the additional rooftop building and local wave branch in place. M04.1 already increased the ocean view to 6.82 ms. These timings have no per-pass breakdown. Distant buildings use batched silhouettes, rooftop effects touch a limited area, and all measured High cases clear 60 FPS.

Low retains its 70% internal resolution and reduced water and glass detail. Medium and High use full-resolution rendering. High adds FXAA, SSAO and higher water quality. Low also reduces the detail of the deck’s wet-surface normals. Logs are under `reports-local/m05/`.

## M06 · Three perspectives at 1080p

Apple M3 Pro, 36 GB, Forward+ / Metal 4.0, High. The framebuffer and 3D resolution were both read back at 1920 × 1080. Each case warmed for 1.2 s and sampled at least 3 s. The V-Sync run had a cadence near 75 Hz. The uncapped run reported V-Sync mode 0. A separate pre-existing Godot window was open during measurement.

| View or phase | V-Sync FPS | Frame p50 / p95 (ms) | GPU p50 (ms) | Uncapped FPS | Frame p50 / p95 (ms) | GPU p50 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Apartment · ordinary | 75.6 | 13.36 / 14.73 | 6.73 | 139.7 | 7.30 / 8.55 | 7.03 |
| Roof · ordinary | 75.6 | 13.36 / 14.63 | 6.19 | 150.8 | 6.61 / 8.16 | 6.33 |
| Ship · ordinary | 57.6 | 13.15 / 14.72 | 7.42 | 129.7 | 7.73 / 9.43 | 7.64 |
| Ship · distant | 75.8 | 13.32 / 14.77 | 6.23 | 150.6 | 6.65 / 8.34 | 6.31 |
| Ship · rise | 75.6 | 13.34 / 14.76 | 6.15 | 167.3 | 5.93 / 7.80 | 5.82 |
| Ship · lateral impact | 75.6 | 13.34 / 14.71 | 6.69 | 139.1 | 7.22 / 8.96 | 7.12 |
| Ship · sustained | 75.5 | 13.33 / 14.60 | 6.53 | 143.4 | 7.05 / 8.68 | 6.93 |
| Ship · recession | 75.5 | 13.35 / 14.99 | 6.88 | 136.0 | 7.40 / 9.33 | 7.24 |

The capped ordinary ship case averaged 57.6 FPS with a 14.72 ms frame p95. Its uncapped repeat averaged 129.7 FPS with a 9.43 ms p95 and a 7.64 ms GPU median. The elapsed average in the capped case includes stalls outside the central frame-time percentiles. The other V-Sync cases ran at 75.5–75.8 FPS. Across all uncapped cases, GPU medians ranged from 5.82 to 7.64 ms.

Fifteen switches during the event took a median 12.76 ms and maximum 50.48 ms to the next drawn frame with V-Sync. The uncapped measurements were 6.51 ms and 35.19 ms. Peak RSS was 386.7 MiB capped and 387.8 MiB uncapped, versus 366.6 MiB for the M05 uncapped run. macOS peak memory footprint was 823.6 MiB capped and 857.1 MiB uncapped.

The uncapped M05 apartment and roof ordinary cases measured 120.8 and 130.7 FPS. M06 recorded 139.7 and 150.8 FPS at the equivalent camera poses. The GPU medians changed from 7.64 and 5.77 ms to 7.03 and 6.33 ms. The busier roof draw cost about 0.56 ms more GPU time in the sampled run. Display cadence and concurrent load differed, so these short timings do not isolate the cost of the new location. Mesh refinement and spray are bounded to the berth. Low retains reduced water quality, 70% internal scale and attenuated side spray. Medium and High retain full resolution, and High still adds SSAO and FXAA. Raw logs are in `reports-local/m06/`.

## M07 · Rainy coast and unified experience

Apple M3 Pro, Forward+ over Metal 4.0, High, actual 1920 × 1080 framebuffer and internal resolution. The world samples warmed for 1.2 s and sampled for at least 3 s. The repeat ordinary ship case ran without another Godot window. The uncapped run reported V-Sync mode 0 yet stayed near the 75 Hz window cadence across this checkpoint. Both modes are reported as measured.

| View or phase | V-Sync FPS | Frame p50 / p95 (ms) | GPU p50 (ms) | V-Sync disabled FPS | Frame p50 / p95 (ms) | GPU p50 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Apartment · ordinary | 75.6 | 13.34 / 15.73 | 6.94 | 75.8 | 13.33 / 18.43 | 6.69 |
| Roof · ordinary | 75.6 | 13.34 / 15.75 | 6.13 | 75.8 | 13.28 / 17.70 | 6.08 |
| Ship · ordinary | 75.4 | 13.31 / 14.80 | 7.51 | 76.0 | 13.30 / 17.52 | 7.57 |
| Ship · distant | 75.5 | 13.33 / 14.77 | 7.22 | 75.7 | 13.35 / 17.75 | 7.18 |
| Ship · rise | 75.6 | 13.33 / 14.83 | 8.78 | 75.7 | 13.29 / 16.32 | 8.51 |
| Ship · lateral impact | 75.7 | 13.33 / 15.19 | 11.40 | 75.7 | 13.03 / 18.32 | 10.97 |
| Ship · sustained | 75.6 | 13.23 / 16.93 | 11.57 | 75.7 | 13.12 / 18.15 | 11.10 |
| Ship · recession | 75.7 | 13.22 / 16.03 | 11.65 | 75.7 | 13.07 / 16.48 | 11.28 |

Title selection to the first drawn world frame was 12.88 ms with V-Sync and 12.68 ms with it disabled. Fifteen switches during the event measured median 11.80 / 11.94 ms and maximum 45.09 / 32.90 ms respectively. Peak RSS was 439.8 / 438.5 MiB. macOS peak memory footprint was 1,020.7 / 1,019.2 MiB.

M06's capped ordinary ship sample averaged 57.6 FPS, with 7.42 ms GPU median. In the comparable latest capped case it measured 75.4 FPS and 7.51 ms. Post-bend ship views are more expensive than the former straight-channel views, with capped GPU medians up to 11.65 ms versus 6.88 ms in M06. Those phases include denser riverside geometry, curved water shading and the rain presentation. The benchmark records viewport totals and cannot isolate their individual costs. The capped sampled cases clear 60 FPS. Raw logs are under `reports-local/m07/`.

## M08 integrated rendering on M3 Pro

Godot 4.8 Forward+ / Metal, 36 GB unified memory. Framebuffer size was read back in the benchmark, with full render scale in High and Ultra. The 1080p matrix covers the 13 stage and viewpoint combinations listed in the realism report. The 900p subset covers eight views and uses the revised foam mapping. Medians measure GPU frame work; system delivery near 75 Hz persisted in some V-Sync-disabled cases. Peak process RSS was 620 MiB in the 1080p matrix and 728 MiB in the 900p run. Both recorded zero swaps.

| Resolution and preset | V-Sync status | FPS range | Highest case p95 | Highest GPU p50 |
| --- | --- | ---: | ---: | ---: |
| 1920 × 1080 High | Off, some samples near display cadence | 69.2–76.7 | 19.34 ms | 14.44 ms |
| 1920 × 1080 Ultra | Off, some samples near display cadence | 55.7–75.7 | 19.86 ms | 18.04 ms |
| 1600 × 900 High | On, 75 Hz display | 75.5–75.6 | 16.19 ms | 10.39 ms |
| 1600 × 900 Ultra | On, 75 Hz display | 75.6–75.7 | 16.87 ms | 12.74 ms |

Ultra at full 1080p with V-Sync is the review configuration. The sheltered ship with wide water coverage was the heaviest measured 1080p case. High trades the Ultra screen effects for steadier headroom. The production water runs in material shaders and the authoritative analytic sampler. The detached numerical solver adds no GPU dispatches to these frame timings. Up to 1,200 impact droplets per active emitter are visible in Ultra. [Raw 1080p log](../reports-local/m08/review/profile-1080p.txt) · [Raw 900p log](../reports-local/m08/review/profile-900p.txt)

An isolated 1080p endurance run with the final foam mapping held V-Sync on and ran each tier for 82 real seconds at 4× simulation speed. The observer changed among the three locations and reached the fully receded state around 328 simulation seconds. High averaged 72.6 FPS, with 15.62 ms p95, 16.40 ms p99 and 11.95 ms median GPU time. Ultra averaged 62.9 FPS, with 18.86 ms p95, 19.86 ms p99 and 15.18 ms median GPU time. Peak RSS was 597 MiB with zero swaps. A longer thermal saturation run remains unmeasured. [Endurance log](../reports-local/m08/review/endurance-1080p.txt)

```sh
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --script res://tools/realism_evidence.gd -- --endurance
/usr/bin/time -l ./'Launch The Waves.command' --resolution 1920x1080 --disable-vsync --script res://tools/realism_evidence.gd -- --profile
```
