# M02 Tsunami Laboratory report

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

## 1. Executive summary

The default laboratory opens on the ordinary ocean. Triggering the event creates a continuous advancing crest, a sustained surge and a smooth return to ordinary water. Both first-person platforms share the same event and stay playable throughout. The approved M01 water motion, M01.1 late-afternoon art and project-local development setup carry forward. Final aesthetic review is pending.

## 2. Ocean refinement

M01.1 added deeper blue-green water, darker troughs, variable wind ripples, sparse whitecaps and a grey-blue cloud deck under low warm light while retaining the shallow refraction fixture. Matched before-and-after evidence and the 1080p comparison are in the refinement report. M02 aligns the deck and fixture light orientation with the sky’s bright opening and the reflected light direction. [M01.1 refinement report](M01_1_VISUAL_REFINEMENT_REPORT.md) · [Godot directional light convention](https://docs.godotengine.org/en/stable/classes/class_directionallight3d.html)

## 3. Wave model

Project an X/Z position onto the travel direction and its perpendicular. The reference crest begins at negative starting distance and advances at constant speed. Two smooth lateral harmonics bend its plan shape, and small height variations away from the reference axis make the crest uneven. The local profile uses smooth cubic ramps for the front rise, crest-to-surge shoulder and recession, with a constant surge segment between the latter two. A three-second smooth entry envelope avoids a jump at trigger. The result is a continuous height field with continuous first derivatives at the joins.

## 4. Parameters and units

| Setting | Default | Editable range |
| --- | ---: | ---: |
| Reference crest lift above normal sea level | 24 m | 6–42 m |
| Sustained surge lift | 17 m | 0 m to configured crest lift |
| Initial crest distance | 2,000 m | 250–2,600 m |
| Propagation speed | 25 m/s | 8–45 m/s |
| Combined leading and trailing crest width | 150 m | 90–260 m |
| Leading fraction | 53% of width | 35–75% |
| Surge hold after local crest shoulder | 28 s | 0–90 s |
| Recession after local hold | 90 s | 12–180 s |
| Direction | 0°, toward +Z | −180° to 180°, +90° toward +X |

At the default world origin, the peak takes 80 simulation seconds to arrive. The surge starts around 82.8 s, recession around 110.8 s and the event lift reaches zero around 200.8 s. Clock timestamps are measured from trigger here. Live HUD time is the overall simulation clock.

## 5. Shared water state

`OceanState` owns the clock, playback speed, ordinary wave parameters and a single `TsunamiEvent`. Absolute elevation is sea level plus ordinary vertical displacement plus event lift. The interface provides displacement, absolute elevation, gradient or orientation and Eulerian vertical velocity at explicit position and time. Vertical velocity is the time derivative of the height field in metres per second. It does not describe horizontal current or buoyancy. The model follows creative timing and scale choices.

## 6. Mesh and material

A single connected polar disk extends about 5.51 km, with 79,361 vertices and 158,464 triangles. Radial spacing starts at 0.72 m and caps at 18 m through the initial approach area before opening to wider outer rings. Camera far clip is 5.4 km. Ordinary wave attenuation does not limit event lift. The same shader shades the travelling crest, plateau and ordinary sea, using a longer haze falloff on elevated water, darkened steep faces, and sparse broken whitewater. When an eye drops below the surface, the water underside and local teal fog communicate immersion. Both cameras are fixed to their protected laboratory decks.

## 7. CPU/GPU consistency

Three top-down GPU-rendered samples used the production mesh and shader to encode the interpolated visible height into a two-channel 8-bit readback. The height quantisation step is approximately 0.98 mm.

| World X/Z (m) | Time after trigger | CPU point height | GPU mesh height |
| --- | ---: | ---: | ---: |
| (0.9, −15.0) | 78.5 s | 19.0356 m | 19.0355 m |
| (6.0, 26.0) | 80.0 s | 19.5619 m | 19.5599 m |
| (0.0, −1875.0) | 5.0 s | 24.0000 m | 23.8715 m |

The footprint of a pixel, byte quantisation and interpolation of the coarse outer triangles limit agreement. In this test the difference was about 2 mm or less at the near samples and about 13 cm at distance. The separate M01 probe still verifies its shader function against CPU ordinary-wave samples. Neither comparison validates real tsunami hydrodynamics.

## 8. Controls

- **T** or **Trigger tsunami** starts one event. The Tsunami tab exposes the parameters before triggering and locks them while the event is active.
- **0.25×, 0.5×, 1×, 2× and 8×** change clock advancement without repositioning the crest. **P** pauses and resumes the shared clock. **V** changes viewpoints without restarting the event.
- **Reset event** clears the wave, resets simulation time, pause and speed, and retains configured event parameters for replay. **R** restores all defaults, including view and ocean settings.
- **Tab** hides or opens the panel. The HUD shows FPS, clock, phase, crest distance and simulated arrival time at world origin, and water elevation at the actual observer. It labels a submerged development viewpoint.

## 9. Automated and graphical verification

Headless import, original M00 graphical controls, and updated M01 ocean checks passed. Event tests cover smooth onset, deterministic repeat, phase lengths, 24 m crest and 17 m surge, recession and return, 25 m/s travel, heading changes, near and distant samples, 972 finite continuity samples, vertical velocity versus finite differences, pause, 2× speed, active control locking, both reset modes and protected view switching. The production mesh readback passed on Forward+ and Metal. Test logs are in `reports-local/m02/`.

## 10. Direct desktop inspection and evidence

On the Mac I launched the project-local engine, operated the live game, switched decks, changed cloud cover and saw the sky brighten, restored overcast conditions, selected 8×, triggered the tsunami, paused and swapped decks, resumed its approach, inspected receding water and reset to the ordinary ocean. Matched phase images and the motion clip use rendered viewport readback. That capture path is separate from direct desktop interaction.

Every phase has a near and elevated PNG under `reports-local/m02/`. Filenames start with `01-ordinary`, `02-distant`, `03-mid-distance`, `04-leading-rise`, `05-crest-passing`, `06-surge`, `07-recession` and `08-restored`. Files `09-crest-face-elevated.png` and `10-event-controls.png` show the close face and UI. The 17-second `tsunami-approach-and-crest.mp4` shows 8 seconds of approach at 9×, then 9 seconds at 1× through arrival, passage and emergence. All evidence is local and ignored by Git and Godot import.

Reproduce the stills with the first command. The second renders a PNG sequence. The third encodes it using the existing FFmpeg installation.

```sh
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/ocean_evidence.gd -- --event
./'Launch Dream Simulator.command' --resolution 800x450 --script res://tools/ocean_evidence.gd -- --event --clip
ffmpeg -framerate 30 -i reports-local/m02/clip-frames/%04d.png -c:v libx264 -crf 21 -pix_fmt yuv420p -movflags +faststart reports-local/m02/tsunami-approach-and-crest.mp4
```

## 11. Performance by phase

High quality, actual 1920 × 1080 rendering and readback, V-Sync on, Apple M3 Pro 14-core GPU and 36 GB. Average rates across both platforms and the baseline, distant, mid-distance, near crest, surge and recession cases were 75.5–75.7 FPS. Frame p50 was 13.29–13.36 ms, p95 13.93–14.65 ms and GPU p50 5.01–8.39 ms. Peak RSS was 325.1 MiB and macOS peak footprint was 764.2 MiB. [Performance table and reproduction command](../PERFORMANCE.md)

## 12. Storage

The verified engine accounts for about 127 MiB. Source, generated import cache and evidence together occupy only a small part of the checkout. No original external assets or standalone exports are installed or generated. `./tools/disk_usage.sh` itemises the checkout, project-owned external runtime artifacts, editor data and local media. A post-capture audit measured about 152 MiB in the checkout and 156 MiB total including identifiable external data. Local review media and logs accounted for about 20 MiB. The measured total comfortably fits the 10 GB project target.

## 13. Known limits

At kilometre distances the crest first reads as a narrow dark line. Broad, regular bands can appear on the nearer face and the crest never overturns. Camera immersion uses coloured visibility and a shaded underside. It has no final-location glass, splashes or structure-specific water interactions. Refraction has the inherited screen-space visibility limits. Performance evidence covers short windowed runs. A standalone release and sustained thermal performance remain unmeasured.

## 14. Installation

The signed, pinned Godot 4.8 app under `.local/engine/` remains the default. Paul approved removal of the matching external M00 installation, which occupied about 127 MiB. The external app was removed and the project-local executable and live launcher were verified afterward. Existing macOS project-specific runtime data remains registered. No new global dependencies were installed. [Dependency register](../DEPENDENCIES.md)

## 15. Launch and test

Double-click **Launch Dream Simulator.command**, or from the checkout run:

```sh
./'Launch Dream Simulator.command'
./tools/test_tsunami.sh --graphical
./tools/test_ocean.sh --graphical
./tools/test_foundation.sh --graphical
```

Press V for the elevated deck, T to trigger, and Tab to open the Tsunami tab and change playback speed. To reopen the original M00 scene, run `./'Launch Dream Simulator.command' res://laboratories/foundation/foundation.tscn`.

## 16. Git

The M01 ocean commit `a2ff888`, M01.1 visual commit `8906319` and original foundation commit `458b925` are preserved. This report is in the local `Build M02 tsunami laboratory` commit on `main`. Evidence is excluded from Git. No push was made.

## 17. M03 review direction

With separate authorisation, place the level-six apartment in the shared coordinate system and bind exterior glass effects to sampled elevation, gradient and vertical motion. Verify a dry interior and consistent sightlines as the crest reaches the façade. Keep the apartment-specific effects separate from the shared wave state.
