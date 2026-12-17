# Performance and validation

**Applies to source commit `fc88679`.** [Start here](START_HERE.md) · [Renderer and assets](GRAPHICS_AUDIO_AND_ASSETS.md) · [Historical profiles](../PERFORMANCE.md)

## Environment and recommendation

Tested on arm64 macOS 27.2.1 (26B131), Apple M3 Pro, 36 GiB unified memory, Godot 4.8.stable.official.6b1d9928d, Forward+ and Metal 4.0. The test display reported 75 Hz and 2× backing scale. Windowed readback was actually 1920 × 1080, with High and Ultra at scale 1.0. Fullscreen readback was 4096 × 2304 and retained full-resolution 2D. 1600 × 900 readback was confirmed separately.

Use **High, 1920 × 1080, Use quality preset, V-Sync on, Unlimited FPS** for the reference display. Fresh profiles default to High. Existing user preferences survive unchanged. For maximum detail choose Ultra at 1080p, with the 30 FPS software limit if more regular cadence is preferred. On macOS a fixed limit owns timing and suppresses engine V-Sync, while preserving the saved preference. Use Unlimited to follow the display (including its reported native 75 Hz). The window compositor can still affect observed cadence with engine sync off.

## Diagnosis

The historical M09 report quotes M08's **4×** 1080p endurance averages (High 72.6 FPS, Ultra 62.9 FPS, p95 15.62 and 18.86 ms). These are useful baselines and are separate from M10's 1× benchmarks. M10 injected walking actions and continuously changing mouse motion through the real input path. The phase matrix starts ordinary life or seeks to approach, coast, river, crest/contact, surge or recession. Each measured section then runs at **1×**. A separate scripted sequence uses V, pause, resume and reset. The longer source run advances the shared event from its ordinary start through early recession without seeking. Camera cues were reviewed in the live app as well.

| Confirmed | Evidence and change |
| --- | --- |
| Compounded waits | M09 High at actual 1080p on 75 Hz reached 37.51 FPS with V-Sync + 60 cap (p95 28.48 ms). V-Sync + 30 gave 25.01 FPS (p95 42.09 ms). Turning engine sync off gave 60.02 and 30.00, respectively. M10 makes explicit macOS caps use just the limiter. With V-Sync saved on, the native build delivered 60.25 FPS (p95 18.94 ms) and 30.29 FPS (p95 35.68 ms). The 60 cap meets throughput but has higher tail jitter than High with display-paced Unlimited. At the measured Ultra 1080p roof crest, the 30 mode delivered 30.23 FPS and 35.53 ms p95. |
| Retina pixel load | M09 fullscreen High rendered 4096 × 2304 at scale 1.0. One V-Sync-on Unlimited pass measured 36.63 FPS and 39.96 ms p95. M10 uses 0.46875 for default High at that drawable (about 1920 × 1080 internally) and tested MetalFX Spatial. The matched native M10 fullscreen High, V-Sync-on Unlimited trial reached 68.60 FPS and 15.22 ms p95. Its 60 FPS software mode reached 60.31 FPS and 17.13 ms p95. |
| Stepped translation | At 75 Hz a 4 m/s walk previously had 60 Hz physics steps of about 0.067 m. An ordinary rooftop pass now samples about 0.053 m at render cadence. The eye interpolates between body samples, and the ship delta moves both endpoints with the current deck so a fast crest cannot leave the eye under the deck. The capsule and physics remain fixed-step. |
| Geometry and shading | Most repeated groups formerly spanned the city in one MultiMesh. Spatial grouping enables culling. High median submitted primitives over the 10 phase samples dropped from about 2.83M to 1.42M. Render batch draw calls rose from about 884 to 1,042 at the median. Three small CPU/GPU efficiencies skip an invisible rain pass, skip zero-weight ocean harmonics and update only the subsystems affected by a setting. |

One comparison of source gameplay phase matrices is shown below. Each cell is **FPS / p95 ms**. The original development baseline sampled engine frames. The revised profiler samples render completion. Session interference produced occasional extreme outliers, so use the same-recorder native comparison below when comparing smaller differences.

