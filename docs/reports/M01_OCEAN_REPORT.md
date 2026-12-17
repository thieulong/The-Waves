# M01 Ocean Laboratory report

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

## 1. Result

The Ocean Laboratory is the default launch experience. It has rolling blue swells, wind-dependent surface ripples, moving overcast cloud layers, and two protected first-person platforms. The original M00 laboratory is available through the same launcher. Engineering validation is complete. Final aesthetic approval remains with Paul and the technical architect.

## 2. Water model

Four directional sinusoidal components use 48, 27, 15 and 8.5 m wavelengths with amplitudes 0.39, 0.23, 0.13 and 0.07 m before the swell multiplier. A configurable second harmonic sharpens each crest. Components have different directions, speeds from deep-water dispersion and initial phases. This is a vertical height-field approximation of wind-driven waves suitable for the fixed ocean laboratory.

## 3. Mesh and shaders

One indexed radial mesh uses 23,809 vertices and 47,424 triangles. Approximately 0.72 m ring spacing near the origin widens beyond 43 m. All adjacent rings share the same topology without tile seams. Shorter swells attenuate before the longest swells in the outer view. The atmospheric blend hides the outer disk. Fine wave detail perturbs normals with spatially varied phases and screen-derivative filtering.

## 4. Shared state

`OceanState` owns elapsed simulation time, pause, base elevation and the environmental settings. `elevation_at(position_xz, seconds)`, `displacement_at(...)` and `normal_at(...)` evaluate explicit timestamps in world metres. The camera view changes independently from the clock. Reset restores time zero, the near deck and default settings. A future vertical velocity query can differentiate phase in time. Horizontal current needs a future shared-flow representation.

## 5. CPU and GPU agreement

Both implementations use the same directions, frequencies, phase offsets, harmonic shape and radial attenuation, including its derivative. Only vertical displacement is used, so the world X/Z query requires no horizontal inversion. The Metal probe ran the production shader include for 24 position/time pairs using production uniforms. Maximum measured absolute difference was 0.01207 m for elevation and 0.00300 for gradients, consistent with 8-bit readback precision. The probe does not assess triangle interpolation, visual ripple normals or refraction.

## 6. Visual implementation

Schlick Fresnel mixes directional sky reflections with transmitted light. The water reconstructs depth from the opaque scene and uses wavelength-dependent attenuation and restrained screen-space distortion. The submerged sand slab and pale and dark blocks provide visibility and edge references. Both decks use the same water, sky and cloud clock. Distant haze blends the ocean into the sky horizon. Six GPU frames were inspected for surface relief, water colour, horizon, underwater visibility, wind response and panel legibility.

## 7. Controls

| Control | Setting and default |
| --- | --- |
| Wind | 0–100%, default 55%. Changes short-wave normal amplitude and reflection roughness |
| Swell | 0–1.80×, default 1.00×. Scales the shared physical wave amplitudes |
| Water clarity | 0–100%, default 72%. Changes the optical extinction coefficient |
| Cloud cover | 0–100%, default 72%. Changes the visible cloud field and its reflection |
| Low | 70% 3D render scale, two ripple components and depth-based attenuation |
| Medium | Full render scale, three ripple components and bounded screen-space refraction |
| High | Full render scale, four ripple components, refraction and FXAA |
| Observation point | Near platform at about 1.7 m deck elevation or elevated platform at about 18 m |
| Tab / P / V / R | Panel, pause or resume, switch view, and reset defaults |

## 8. Validation results

- Headless import and default scene load passed. Script tests verified finite waves and unit normals across 300 samples, deterministic sampling, a numerical slope check, topology, both deck spawn collisions, pause, resume, reset and view switching without time loss.
- Controller tests verified slider-to-shader updates, simultaneous sky cover updates, all three quality presets and Tab panel visibility.
- Forward+ shader execution and the quantitative probe passed on Metal. The original foundation's graphical control regression passed for capture, mouse look, movement, platform collision, R and Escape. M01 input tests injected events and used the same first-person controller.
- Actual frames were rendered at 1280 × 720 and saved for review. The screen capture FPS label can include frame readbacks. The timed performance runs excluded capture work.
- Paul’s physical input confirmation was for M00. Physical control feel and aesthetic approval of the new lab remain to be reviewed.

