# Performance and storage

## Targets

Aim for 60 FPS at approximately 1920 × 1080 on the Apple M3 Pro with 36 GB unified memory, and at least 30 FPS during demanding water effects. Provide adjustable graphics quality. Aim for a finished application of 3–5 GB or smaller and an active project footprint below 10 GB including project caches and one export. Track external development tools separately.

Use reusable materials and meshes, instancing, LOD and culling, procedural buildings, texture atlases and compressed textures where they improve measured results. Prefer 1K and 2K textures and justify 4K assets. Limit baked simulations, pre-rendered video and unused asset packages.

## M00 measurement · 17 December 2026

```sh
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --print-fps --quit-after 600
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
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/ocean_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --disable-vsync --script res://tools/ocean_evidence.gd -- --benchmark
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
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/ocean_evidence.gd -- --benchmark --event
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
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/apartment_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

The raw log is `reports-local/m03/performance-vsync.txt`.