| Location and phase | M09 High | M10 High | M09 Ultra | M10 Ultra |
| --- | ---: | ---: | ---: | ---: |
| Apartment ordinary | 75.00 / 14.59 | 75.00 / 14.00 | 67.41 / 16.72 | 69.51 / 15.79 |
| Roof ordinary | 74.98 / 14.72 | 75.01 / 14.04 | 67.69 / 16.14 | 67.90 / 15.68 |
| Ship ordinary | 72.07 / 15.79 | 74.52 / 14.37 | 59.15 / 18.95 | Interrupted in this pass |
| Ship impact | 74.98 / 15.06 | 75.03 / 13.56 | 75.02 / 15.08 | 75.02 / 13.92 |
| Glass contact | 74.99 / 15.06 | 75.01 / 13.53 | 61.49 / 17.85 | 68.72 / 15.91 |
| Roof wash | 74.99 / 14.81 | 75.02 / 13.50 | 65.81 / 16.75 | 66.36 / 16.10 |
| Sustained surge | 74.98 / 15.27 | 75.02 / 13.87 | 62.50 / 17.59 | 68.30 / 16.13 |

At 1080p the 184-second revised High run averaged **71.52 FPS** with frame p50/p95/p99 **13.35/14.34/15.37 ms**, GPU median 10.20 ms, render-CPU median 0.84 ms and Godot physics monitor median 1.72 ms. It measured 13.45 FPS 1% low with two gaps above 500 ms included. The long gaps are retained in the raw log and their cause is unconfirmed. Peak RSS 500 MiB, zero swaps. The OS thermal query reported no warning before or after. No controlled long thermal soak or input-to-photon measurement was done. The monitored process time includes waiting and is not CPU work time. Native profile pipeline counters are indicators rather than a breakdown of file I/O or compilation stalls.

### Matched native release runtime

Both revisions were profiled with the same release executable, same disposable diagnostic scene, same 1080p window and ten phase cases per tier. All paired samples reported zero unfocused frames and zero gaps over 500 ms. Each cell below is the median of the per-case summaries, except where a row names one case.

| Metric | M09 High → M10 High | M09 Ultra → M10 Ultra |
| --- | ---: | ---: |
| FPS | 75.02 → 75.01 | 68.82 → 68.62 |
| Frame p95 / p99 (ms) | 14.02 / 15.23 → 13.86 / 15.09 | 15.54 / 16.31 → 15.56 / 16.52 |
| 1% low FPS | 64.71 → 64.77 | 59.79 → 59.96 |
| Render-CPU / GPU p50 (ms) | 0.77 / 10.30 → 0.87 / 10.00 | 0.90 / 14.34 → 0.95 / 14.39 |
| Physics monitor p50 (ms) | 1.56 → 1.45 | 1.45 → 1.39 |
| Submitted primitives / draw calls | 2.83M / 884 → 1.43M / 1,044 | 2.84M / 958 → 1.47M / 1,241 |
| Ordinary ship FPS / p95 (ms) | 74.63 / 14.43 → 75.03 / 14.28 | 60.67 / 17.82 → 64.11 / 16.77 |
| Glass contact FPS / p95 (ms) | 75.01 / 13.93 → 75.03 / 13.63 | 65.50 / 16.64 → 68.21 / 15.96 |

The native matched measurements support a pacing correction and lower geometry pressure. Median full-scale Ultra throughput across phases is essentially flat, with gains and losses by view. Peaks across both tiers were about 670 MiB M09 versus 609 MiB M10 RSS, with zero swaps in either run. The diagnostic scene measured around 211 ms versus 193 ms to instantiate/ready. One baseline launch recorded a 47.6 s delay to its first draw while other launches were within hundreds of milliseconds. The trigger for that isolated delay is unconfirmed and is not attributed to shader compilation. Matched raw logs are `native-matched-before.txt` and `native-matched-after.txt` in the local evidence folder.

## Effect audit and visual evidence