## 9. Performance

Measured on the M3 Pro with 36 GB unified memory and a 14-core GPU. At an actual 1920 × 1080 framebuffer, Medium and High averaged approximately 75 FPS at both viewpoints. High with 95% wind and 1.75× swell averaged 75.6–75.7 FPS with V-Sync and had 14.7–14.9 ms p95 frame times. The peak process RSS was about 310 MiB, and macOS's separate peak memory footprint was about 903 MiB. The V-Sync-disabled run remained close to the display cadence. The [performance record](../PERFORMANCE.md) includes all presets, GPU timings and both V-Sync modes.

## 10. Scope and storage

The project stayed comfortably below the 10 GB target. Final footprint is about 134 MiB in the checkout and 264 MiB including the retained external app, the original preview and the identifiable external runtime data. The local verified engine accounts for about 127 MiB, the local editor data for 3.2 MiB, and source and documentation for roughly 0.3 MiB. No external art assets were added. The project import cache was about 36 KiB after excluding evidence from import. No standalone export was made. `./tools/disk_usage.sh` lists current paths and allocated sizes.

## 11. Rendered evidence

The paths below are relative to the repository root. Godot and Git both ignore the evidence directory.

| Evidence | Local path |
| --- | --- |
| Near-surface | `reports-local/m01/01-near-surface.png` |
| Elevated | `reports-local/m01/02-elevated.png` |
| Water clarity and refraction | `reports-local/m01/03-refraction.png` |
| Low wind | `reports-local/m01/04-low-wind.png` |
| High wind | `reports-local/m01/05-high-wind.png` |
| Control panel | `reports-local/m01/06-controls.png` |
| 5-second motion preview | `reports-local/m01/ocean-motion.mp4` |
| Profile logs | `reports-local/m01/performance-vsync.txt` and `reports-local/m01/performance-uncapped.txt` |

Regenerate the screenshots from Terminal with `./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/ocean_evidence.gd`. The same script with `-- --clip` saves a temporary PNG sequence for optional encoding.

## 12. Rendering limits

Refraction uses pixels visible in the opaque screen buffer. It rejects displaced samples that cross foreground depth and leaves small edge or disocclusion errors possible. Reflections are from the shared procedural sky, with no reflected opaque scenery. Four directional waves can reveal regular bands at some angles. Distant swells are intentionally damped around the fixed lab origin, and the mesh approximates height between vertices. The horizon and water appearance have only been reviewed from the lab's constrained viewpoints. Standalone export and long-session thermal behaviour remain unverified.

## 13. Installation isolation

M00.1 was committed before ocean implementation. The signed Godot bundle and editor data are project-local. The dependency register identifies the exact macOS runtime data path and cleanup option. The redundant M00 bundle at `/Applications/Godot.app` is 129,784 KiB (~127 MiB) and remains separate pending explicit removal authorisation. No additional software was installed. See [M00.1 report](M00_1_ISOLATION_REPORT.md).

## 14. Launch and regression

Double-click **Launch Dream Simulator.command** for Ocean Laboratory, or run:

```sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' res://laboratories/foundation/foundation.tscn
./tools/test_ocean.sh --graphical
./tools/test_foundation.sh --graphical
```

Click inside to capture the mouse, move with WASD and look with the mouse. Escape releases it. Use Tab for the panel and V for the second deck.

## 15. Architecture decisions

The reusable water evaluator and mesh belong to The Waves. The isolated laboratory owns its controls, clock settings and viewpoints. Shared first-person code gains one spawn-pose entry point. The physical sampler uses a height field with no horizontal inversion and the material adds view-dependent water appearance separately. Future scenes can reuse the sampler without depending on the development UI.

## 16. Git

Foundation commit `458b925` and isolation commit `2d0cf5f` are preserved. The local `main` commit titled `Build M01 ocean laboratory` contains this report and the ocean implementation. Generated evidence and tools are excluded from Git. No remote was modified or pushed.

## 17. M02 review direction

After authorisation, extend the world-space evaluator with a configurable transient crest, sustained surge and recession. Keep one clock and reset path. Verify elevations at both M01 viewpoints against the rendered surface, revisit the fixed radial attenuation for longer-range viewing, and keep the same 1080p reference for performance comparison.
