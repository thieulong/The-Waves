# M03 The Apartment

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

## 1. Executive summary

The Apartment is now the default scene and the first actual dream perspective. It is a furnished sixth-floor studio with three glass faces overlooking a vintage coastal blockout. The same travelling tsunami reaches the glass, covers it briefly at peak, settles near the lower third during the surge and recedes while the room stays dry. The original development laboratories remain accessible.

## 2. Apartment architecture

The carpet is 6 × 6 m at y=18.00, with a 3 m ceiling. Large glass runs on three sides between black mullions, with a door and bed headboard against the solid fourth wall. The opening extends from y=18.08 to 20.92. The default standing eye height is approximately 1.60 m above the carpet.

## 3. World coordinates and sightlines

The spawn looks along +X to the front residential blocks. The +Z right view overlooks the highway and the −Z left view is the principal wave sightline, with a bridge west of the open water axis. The default event travels along +Z. The [world layout](../WORLD_LAYOUT.md) documents the floor and road levels, coastline, bridge endpoints and future rooftop and river/ship reservations.

## 4. Interior assets

The modest interior uses procedural navy carpet, painted walls, steel frames, a wooden bed with a rounded mattress and pillows, a draped blanket, books, slippers, a loose shirt, a door and a bedside lamp. The assets are project-authored. The bounded visual refinement lifted the draped blanket clear of the mattress, improved the view-side façades, grounded the bridge ends and softened the bubble distribution.

## 5. Exterior blockout

The host building, adjacent concrete blocks, distant skyline, shore and bridge establish the three views and the height of the studio. Nearby façades have varied concrete tones, balconies and air-conditioning units. A six-lane highway has lane stripes, a median, streetlights and 30 lightweight moving vehicles. World shells remain provisional and preserve headroom for the later city layout.

## 6. Ocean appearance

The shared ocean now uses deeper slate-blue troughs, muted blue-green scattering, a greyer sky reflection and moderately stronger extinction. The phase model and 5:30 PM sky are inherited. Matched laboratory captures in `reports-local/m03/water-before/` and `water-after/` use the same camera, time and preset. For example, the same water crop in the elevated frames measured mean 8-bit luma from 99.35 to 95.13. Near-field fixtures and wetted pane details remain visible.

## 7. Water exclusion

The single shared material discards surface fragments inside the fixed apartment footprint between y=17.92 and 21.08. Its height field remains available for gameplay samples and continues outside the room. The physics shell contains the observer and the apartment camera bypasses laboratory submersion fog. Metal readback confirmed dry carpet with the mask enabled and showed the same exterior water immediately beyond the pane.

## 8. Glass-water interaction

Each glass face interpolates 13 exterior surface samples. Inputs are water elevation, vertical velocity and slope, plus a decaying mark of recent wet height. Their shaders shade the moving line, attenuate and tint wetted areas, and add clustered bubbles, turbulence, streaks, foam and brief rising-motion splashes. Three glass meshes composite after water. This avoids screen reads between overlapping transparent passes. Directional drift is a visual approximation and bubble activity stops as the panes dry. [Godot transparent rendering](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_rendering_limitations.html)

## 9. Waterline calibration

The apartment preset raises the exterior surge itself to 18.93 m, or 0.85 m above the glazing sill. That is 29.9% of the 2.84 m opening without the ordinary swell. The shared evaluator averaged **29.9%** glass coverage over 21 samples during the hold between 90 and 105 simulation seconds. Waves varied the mean across all panes from **12.4% to 50.8%** over those samples. The brief peak covered 100% of the glass. The laboratory's separate preset still uses a 17 m sustained surge. At maximum height the standing camera and the studio remained dry. The tested wetness marker persisted briefly into recession and cleared before the next replay.

## 10. Audio

Three synthesised mono PCM clips provide muffled wind, an approaching and sustained rush, and a restrained impact. Approach gain follows crest distance. Contact and coverage drive the impact and rush. Pause attenuates the rush and reset rearms impact. Graphical tests exercised the loop lifecycle. The evidence video is a silent viewport capture. Acoustic realism and final mixing remain open for M08.

## 11. Controls