M09's same-camera GPU toggles during near-glass contact showed roughly 15.70 ms with all Ultra features, 15.52 without SSAO, 15.03 without SSIL, 14.79 without SSR, 14.55 without TAA, 15.45 without the custom water ray trace, 15.77 without the studio probe and 11.41 without directional shadow casting. Shortening the shadow distance to 78 m gave 14.34 ms and 85% render scale gave 12.81 ms. Hiding the glass in that pass gave 15.12 ms. Rebuilding the mesh with 192 sectors had no clear benefit at that fixed camera (15.79 ms). Roof and ship toggle trials with abnormal cadence were excluded from quantitative conclusions. A separate M10 four-second toggle study measured GPU medians of 14.81 → 14.66 ms when selected surface foam blends were suppressed at the roof, 14.35 → 14.18 ms with the asphalt wetness uniform held at zero in the apartment surge, and 11.17 → 10.99 ms without the ship's rain veil or 11.17 → 11.12 ms with ship spray instances hidden. These small single-pose differences do not establish a general saving. All are retained. The diagnostic sources and measurements are in the local material-study files. Rain has a zero-opacity bypass where safe, and spray retains the existing tier budget. Main remaining costs include shadow work, large pixel counts, water and transparent passes, and Ultra's screen-space effects. Preserve local protections and verify comparisons before dropping a feature.

The ignored local evidence under `reports-local/m10/` includes the raw timing/effect logs, phase comparisons with M09 on the left, and `the-waves-motion-1x.mp4`. This 20.17-second 720p/30 FPS recording shows ship, glass and rooftop movement with continuous turn inputs during each normal-speed take. The locations and event phases cut between takes. The app writes the actual stereo in-game audio, observed at −4.4 dBFS peak. Subjective listening and relative mix preference remain open. Desktop Computer Use on the final signed app observed title, ship walk/turn, the same paused **2.3 s** in all three views, resume, reset and the settings explanation. The user preference checksum matched afterward.

## Regression gates

Run from the repository root. With `--graphical`, each wrapper runs headless import and test, then the actual desktop test. Every suite emitted its final `PASS: <name> smoke test` twice on the recovered build. Drop `--graphical` for headless only.

| Exact command | Coverage and relevant file | Limits |
| --- | --- | --- |
| `./tools/test_foundation.sh --graphical` | Input maps, active camera/HUD, stable deck, capture, movement and reset in [foundation_smoke.gd](../../tests/foundation_smoke.gd) | Technical scene, not landscape or event. |
| `./tools/test_ocean.sh --graphical` | Mesh, ordinary CPU/GPU height, view switches, water controls and renderer check in [ocean_smoke.gd](../../tests/ocean_smoke.gd) | Lab omits protected structures and city traffic. |
| `./tools/test_tsunami.sh --graphical` | Crest geometry, hold and recession, event controls, playback, renderer parity in [tsunami_smoke.gd](../../tests/tsunami_smoke.gd) | Lab schedule and height preset differ from the production dream. |
| `./tools/test_apartment.sh --graphical` | Room collider, sightlines, district/road/traffic setup, coverage, native-scale dry-room and exterior Metal readbacks in [apartment_smoke.gd](../../tests/apartment_smoke.gd) | Encoded-pixel safety probes run at 1.0 scale to avoid upscaler filtering. |
| `./tools/test_rooftop.sh --graphical` | Layout, ladder/collider, shared timeline, overflow, dry margin and outside rendered height in [rooftop_smoke.gd](../../tests/rooftop_smoke.gd) | Roof film is verified on the authored envelope. |
| `./tools/test_ship.sh --graphical` | Berth and river routing, heave/tilt, accelerated carry/rail safety, wash, protected Metal foredeck and CPU/GPU transport in [ship_smoke.gd](../../tests/ship_smoke.gd) | Approximation tests, not hydrodynamic validation. Final 8× measured minimum deck-relative eye y=1.591 m and drift 0.024 m. |
| `./tools/test_unified.sh --graphical` | Title/location/menu/reset/guide, pause, user preferences, macOS pacing policy, teleports, run-time mix and shared audio/event transitions in [unified_smoke.gd](../../tests/unified_smoke.gd) | Automated keys, controls and audio state differ from subjective play/listening. |

## Automated visual review without Computer Use

Use the [visual review wrapper](../../tools/visual_review.sh) for Antigravity's routine before/after evidence. It launches the production The Waves scene in a desktop Godot process and uses the scripted camera, shared event, screenshot and stationary benchmark functions in [realism_evidence.gd](../../tools/realism_evidence.gd). There is no click automation, new engine dependency or modification of the ordinary settings file.

