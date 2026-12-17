# M06 · The Ship

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

The third first-person observation point is playable in the shared city. The Apartment remains the default. **V** cycles Apartment → Rooftop → Ship. The **Observation point** menu in **Tab** also selects each location. M05.1 landed separately in `8ba8e09`. [Environment refinement report](M05_1_ENVIRONMENT_REFINEMENT_REPORT.md)

## Berth and vessel

The hull is 50.5 m long and 13.4 m wide, with a roughly 8 m keel-to-deck depth and the ordinary deck about 4.63 m above the water. Timber columns support a pitched pavilion roof with cross-beams about 4.9 m above deck. Both sides are open. Rails, benches, exposed joints, lamps, plank grain and guide fittings are authored for this scene.

The ship rests at XZ (−281.2, −856) in the 30 m western river channel. Its bow points toward the ocean on the −Z axis. The berth is 54 m from the mouth and south of the first road bridge. The opposite bank has low sheds and quay infrastructure. Two short arms lead to visible floating guides. The wave can pass along both sides. The X/Z mooring fixes the hull’s horizontal position while allowing vertical travel and bounded pitch and roll. The two arms and guide floats travel vertically together. [Shared world and berth plan](../WORLD_LAYOUT.md)

## Shared wave and observer

Bow, stern, port, starboard and centre use the existing authoritative water sampler. Three weighted taps over the preceding 0.42 s damp the supports. The new sheltered component at the berth uses the shared ordinary wave phases and fades away locally in both the CPU and ocean shader. The existing event calibration remains 40 m reference crest, 33.93 m surge, 65 s hold and 120 s recession. The predicted centre crest reaches the ship at **45.77 s**, before the inland apartment. The HUD keeps the event-phase and ETA reference at the apartment origin and displays the actual local water and ship response alongside it. The default sweep measured a maximum **43.64 m deck elevation**, **8.00° pitch** and **5.00° roll**. Ordinary motion, sustained flotation and return to draft were checked numerically.

The single shared ocean mesh has finer triangles around the berth with continuous transition edges. The blended local surface follows the tilting hull and limits overtopping into the pavilion. During the crest, both sides generate white wake-like patches and spray, and a shallow wash appears along limited deck strips. The local ship mix adds hull water and creaking to the open-air wind and wave-impact clips. All are bound to the same event. The observer is carried once by the vessel delta, with normal deck collision and the body held at standing level. The camera remains upright and free to look.

## Verification

The ship regression samples the complete event every 0.25 s. It checks finite bounds, an unmoving mooring location, draft, ordinary bobbing, both side impacts, film lifecycle, held wave levels, exact seeking and reset. Switching continues the same event, with time, vessel motion and protection data still active when viewing the apartment or roof.

At 8×, automated graphical input observed **34.39 m** of observer rise with **0.022 m** of horizontal drift in deck coordinates and at least **1.591 m** of local eye height. Walking, rail and column boundaries and **V** cycling also passed. At the foredeck probe, the unrestricted wave would cover the deck and the protected Metal frame showed the timber surface. The distant control pixel was identical with and without the hull cap. Foundation, ocean, tsunami, apartment, rooftop and ship suites were run headlessly and on Metal.

Direct Computer Use found the already-open full-screen Godot rooftop session instead of the separately launched ship window. The API did not expose a distinct handle for the ship, so the pre-existing play session was left alone. The playable ship was checked using injected in-game input on Metal. Exterior, bow view, spray, deck wash, sustained surge and recession were inspected from deterministic camera poses and the encoded clip. This separates the gameplay checks from the authored evidence.

## Evidence

| Review subject | Files in ignored `reports-local/m06/` |
| --- | --- |
| Hull, pavilion, bow and guide floats | `01-wooden-ship-and-river.png`, `02-open-pavilion.png`, `03-bow-and-ocean.png`, `04-floating-guides-and-quay.png`, `05-ordinary-deck-roll.png` |
| Approach and leading rise | `06-distant-wave-from-bow.png`, `07-leading-rise.png`, `08-crest-aboard.png` |
| Lateral impact, limited wash and sustained surge | `09-side-impact-and-foam.png`, `10-deck-wash.png`, `11-sustained-floating-ship.png`, `12-flooded-pavilion-outlook.png` |
| Recession and reset | `13-recession-at-berth.png`, `14-ordinary-berth-after-recession.png`, `18-ship-reset.png` |
| Same clock across all three observations | `15-shared-clock-ship.png`, `16-shared-clock-apartment.png`, `17-shared-clock-rooftop.png` |
| Video | `ship-walkthrough.mp4` |

The 32-second silent H.264 video at 800 × 450 and 30 FPS is 2,353,455 bytes. It shows the berth and pavilion first. Approach from 00:06 to 00:13 runs at about 5.11×. **00:13–00:22 plays the rise and lateral impacts at normal speed** from an exterior view and the deck. It cuts ahead to the sustained surge at 00:22 and cycles through all three locations at 1×. Recession from 00:27 to 00:32 is accelerated 38.2×. The camera poses are authored and the event is sampled on the shared clock.

## Performance

The M3 Pro ran High at an actual 1920 × 1080 framebuffer and render size. The uncapped eight-case run measured **129.7–167.3 FPS**, GPU medians of **5.82–7.64 ms** and **387.8 MiB** peak RSS. The capped ship-ordinary case measured 57.6 FPS. The other capped samples ran at 75.5–75.8 FPS. A separate Godot window was open during testing. Switch-to-drawn-frame median was 6.51 ms uncapped, with a 35.19 ms maximum. [Full timings and M05 comparison](../PERFORMANCE.md#m06--three-perspectives-at-1080p)

## Storage and lifecycle

Total attributable storage was approximately 266 MiB, including the pinned 127 MiB runtime, imported data and retained evidence across milestones. The two authored WAVs add 305,588 bytes of tracked source audio. Setup verified the existing Godot bundle. Clean and uninstall previews listed the local caches, reports and exact project-owned Application Support directory. The shared engine paths and historical external preview remain outside the removal list. See `reports-local/m06/disk-usage.txt` and the lifecycle logs for the allocation breakdown.

## Launch and reproduce

```sh
./tools/setup.sh
./'Launch Dream Simulator.command' --ship
./tools/test_ship.sh --graphical
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/ship_evidence.gd
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/ship_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --disable-vsync --script res://tools/ship_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

Click to capture the pointer. Mouse or arrows look, WASD walks, Escape releases, H shows status, T triggers, P pauses and R resets the event and the selected spawn. The Apple Silicon launcher also accepts `--rooftop`, `--foundation`, `--ocean` and `--tsunami`. Generate the video frames using `--resolution 800x450 --script res://tools/ship_evidence.gd -- --clip`. Encode the sequence at 30 FPS with FFmpeg H.264, yuv420p, CRF 22 and fast start.

## Review limits

The heave, tilt, mooring and spray are artistic approximations. The model uses a shared height field with a moving local cap and a fixed horizontal constraint. It has no solved currents, momentum transfer, hydrodynamic forces, physical mooring tension or drift. Spray can read as sheets from very close views. The vessel has a safe playable section beneath the pavilion and across the foredeck, with the narrow ends outside the protected walk area. Foley uses simple sampled cues. Detailed splashes, directional audio and tuning remain candidates for M08. The capture is silent and listening QA was outside this run.

To identify the local commit that added this report, run `git log -1 -- docs/reports/M06_SHIP_REPORT.md`. Work stops at M06 for creative and technical review.