Click for mouse capture, walk with WASD, look with the mouse, and release with Escape. T triggers, P pauses and R restores the apartment's spawn, clock and defaults. Tab opens the development controls, and H toggles the normally hidden HUD. Shared speed presets, event shape controls and a separate event reset are available. Lab-only viewpoint switching is disabled inside the apartment.

## 12. Automated and graphical tests

- M00, M01 and M02 regression suites passed in headless and graphical modes, with their explicit scene paths retained.
- The apartment passed import and default launch checks, spawn and eye-height checks, all three window collider bearings, relative look, movement into the front window boundary, HUD visibility, shared activation, repeated deterministic playback and audio loop setup.
- Tests sampled approach, rising impact, peak, sustained coverage, residue and recovery. A separate Metal test rendered the diagnostic ocean surface with and without the dry-room mask, proving carpet remained visible at y=18.49, 18.93 and 20.72 m in three room locations. The exterior ray still measured the same 20.72 m water surface.
- The final laps ran without shader errors. Test logs are under `reports-local/m03/`.

## 13. Direct desktop inspection

In the live default game, I walked to the residential/ocean corner, opened the controls, selected 8×, triggered the wave, observed the distant approach, paused during the flooded exterior surge, walked back from the glass, resumed the recession, reset the spawn and triggered a replay. In a second desktop run staged at 80 simulated seconds, I inspected the bed and carpet with 100% exterior glass coverage, walked beside the bed while time was paused, and resumed with the HUD hidden. Automated camera poses cover the three individually framed sightlines and exact glass-contact phases. Godot-injected input and viewport readback provide further controller and rendering checks.

## 14. Performance

The eight High-quality views and event phases averaged **75.5–75.7 FPS** at a measured **1920 × 1080** framebuffer with V-Sync enabled on the M3 Pro. Frame p95 ranged from 14.23 to 14.69 ms and GPU medians from 5.34 to 11.31 ms. Peak RSS was 323.0 MiB, with a separate macOS peak footprint of 769.1 MiB. The high-cost cases include wet glass and screen-space transmission. [Per-view table and reproduction command](../PERFORMANCE.md)

## 15. Complete project storage

The post-capture audit measured about 166 MiB in the checkout and 171 MiB total including identifiable external runtime data and the legacy M00 thumbnail. Visual evidence across milestones accounted for about 35 MiB. The local Godot app remains about 127 MiB. The three new original audio files total 228,932 bytes before import. No new global dependency was needed. Run `./tools/disk_usage.sh` for the full breakdown, including local editor data and caches.

## 16. Evidence and limits

The 13 rendered apartment stills and `apartment-walkthrough-and-wave.mp4` are in `reports-local/m03/`. Stills 01–05 show the room, bed, front, highway and ocean. Stills 06–12 cover distant and close approach, initial impact, partial glazing coverage, sustained water, recession and dry interior at peak. Still 13 shows the flooded residential/highway corner. The 25-second silent video begins with a scripted first-person walkthrough. The approach is shown at 10× during seconds 6–13. The glass impact runs at 1× during seconds 13–19. The final six seconds compress the surge and recession to 11×.

The city shell is a sightline prototype. Vehicles follow cosmetic lane paths independent of inundation, and the shared height field lacks street channels, structure wakes or a full underwater light volume. The three panes approximate optical paths and local bubbles. Glide and foam may still look patterned at close angles. The GPU results cover a short windowed benchmark, and the standalone export remains future work. Final aesthetic and audio review remains with Paul and the technical architect.

## 17. Launch

Double-click **Launch Dream Simulator.command**. For explicit Terminal routes:

```sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' --tsunami
./'Launch Dream Simulator.command' --ocean
./'Launch Dream Simulator.command' --foundation
./tools/test_apartment.sh --graphical
```

## 18. Git

The accepted M02 commit `7351c3e` is an ancestor of the local M03 commit titled `Build M03 apartment and exterior glass interaction`. Review media lives outside Git under the ignored local reporting path. Nothing was pushed.

## 19. M04 review direction

Retain the three approved bearings and refine the building proportions, shoreline and highway crossings around them. Use the reserved river corridor and rooftop district to position future perspectives. A terrain-aware host-building interaction can extend the existing shared elevation interface while keeping the dry-room volume and glass state separate from global propagation.
