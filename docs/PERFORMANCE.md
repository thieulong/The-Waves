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