```sh
./tools/visual_review.sh apartment --resolution 1280x720 --quality high
./tools/visual_review.sh rooftop --resolution 1600x900 --quality medium --stills-only
./tools/visual_review.sh ship --resolution 1280x720 --quality ultra --video
```

Choose the location as the first argument. `--resolution WIDTHxHEIGHT` requests the window drawable size and defaults to 1600 × 900. `--quality low|medium|high|ultra` applies that existing preset without saving it. It defaults to High. Each invocation prints a fresh ignored `reports-local/visual-review/<location>-<quality>-<resolution>.<suffix>/` directory. `review.txt` records the renderer, capture metadata and performance rows. The PNGs are `01-ordinary.png` through `05-recession.png`, one per named phase. `--stills-only` skips timing. `--video` writes `phase-clips.avi` and `motion.txt` in the same directory using a separate 30 FPS Godot Movie Maker run with in-game audio. It works with or without `--stills-only`. Compress with an existing FFmpeg only if useful.

| Phase | Apartment camera and age | Rooftop camera and age | Ship camera and age |
| --- | --- | --- | --- |
| Ordinary | Room, 0 s | Deck, 0 s | Pavilion, 0 s |
| Approach | Ocean window, 53 s | Coast-facing roof, 53 s | Bow, 19 s |
| Crest | Glass, 78.85 s | Lip, 83.25 s | Side, local crest − 1.6 s |
| Surge | Glass, 112 s | Wash, 112 s | Pavilion, local crest + 24 s |
| Recession | Glass, 177 s | Wash, 177 s | Side, local crest + 126 s |

The harness reuses the camera definitions in [apartment_evidence.gd](../../tools/apartment_evidence.gd), [rooftop_evidence.gd](../../tools/rooftop_evidence.gd) and [ship_evidence.gd](../../tools/ship_evidence.gd). Each case resets, then triggers the authoritative event before seeking to the chosen age, except ordinary at zero. It pauses the clock for the still and restarts the same case at 1× for timing. These are phase comparisons. Accumulated wet marks or other history-dependent details can differ from a continuous playthrough. The video cuts between five four-second excerpts at 1×. Its fixed-rate rendition is evidence of motion and effects, while the separate live run measures frame pacing. The review aims the camera from a fixed position in each phase. The ship's camera follows the deck in the live excerpts. Use separate movement tests for collision, input and camera smoothness.

Confirm `Forward+ / Metal` in the startup output before treating the run as graphical acceptance evidence. Each timed row gives `window`, actual `framebuffer` from a viewport readback, estimated internal `render` dimensions from viewport scale, FPS, p50, p95 and GPU p50. Requested size can differ from drawable size. For still-only runs, the capture log records actual dimensions. On macOS, `sips -g pixelWidth -g pixelHeight '/path/to/03-crest.png'` provides an independent PNG size check. Compare the same preset, drawable, phase and pose before and after. Record focus loss, visible defects and timing anomalies. Headless suites cannot produce meaningful Metal images. This workflow still needs a working local desktop renderer, even when nobody operates the UI.

The supplement verified all three locations, all four presets, 960 × 540 through 1600 × 900 PNG outputs, timed apartment and ship phase samples, and a 20.93-second 1280 × 720 ship recording at 30 FPS with 48 kHz stereo PCM. All seven wrappers passed headless and on Metal. Routine terminal passes cover reproducible shots and simulated gameplay. Paul remains the reviewer for major creative changes and subjective playability.

### Other terminal entry points

Run regression wrappers without `--graphical` for headless import and assertions. With `--graphical`, each wrapper also opens the test window, injects applicable gameplay input and performs its renderer checks. Run suites sequentially to avoid competing for the GPU or active session.

```sh
for suite in foundation ocean tsunami apartment rooftop ship unified; do
    "./tools/test_${suite}.sh" --graphical || exit
done
./tools/test_foundation.sh --graphical --screenshot="$PWD/reports-local/foundation-check.png"
./'Launch Dream Simulator.command' --apartment --resolution 1280x720 --quit-after 45 --print-fps
./'Launch Dream Simulator.command' --rooftop --resolution 1280x720 --quit-after 45 --print-fps
./'Launch Dream Simulator.command' --ship --resolution 1280x720 --quit-after 45 --print-fps
```

