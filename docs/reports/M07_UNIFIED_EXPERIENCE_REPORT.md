# M07 · The Waves unified experience

Dream-Simulator launches to a compact selection screen for The Apartment, The Rooftop and The Ship. Each card uses a current render from its location. There is one shared world behind the menu. M06.1 landed in `29f665b` above accepted M06 (`143da8b`). [Final environment refinement](M06_1_FINAL_ENVIRONMENT_REFINEMENT_REPORT.md)

## Player controls and settings

```sh
./tools/setup.sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' --apartment
./'Launch Dream Simulator.command' --rooftop
./'Launch Dream Simulator.command' --ship
```

| Input | Behaviour |
| --- | --- |
| Click / mouse or arrows / WASD | Capture pointer, look and walk |
| Escape | Close advanced controls or release a captured pointer. Press again to open Pause. From Pause, Escape resumes |
| V or Pause → a location | Move the observer to its spawn on the continuing event |
| T | Trigger the shared event |
| P | Pause or resume only the shared simulation clock |
| R | Restore the ordinary city, traffic, vessel and selected spawn. Keep ordinary preferences |
| Tab / H | Advanced panel / development HUD |
| C | Cinematic view, which hides the HUD and advanced panel |

Pause resumes the prior clock state. Choosing a location from Pause changes only the observation point. Returning to Main menu ends the session. Starting from a title card starts an ordinary world at time zero. Advanced settings and reset-event behaviour stay in the simulation panel.

Settings persist in `user://settings.cfg`, under Dream-Simulator’s existing project-owned macOS runtime directory. They include window resolution and fullscreen, graphics quality, game audio volume, mouse sensitivity, rain and reduced screen-rain motion. Rendering uses the established Low, Medium and High scales. The advanced panel still owns wave parameters. The stock development laboratories remain available through their launcher flags.

## Rendered review and input

- [Main menu, settings, pause and matching shared-state screenshots](../../reports-local/m07)
- [City and rooftop changes, curved river, vessel and local crest](../../reports-local/m06_1)
- [Current release walkthrough](../../reports-local/m09/the-waves-gameplay.mp4). The historical 32-second M07 clip was superseded by the audio-enabled release capture.

The 800 × 450 H.264 clip is silent and 2,450,170 bytes. The ordinary ship and berth open the video. The approach from 00:06 to 00:13 is about 6.4×. Exterior rise and lateral hull impact run at **1× from 00:13 to 00:22**. The clip cuts to sustained surge and uses the live selector to show all three locations at 1×. Recession after 00:27 runs at 38.2×. Camera framing is authored for evidence.

In the project-owned native Godot window I opened Settings, boarded the ship from its card, walked the deck, triggered the event and verified the two Escape actions. I switched among all three views on the same paused clock, observed rain outside the apartment and in rooftop cinematic mode, and returned to the ship for the crest. At 8×, water climbed around the protected deck with visible lateral foam. The live HUD reached about 38.6 m deck elevation during the hold. Reset restored ordinary water and returned to the title through Pause.

All seven suites passed headlessly and on Metal. Graphical automation adds exact checks for fresh start, frame-for-frame vessel preservation, deck safety, rain exclusion and shelter, pointer release and pause, and settings round-trip in an isolated test file. Deterministic camera renders and the CPU/GPU probe cover details that were not separately measured during native input. The guided crest, original apartment 29.9% coverage, rooftop interaction, shared switch and previous technical labs remain checked.

## Performance

At actual 1920 × 1080 on High, the M3 Pro measured **75.4–75.7 FPS with V-Sync**, including the repeated ordinary ship case with no competing Godot window. The run with V-Sync disabled measured **75.7–76.0 FPS** and still followed the window cadence. GPU medians peaked at 11.65 ms. Menu selection reached the first drawn world frame in about 13 ms. The revised river is most demanding during the later ship phases. [Full timings, memory and M06 comparison](../PERFORMANCE.md#m07--rainy-coast-and-unified-experience)

## Consolidation and storage

The active project has one city, studio, roof, ship, shared ocean/weather state and perspective controller. The menu entry reuses the same live scene through inheritance. The foundation, ocean and tsunami laboratories remain development fixtures. Their scripts and tested resources are retained. No earlier production scenes or alternate models were found in the tracked tree. Redundant empty placeholders in populated production directories were removed. Existing water, shaders, audio and imported material resources passed the dependency and graphical checks.

The dry-run listed 176 superseded generated media files totalling 96.5 MiB. The exact list and completed removals are recorded in `reports-local/m07/obsolete-media-dry-run.txt` and `obsolete-media-removed.txt`. It removed older rerenderable screenshots and seven superseded motion exports from M01, M01.1, M02, M03, M04, M05 and M06. It retained 14 named before/after comparison stills, the current M06.1 and M07 evidence, raw benchmarks and test logs. Earlier reports now label original paths as historical. To recover missing media, use the report’s commit and capture commands. Retain the latest focused stills and one current video in each review cycle. Keep baseline images needed for direct before/after comparisons. Place transient frame sequences in ignored reporting and remove them after verified encoding.

The measured attributable footprint was about **281 MiB before consolidation** and **180 MiB afterward**, including the pinned engine, current and selected historical reports, and external project-owned runtime data. The resource audit verified 71 explicit active references. The runtime and reports remain in the original lifecycle paths. Setup and clean/uninstall previews identify the pinned engine, generated reports and exact project runtime directory. No destructive uninstall was applied.

### Reproduce the review

```sh
./tools/test_unified.sh --graphical
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/unified_evidence.gd
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/unified_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --disable-vsync --script res://tools/unified_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

## M08 review priorities

The guided river front uses an analytic coordinate remap and a narrow influence blend. It remains an artistic expectation for a curved channel. M08 can refine the leading-edge reading at the bend, foam around riverbanks and damp timber, and replace close spray sheets with more spatially varied droplets if budget permits. The ship mooring follows fixed horizontal guidance. Richer spatial audio, clearer local-versus-reference phase readouts and additional listening validation are reasonable polish work. The reference photograph described in the handover was absent, so the tall ship currently follows the supplied written characteristics.

Preserved accepted Git history. Use `git log -1 -- docs/reports/M07_UNIFIED_EXPERIENCE_REPORT.md` for this local review commit.
