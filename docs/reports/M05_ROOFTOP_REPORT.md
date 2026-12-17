# M05 · The Rooftop

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

M05 is ready for Paul and the technical architect’s review. It builds on the accepted M04 implementation (`536ba2d`) and the geographically continuous city in the separate M04.1 commit (`c59021b`). The Apartment is the default start. **V** toggles The Apartment and The Rooftop, or select an observation point from **Tab**.

## Location and water behaviour

The roof uses the original XZ reservation (127, 105), roughly 1,015 m inland from the coast. It is a 16.4 × 20.0 m deck at 33.89 m, below a nearby roughly 45 m residential slab. It faces about 11° west of the incoming-wave axis. The playable roof has an open walkable area, collision-tested parapets, drains, stained concrete, air-conditioning units, pipes and a stairwell. [Shared layout and roof plan](../WORLD_LAYOUT.md)

The authoritative water state sampled a 41.49 m local crest at 83.73 s and a 33.93 m mean during the tested hold window. The crest at the roof can exceed the 40 m reference calibration at the origin. The roof is about 4 cm below its measured sustained mean. The protective deformation smoothly lowers the global rendered surface near the deck and blends back to the unrestricted wave. On Metal, the unrestricted roof-centre surface rendered at 41.44 m. With the deformation enabled that top-down probe showed the walkable deck. Just outside the roof, the water rendered at 34.38 m with protection and 39.88 m without it. The outside-domain control probe produced identical pixels with the deformation on and off.

The exposed face samples the incoming water elevation and rise speed. They drive a moving shallow film and foam over part of the deck. Damp areas and small puddles remain as the film drains. The audio mix uses the existing clips with a stronger rooftop wind and water rush and a local impact cue. Each location has its own spawn and presentation. The observer, atmosphere, event and traffic all stay in one scene as the view changes. Reset restores the ordinary city and returns the observer to the selected location’s spawn.

## Direct play and regression tests

The native Metal playtest used the pinned launcher at a 1120 × 640 window. I captured the pointer, walked to the parapet, used both pitch directions and triggered the event on the roof. The live run used the existing 8× control for approach and recession. At 99.2 s on the displayed clock I saw the crest beyond the parapet and an 83% roof-wash drive, then switched to the apartment and confirmed the same paused time and a dry room. From the apartment I turned to all three window bearings. Returning to the roof showed sustained flooding and later recession. Switching back after the surge showed the empty highway at 317.6 s, and reset restored the ordinary ocean and spawn.

The first-person controller already accepted captured relative mouse motion in the automated test. Desktop dragging can produce a different input sequence when macOS recentres a captured pointer, so observed pitch and bearings were verified with the newly supported arrow-key look. The unchanged mouse-look path was checked with injected relative motion. Camera poses and rendered readbacks separately cover the exact crest, roof film, distant views, hydrograph phases and the full aperture. The glass transition was softened with a wider blend and lower wet-tint opacity. A high-contrast boundary can still be visible at some full-submersion angles.

All five headless and graphical suites passed on the installed build. The rooftop tests cover same-world position, eye height, collision, crest timing, local rendered protection, near-deck surge and drainage, audio profile selection, shared state through switching, and reset. The apartment tests retain the 29.9% sustained glass mean. The foundation, ocean and tsunami regressions still exercise the former development viewpoints.

## Local review evidence

| Subject | Files in the ignored `reports-local/` |
| --- | --- |
| City correction and matched before/after views | [M04.1 city report](M04_1_CITY_REFINEMENT_REPORT.md), with the `m04/` and `m04_1/` frame sets |
| Roof, equipment and neighbouring heights | `m05/01-ordinary-rooftop.png`, `02-rooftop-ocean-view.png`, `14-rooftop-site-and-taller-neighbours.png` |
| Distant approach and arrival | `m05/03-distant-crest-from-roof.png`, `04-inundation-front-from-roof.png`, `05-crest-rooftop-lookout.png` |
| Roof overflow, sustained flood and drainage | `m05/06-crest-overflow-and-foam.png`, `07-sustained-flooded-city.png`, `08-roof-film-during-hold.png`, `09-receding-water-and-wet-roof.png`, `10-drained-rooftop.png` |
| Switching and reset | `m05/11-rooftop-shared-clock.png`, `12-apartment-same-clock.png`, `13-roof-reset.png` |
| Full apartment submersion | `m05/15-apartment-full-submersion.png` |
| Video | `m05/shared-city-rooftop-walkthrough.mp4` |

The 32-second silent H.264 video at 800 × 428 and 30 FPS (1,751,169 bytes) begins with the dry apartment and roof. The approach from 00:08 to 00:15 is 11×. Roof contact from 00:15 to 00:22 runs at normal speed. It cuts ahead to the settled surge and switches to the apartment and back at normal speed from 00:22 to 00:26. It accelerates recession at 41× through 00:30.5, then ends on the empty highway at 8×. The switch uses the same game selector implementation and the HUD shows the shared timeline. The capture harness sets review cameras and event ages.

## Performance

On the M3 Pro at actual 1920 × 1080, High, nine cases ran at 119.7–120.7 FPS with V-Sync and 120.8–141.4 FPS uncapped. The uncapped frame-time p95 was 9.09–10.88 ms. Uncapped GPU medians were 4.86–7.65 ms, and peak RSS was 366.6 MiB. Switching during the surge reached the next drawn frame in a median 7.34 ms uncapped, with one sample at 35.43 ms. The matched apartment cases are slower than M04 with the denser city. They still clear the target. [Full 1080p comparison](../PERFORMANCE.md#m05--rooftop-and-shared-city-at-1080p)

## Storage and installation

The complete attributable footprint was approximately 243 MiB, including 127 MiB for the local engine and 99 MiB for retained evidence across the milestones. No new packages or imported assets were needed. Setup verified the pinned 4.8 arm64 bundle. The clean and uninstall previews listed the project-owned engine, imports, logs, reports and exact Dream-Simulator runtime directory. They left the shared Godot directories and the separate historical preview outside the removal list. The allocation breakdown and previews are in `reports-local/m05/`.

## Launch and repeat

```sh
./tools/setup.sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' --rooftop
./tools/test_rooftop.sh --graphical
./tools/test_apartment.sh --graphical
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/rooftop_evidence.gd
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/rooftop_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --disable-vsync --script res://tools/rooftop_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

Click to capture the pointer. Mouse or arrow keys look, WASD moves, Escape releases, H shows the HUD, T triggers, P pauses, and R resets. The existing `--foundation`, `--ocean` and `--tsunami` launch flags still open the development labs.

Recreate the video with `--resolution 800x450 --script res://tools/rooftop_evidence.gd -- --clip` and encode the generated `walkthrough-frames/%04d.png` sequence at 30 FPS using FFmpeg H.264. Trim 22 pixels from the top to remove the offline frame-readback counter. The delivered encode uses yuv420p and fast start.

## Limitations and review decisions

The playable roof remains at the provisional reservation. Review the view past the tall apartment towers, the desired force of the first spillage and the concrete wear. The crest is smoothly lowered over a defined area, so the profile can look like a depression around the building from an exterior angle. The deck film is centimetre-scale shading and geometry. Its patches, foam, puddles and drainage are authored approximations driven by the single wave clock. The model does not conserve displaced water or simulate flow past individual façades and drains. The main wet roads and city scenery remain simplified, and the video is silent. Audio profile selection is covered in the suites. No formal listening or loudness assessment was run.

The local Git revision of this report is available via `git log -1 -- docs/reports/M05_ROOFTOP_REPORT.md`. The future ship location remains the berth documented in the shared world layout.