The direct flags launch a playable window using the existing saved graphics preferences. Use the review wrapper for explicit preset selection without touching those preferences. The foundation screenshot switch goes to [foundation_smoke.gd](../../tests/foundation_smoke.gd) and writes a PNG at the given path. Create its parent first. In this project `--quit-after` counts engine iterations, and a short launch can finish before an FPS sample prints. The [launcher](../../Launch%20Dream%20Simulator.command) also accepts `--foundation`, `--ocean` and `--tsunami` for the technical labs. T, P, V and R remain useful in manual gameplay.

The [gameplay profile scene](../../tools/gameplay_profile.tscn) and [input driver](../../tools/gameplay_profile.gd) inject movement, mouse-look and perspective or reset inputs. `--high-only` and `--ultra-only` choose one tier, while the default measures both. `--captures` writes deterministic-position PNGs to ignored `reports-local/m10/stills/`. Use the unique review wrapper for new visual evidence so older checkpoint stills can remain intact. `--timing` measures the window/fullscreen and limiter matrix, `--effects` samples individual render effects, and `--endurance` follows 184 seconds of regular-speed motion. These modes print JSON lines with framebuffer, scale, draw calls, CPU/GPU timings and interrupted-frame counters. The [packaged profile script](../../tools/profile_macos_pack.sh) exercises the signed Apple Silicon release runtime using a temporary diagnostic pack built from an explicitly selected local Git revision.

For a first-person motion recording through the real player inputs, use the existing gameplay profile's video mode. The fixed-FPS render yields a normal-speed movie with cuts between the ship, apartment and rooftop contact windows.

```sh
./'Launch Dream Simulator.command' --resolution 1280x720 --fixed-fps 30 \
  --write-movie "$PWD/reports-local/visual-review/player-motion.avi" \
  res://tools/gameplay_profile.tscn -- --motion-video
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,channels \
  "$PWD/reports-local/visual-review/player-motion.avi"
```

Create the output parent first if you have not run the wrapper. Optional FFprobe verifies image size, cadence and channels. The [M09 capture script](../../tools/release_evidence.gd) is the historical title/menu and walkthrough driver. Its `--walkthrough` plays a single event with documented 1× and 8× sections. Use the wrapper or the moving profile for new Antigravity evidence and refer to the [M09 report](../reports/M09_FINAL_RELEASE_REPORT.md) for historical results.

## Reproduce the gameplay profiles

```sh
./'Launch Dream Simulator.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn
./'Launch Dream Simulator.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn -- --timing
./'Launch Dream Simulator.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn -- --effects
./'Launch Dream Simulator.command' --resolution 1920x1080 res://tools/gameplay_profile.tscn -- --high-only --endurance
./tools/profile_macos_pack.sh release/v1.0.0
./tools/profile_macos_pack.sh fc88679
./tools/profile_macos_pack.sh fc88679 --timing
```

Keep the project window visible and avoid other GPU work. Record log files under `reports-local/`. The source harness uses normal motion and production resources and can capture matching paused positions with `--captures`. The native pack harness uses the production release executable and a temporary PCK built from the selected commit, with the diagnostic scene as its entry. The canonical bundle still opens the normal menu. Log actual window and framebuffer, scale, display properties, CPU/GPU, geometry, focus and >500 ms gaps, percentiles, throughput and the mean of the slowest 1%. View the raw traces before aggregating, report invalid or interrupted cases, and replay the same settings and poses. Standalone launch and maintenance instructions are in [deployment](DEVELOPMENT_AND_DEPLOYMENT.md).

Preserve the reference budget of about 60 FPS at actual 1080p High, representative p95 near or below 16.67 ms, a useful 30 FPS option for Ultra and less than 10 GB attributable storage. Run exact protected render probes, shared-camera switches and reset alongside screenshots. Reserve separate checks for background load, cold shader caches and sustained thermals if those are part of the next task.
