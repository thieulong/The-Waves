# M04 · Living Coastal City

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

M04 is ready for Paul and the technical architect’s review. It builds on apartment refinement commit `f23e062` and accepted M03 commit `9655c14`. The default launch is still The Apartment. For the local review commit, run `git log -1 -- docs/reports/M04_CITY_REPORT.md`.

## City and event

- The +X window looks across a six-lane highway at modern white and off-white towers. The +Z window follows traffic inland. The −Z window remains the primary view of the incoming wave.
- Planted local streets and varied rooftops lead into two coastal neighbourhoods, a western shophouse district, a harbour bridge, two river road crossings and east-port quays. Setback office towers sit farther back through depth haze. The central approach corridor stays open. The supplied reference informed composition and height variation.
- The older district uses two- and three-storey shopfronts, taller older concrete blocks, awnings, modest street lighting and warm fictional shop signs. Window recesses, rooftop equipment, benches, trees and varied paving add near-field detail. Two ambientCG colour maps supply asphalt and concrete surface variation.
- The 40 m reference crest, 33.93 m sustained surge, 65 s hold and 120 s recession use the existing shared evaluator. Water covers lower streets and reveals them during drainage. Local glass whitewater, irregular bubbles, exterior contact foam and droplets respond to the same state. At crest the room stays dry.
- Traffic stops as each car's road position becomes inundated, disappears after sufficient water depth, and remains absent after the default event. The post-event highway stays visibly wet and the traffic murmur fades. Reset restores the original traffic and dry asphalt.
- The future rooftop is reserved at XZ (127, 105) and the future ship berth on the east bank near (−83, 22). Both occupy the same modelled coast.

[Shared world layout and diagram](../WORLD_LAYOUT.md) · [Asset register](../ASSETS.md) · [M03.1 report](M03_1_APARTMENT_REFINEMENT_REPORT.md)

## Local visual evidence

The following outputs are ignored by Git.

| Review subject | Files under `reports-local/` |
| --- | --- |
| Matched M03 and M03.1 renders | `m03_1/before/` and `m03_1/after/` |
| Refined room and skyline | `m04/01-room.png`, `03-front-window.png`, `04-highway-window.png`, `05-ocean-window.png`, `16-tv-and-belongings.png` |
| Layout and city close-ups | `m04/18-top-down-layout.png`, `20-commercial-street-and-signs.png`, `21-harbour-and-quays.png`, `22-river-and-crossing.png` |
| Wave, impact and outside contact foam | `m04/06-distant-approach.png`, `07-close-approach.png`, `08-initial-glass-impact.png`, `19-exterior-surface-foam.png` |
| Surge and recession | `m04/10-sustained-waterline.png`, `11-recession-and-droplets.png`, `12-dry-interior-at-crest.png`, `14-empty-post-event-highway.png`, `15-flooded-city.png`, `17-late-hold.png` |
| Walkthrough | `m04/coastal-city-walkthrough.mp4`, a silent 38.5 s H.264 preview at 800 × 450 and 30 FPS, 3,120,566 bytes |

The video uses authored review poses and starts with a six-second walkthrough. The approach runs at 10× from 00:06 to 00:13. Glass contact plays at 1× from 00:13 to 00:19. It cuts ahead in the hold and plays the sustained water at 1× from 00:19 to 00:24. Recession and the empty highway run at 22× from 00:24 to 00:32.5. Three stills then show the vintage street, port and river crossing.

### Desktop interaction and automated validation

A direct macOS playtest used the normal launcher at 1080 × 630 and Medium quality. Walking and strafing changed position at the front-left glazing. The HUD and controls opened, **T** began the event, and **P** froze the view during sustained surge. The front-left view showed the crest, towers surrounded by water, changing partial glass coverage, an exposed carpet and receding water. **R** restored the spawn, ordinary sea and the reference clock. The desktop mouse drag did not reliably turn to all three windows. The right-side, street, harbour, river and overhead views were checked using development camera poses and viewport readbacks. Highway traffic disappearance and restoration were verified by the graphical regressions and before/after highway captures.

Foundation, ocean, tsunami and apartment headless and graphical suites exercise scene loading, rendering, state, controls and reset. The apartment suite checks layout, glass coverage and impact samples, inundation and wetness, regenerated vehicle positions and Metal readbacks on both sides of the glass. It renders intact carpet at interior sample heights of 33.49, 33.93 and 35.72 m even when the matched exterior point renders water. Coverage averages 29.9% across the calibrated sample window, with full coverage at crest. A direct level test verifies post-event road wetness and a dry reset. The existing laboratory launch flags remain available.

## Performance and installation

[1080p benchmark results](../PERFORMANCE.md#m04--living-coastal-city-at-1080p). Runtime uses the pinned project-local Godot 4.8 arm64 bundle, Forward+ and Metal 4.0 on the M3 Pro. The reference tests measure actual framebuffer and internal render resolution. The measured footprint was approximately **208 MiB**, including the 127 MiB engine, 65.9 MiB of retained evidence across milestones, 1.5 MiB of imports, and 6.0 MiB of project-owned data in Application Support. The two tracked city textures total 1.22 MiB. `reports-local/m04/disk-usage.txt` contains the allocation breakdown. Setup reverified the installed binary. Clean and uninstall previews resolved the local caches and evidence and listed the exact project-owned runtime path.

Run from the checkout:

```sh
./tools/setup.sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' --resolution 1920x1080
./tools/test_apartment.sh --graphical
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/apartment_evidence.gd
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --script res://tools/apartment_evidence.gd -- --benchmark
/usr/bin/time -l ./'Launch Dream Simulator.command' --resolution 1920x1080 --disable-vsync --script res://tools/apartment_evidence.gd -- --benchmark
./tools/disk_usage.sh
```

The default launch offers Medium quality. Tab opens the controls for Low, Medium and High. H shows the phase, clock and coverage. T triggers the event, P pauses, R resets the full studio, and Escape releases the pointer. The existing `--foundation`, `--ocean` and `--tsunami` flags open their development scenes.

## Limitations and M05 review

The city remains stylised at street level. Some towers, foliage and outer land shapes are simple silhouettes, shop illumination is emissive, and distant reflections are approximate. Vehicles are scripted on the main highway. Ground, structures and shared water height give the flood its visible boundary. The height field has no horizontal street currents, obstacle reflection, canal hydraulics or physics-driven vehicles. Residential and commercial interiors outside the protected apartment are scenery. At some fully submerged angles, the boundary between the glass tint and screen-space water is visible. The video is silent and the in-game mix has no separate listening QA in this checkpoint. The performance samples cover short runs using fixed views on one Mac.

For M05, first confirm the reserved roof’s bearing, elevation and unobstructed view with Paul. Prototype a protected observer and one bounded overflow-and-drainage effect at that location. Use local water samples and keep time, pause and reset tied to the shared event. Validate roof safety through crest, sightlines and the camera treatment before increasing scene complexity. The ship reservation is available for later review.
