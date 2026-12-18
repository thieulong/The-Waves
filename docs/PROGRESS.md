# Progress

## M00 · Project foundation · 17 December 2026

Implementation and engineering validation complete. Awaiting Paul's review and separate authorisation for M01.

- Godot 4.8 stable installed for Apple Silicon. The graphical lab runs on Forward+ with Metal.
- The native entry scene provides a concrete platform, provisional ocean and overcast horizon. The Finder launcher opens it without editor setup.
- Headless import and scene loading passed. Graphical smoke tests exercised input, collision and reset. A GPU-rendered frame was visually inspected.
- Physical keyboard and mouse feel, Finder double-click behaviour and standalone export are unverified.

See the [M00 foundation report](reports/M00_FOUNDATION_REPORT.md) for results, measurements and review notes.

## M00.1 · Installation and lifecycle

Paul verified physical launch and movement in M00. The maintenance checkpoint is complete. Project-local Godot and the lifecycle scripts are verified, with the original external app retained pending removal authorisation. See [installation isolation](reports/M00_1_ISOLATION_REPORT.md).

## M01 · Ocean Laboratory

The ocean lab is the default. It includes moving directional swells, wind-driven ripples, depth-dependent transmission and refraction, a moving cloudy sky, and two protected observation decks. Panel, clock, state sampling and shader regression checks passed. Rendered screenshots and a motion clip are stored locally. See [the M01 ocean report](reports/M01_OCEAN_REPORT.md). Aesthetic review is pending and M02 requires authorisation.

## M01.1 · Ocean and atmosphere refinement

M01 received technical acceptance and Paul confirmed that movement, scale and first-person handling were satisfactory. The visual refinement deepened ocean colour, varied the ripple field and established a cloudy late-afternoon light. Metal regressions, desktop interaction and matched captures are documented in the [refinement report](reports/M01_1_VISUAL_REFINEMENT_REPORT.md).

## M02 · Tsunami Laboratory

The default laboratory starts in the ordinary ocean and supports one replayable travelling tsunami, with time and reference arrival status, editable pre-trigger parameters, playback controls, and protected viewing from two fixed decks. The full phase sequence, motion clip, quantitative tests, and per-phase Metal measurements are documented in the [M02 report](reports/M02_TSUNAMI_REPORT.md). Final visual review is pending. M03 requires separate authorisation.

## M03 · The Apartment

Paul accepted M01.1 and M02. The apartment is now the first actual gameplay perspective and the default launch. The two existing platforms are development viewpoints. The studio, coastal sightlines, dry-interior water exclusion, exterior glass interaction and local audio are implemented. Review the [M03 report](reports/M03_APARTMENT_REPORT.md) and the [shared world layout](WORLD_LAYOUT.md). M04 requires separate authorisation.

## M03.1 · Apartment refinement

Delivered in `f23e062`. The studio moved to level 11, received charcoal carpet and a television opposite the bed, and gained a corrected highway and varied white towers. The recalibrated wave averaged 29.9% sustained glass coverage. The studio stayed dry at crest, affected vehicles cleared, and reset restored them. See the [M03.1 report](reports/M03_1_APARTMENT_REFINEMENT_REPORT.md).

## M04 · Living Coastal City

The connected harbour, river crossings, commercial district, inland streets and skyline are implemented and ready for review. Headless and Metal regressions passed. High quality cleared the 1080p target in all ten benchmark cases. The [city report](reports/M04_CITY_REPORT.md) records the desktop playtest, screenshots and video, timings, storage and limitations. The rooftop and ship remain reserved for future milestones. M05 requires separate authorisation.

## M04.1 · Continuous city correction

M04 (`536ba2d`) and M03.1 (`f23e062`) received technical acceptance. The new mainland, road network, parks and relocated river are implemented and have passed all four existing headless and graphical suites. The apartment remains on its accepted calibration and measured 29.9% sustained coverage. The [city report](reports/M04_1_CITY_REFINEMENT_REPORT.md) contains matched evidence and 1080p timing. The oldest city and the new harbour remain primarily exterior scenery. Next, build the second observer on the reserved roof, connect it to the same live state, and validate local crest protection, overflow and switching.

## M05 · The Rooftop

M04.1 was committed locally as `c59021b`. M05 is ready for review, with a protected 33.89 m roof at (127, 105), shared-clock switching and local overflow. All five headless and Metal suites passed. Native play verified movement, switching at a fixed event time, recession and reset. The bounded wave deformation can appear as a depression when viewed from outside and some full-window tint transitions remain visible. The [M05 report](reports/M05_ROOFTOP_REPORT.md) records the results, evidence and how to find the local M05 review commit. Next step is creative and technical review. M06 remains outside the authorised scope.

## M05.1 · Residential greenery and roof finish

M05 (`2f49bb8`) and M04.1 (`c59021b`) are accepted. M05.1 greenery replaces the parallel roads at x=−10 and +34. Charcoal weathering and the guarded red access ladder are implemented. Headless and Metal apartment and rooftop suites passed and matched screenshots are recorded in the [M05.1 report](reports/M05_1_ENVIRONMENT_REFINEMENT_REPORT.md). Next, fit the wooden vessel to the existing western berth and integrate shared buoyancy and first-person movement.

## M06 · The Ship

M05.1 landed in `8ba8e09`. M06 is ready for review. The ship is playable at the mouth with the sampled vessel, local foam and wash, ship audio and three-location shared switching. All six existing and new headless and Metal suites passed. The native Computer Use handle resolved to another open Godot window, so the playable vessel was checked through automated graphical input. Final 1080p timing, stills, motion and lifecycle checks are recorded in the [M06 report](reports/M06_SHIP_REPORT.md). Known limits are authored spray sheets and a fixed horizontal mooring. Next step is creative and technical review. M07 requires separate authorisation.

## M06.1 · Final environment refinement

M06 (`143da8b`) and M05.1 (`8ba8e09`) are accepted. M06.1 replaces the active environment with fewer local roads, a central lower ladder, rainy evening, the curved western river, and the relocated three-mast ship. The routed CPU/GPU graph, 8× ship movement and viewpoint regressions passed. Next, integrate the player-facing menu, pause and settings without instantiating a second simulation, then audit generated historical media and finish M07 playback and performance QA.

## M07 · Unified experience

M06.1 landed in `29f665b` and M07 is ready for review. The title, pause, cinematic controls, settings and one-scene location selector are implemented. All seven headless and Metal suites passed, and direct native play verified the menu and guided ship crest. Captures, measured 1080p performance and the evidence inventory are recorded in the [M07 report](reports/M07_UNIFIED_EXPERIENCE_REPORT.md). Consolidation removed 176 verified regenerable files and retained the latest video and selected baselines. Technical limits include the authored river remap and local spray. Next step is Paul and the technical architect’s review. M08 requires separate authorisation.

## M08.0 · Final geography

M07 (`e75c96e`) and M06.1 (`29f665b`) are accepted. All stages through M09 are authorised sequentially. The geography checkpoint adds 14 coastal towers around a low sightline corridor, eight authored rooftop neighbours, and a more pronounced connected channel. The same hull is now moored on the west bank with revised guides, quay and sightline. Apartment, rooftop, ship and unified smoke tests passed headlessly and on Metal. The ship crest arrived at 55.87 s, the deck peaked at 43.67 m, and both hull sides reached impact 1.0. In the rendered captures the roof retains a view of the skyline, the apartment can see the approach through the coastal towers, and the west-bank berth clears the bend. No assets have been downloaded. Available space at the start was 110 GiB.

Checkpoint evidence is under `reports-local/m08`. The river still uses the shared analytical height field, with an approximate arc-length remap. Next substage is M08.1. Start with licensed surface maps for prominent close-view materials and resolve their application through the existing material shaders, then refine silhouette and close geometry in the same world. M08.2 through M09 remain pending.

## M08.1 · Environment and assets

The geography checkpoint is `13dff80`. Five individually licensed ambientCG packages were downloaded and thirteen active 1K–2K maps retained. Source archives were removed after checking the imported files. Materials now use colour, normal and roughness response across the apartment fabrics, deck timber, concrete and paving. The apartment duvet has finer folds, the hull has smoother curved sections and the ship has added deck fittings. Distant buildings have multi-sided window bays and greenery has tapered branches and varied silhouettes. Apartment, rooftop, ship and unified checks passed in headless and Metal runs. The final carpet adjustment was rendered in the 1280 × 720 environment capture. Captures show restrained surface detail and still-flat shaded building faces beneath the existing overcast lighting.

Next step is M08.2. Introduce four real presets, then benchmark SSAO, SSIL, SSR, fog and antialiasing with the same 1080p camera and inspect glass, ship shelter and wet pavement. M08.3 through M09 remain pending.

## M08.2 · Rendering and weather

Environment assets are committed at `6b481a6`. Four playable presets are wired to persistent settings, from 70% render scale to Ultra with full scale, TAA, stronger shadows, SSAO, SSR, SSIL and a room probe. The measured 1080p matrix showed High at 67.5–76.5 FPS and Ultra at 51.9–71.7 FPS across the studio and wet street test. The volumetric comparison was dropped in favour of lighter depth and height haze. The matrix predates the local probe and detail tweaks. Unified smoke testing exercises Ultra, graphics state, reset and persistence on the pinned engine. The room and exterior were directly inspected in the project-owned Metal window. See the consolidated M08 report.

Next step is M08.3. Create a detached RenderingDevice shallow-water experiment with well-balanced hydrostatic reconstruction, reflective obstacle boundaries and tracked flux through the inlet and outlet. Test 512² and 1024² against the numerical cases and the revised channel before evaluating any live coupling. M08.4 through M09 remain pending.

## M08.3 · Water physics investigation

Rendering checkpoint `fedd57b` is committed. The detached Metal solver passed the numerical fixtures and tracked its open-boundary budget. The authored coastal run failed the production fit due to major crest timing, residual flooding and resolution differences. The 1024² grid also consumes approximately 12.5 ms per rendered frame at 8× and 60 FPS in the isolated timing. The canonical model now adds two offshore dispersive swell directions and a bounded shared transport estimate with bank fade and recession reversal. No downloaded assets or tools. The apartment, rooftop, ship and laboratory protection tests plus unified playback passed on the analytical path. The channel GPU diagnostic cross-checked the CPU estimate.

Next step is M08.4. Use the validated transport vector with a derived city proximity map to differentiate floodwater and generate foam, then add local impact particles and check the roof edge and glass waterline. M08.5 through M09 remain pending.

## M08.4 · Water optics and structure contact

Water physics checkpoint `a4ebbab` is committed. The shared ocean now has denser coastal and rooftop geometry, a texture derived from current city footprints, and different open-water, channel and floodplain optical response. Six clock-driven GPU droplet emitters replace the ship spray sheets and add local glass and roof contact. Ultra stills cover the ocean, approach, city, river, contacts and recession. Detailed scene lines can still streak on steep water and coarse first-order water motion remains an artistic approximation. The protected roof transition and 29.9% sustained glass coverage were checked in the live renderer and regression harness.

Next step is M08.5. Acquire a small verified set of CC0 field recordings, replace the active foundation mix with continuous filtered environmental and event layers, and verify directional impacts, transitions and recorded output. M08.6 and M09 remain pending.

## M08.5 · Soundscape

Water rendering checkpoint `e819c7d` is committed. The single Soundscape now uses seven CC0 field recordings, eight derived loops and two project-authored short accents. Environment and water effects are separately controllable. Closed-glass filtering and exposure blend continuously while water, waves and hull contacts use positional audio. Old loops were removed after a reference audit. Unified transition checks passed headlessly and on Metal. The 21.13 s gameplay audio check decoded successfully with two 48 kHz channels and no clipped PCM samples. Subjective listening was unavailable to the model. Downloaded previews and transcode staging were removed after the processed versions were verified.

Next step is M08.6. Capture matched M07 and current camera poses from the actual builds, profile the whole active event at High and Ultra, perform native play checks and refine obvious artifacts. M09 remains pending.

## M08.6 · Integrated review

Audio checkpoint `521a5dd` is committed. Seventeen M07-versus-current matched pairs cover environments and event phases. The temporary baseline tree was removed after verifying the retained captures. The review revealed stretched marks on steep faces. The revised shader uses stable world and river coordinates with separate cross-street noise. The live Ultra session verified movement, trigger, pause, shared-time switching, 8× playback, flooded glass, cinematic view and reset. Sustained 1080p runs covered one full event per tier at 4×. High averaged 72.6 FPS and Ultra 62.9 FPS.

## M09 · Local release complete

M08.6 is committed as `d6acdc6`. The 1.0.0 release has a new title, location picker, guide, pause and settings screens. The official pinned Godot 4.8 macOS template supplied the arm64 runtime. The project release includes the runtime notices and asset register.

All seven suites passed headless and on Metal. Finder launch, wave controls, shared-time switching and preference persistence were observed in the standalone app. A separate packaged Metal capture verified audio output. The local build passed strict ad-hoc signature verification. Developer ID signing and notarization for external distribution remain pending. The 61.93-second gameplay recording decoded with actual in-game audio. Cleanup and uninstall passed isolated fixture checks. The final release is ready for owner review. [Release report](reports/M09_FINAL_RELEASE_REPORT.md)

## M10.0 · Performance recovery

Paul accepted M09. The stable implementation remains at `release/v1.0.0` (`e7401a4`). The moving-camera baseline reproduced 37.5 FPS with a 60 FPS limit plus V-Sync, and 25 FPS with a 30 FPS limit plus V-Sync. Fixed limits now use software pacing on macOS. Fullscreen raised the drawable to 4096 × 2304. High keeps a 1080p internal budget on that display and uses MetalFX Spatial. Walking blends between physics positions, with vessel carry applied to both endpoints. Repeated city geometry culls in independent spatial groups. All seven headless and Metal suites passed, the standalone app was rebuilt, and 1× movement footage was encoded and decoded. No new packages or game assets were needed. See [performance](PERFORMANCE.md) for profiling commands. M10.1 records the engineering and visual handover.

## M10.1 · Handover delivered

The performance source checkpoint is `fc88679`. Ten handover documents cover the accepted design, actual world and water, the detached solver, asset workflow, native performance, testing, deployment and approved continuation boundaries. The lightweight ZIP in `reports-local/m10/` contains only the ten Markdown documents. The final app was exercised directly, including movement, reset and matching paused time on all perspectives. Native diagnostic pack comparisons used the same runtime for both revisions. The original settings checksum and stable release reference were verified. Next is Paul's review and explicit assignment of a bounded visual or engineering task. [Onboarding](handover/START_HERE.md) · [Measured results](handover/PERFORMANCE_AND_VALIDATION.md)

## M10.1 supplement · Antigravity visual review

Antigravity is the primary visual implementation agent. `tools/visual_review.sh` runs the existing capture and profile scene with a selected location, resolution and preset, and writes an isolated local review directory. Verified all three locations, four presets, five phase PNGs per run, timed phase rows and a 30 FPS ship movie with stereo game audio. All seven suites passed in headless and Metal modes. The production app and shared settings are unaffected. Render automation needs a local graphical Metal session. Seeked stills and short clips do not establish continuous gameplay feel. Next, when Paul assigns a bounded visual task, capture the pre-edit baseline with the assigned location, resolution and preset, then repeat it after the edit and submit the results for review. [Terminal review](handover/PERFORMANCE_AND_VALIDATION.md#automated-visual-review-without-computer-use)

## M10.2 · Official rebranding to The Waves

The project was consolidated as **The Waves**, a standalone game identity (preserving The Apartment, The Rooftop and The Ship, and all simulation behaviour).

- **Application identity & structure**: Flattened scenario content to `the_waves/`, updated `project.godot` (`config/name="The Waves"`), `export_presets.cfg` (`exports/The Waves.app`, bundle identifier `com.thewaves.app`), and player-facing UI copy (`Three perspectives on a coastal surge.` / `Enter`), with runtime preferences stored at `~/Library/Application Support/Godot/app_userdata/The Waves/settings.cfg`.
- **Launcher, export & scripts**: Standardized on `Launch The Waves.command`, aligned `tools/` and `tests/` for portable relative paths and the `the_waves/` layout, and rebuilt `exports/The Waves.app`.
- **Documentation & handover**: Updated `README.md`, `AGENTS.md`, `docs/*.md`, all ten `docs/handover/*.md` files, and `docs/reports/*.md`, and rebuilt `reports-local/m10_2/The-Waves-Handover.zip`.
- **Repository & workspace transition**: Local checkout lives at `/Users/thieulong/Personal/The-Waves`, synced with `git@github.com:thieulong/The-Waves.git` (`https://github.com/thieulong/The-Waves`). Future SSD relocation and any separate `The-Waves-Unreal` workspace remain deferred.
- **Validation**: Verified zero remaining `dream` references across the tracked repository. Re-imported cleanly under `the_waves/`, passed all seven headless and Metal suites (`foundation`, `ocean`, `tsunami`, `apartment`, `rooftop`, `ship`, `unified`), rebuilt and verified `exports/The Waves.app` (strict `codesign` + Metal 4.0 launch), and visually inspected the updated 1920 × 1080 Metal screenshots (`reports-local/m10_2/screenshots/`). Representative 1920 × 1080 High Metal review (`./tools/visual_review.sh apartment --resolution 1920x1080 --quality high`) measured 114.3–128.2 FPS across all five event phases (p95 9.81–10.81 ms, GPU p50 8.17–8.56 ms). `./tools/disk_usage.sh` reported 903,768 KiB checkout and 921,428 KiB total attributable footprint (~0.88 GiB). Ready for Paul's next authorised task.

## M10.3 · Visual realism and wave dread upgrade

Completed the four-step visual realism and tsunami-dread upgrade across atmosphere, wave rendering, Hong Kong / Singapore coastal city architecture, and all three close-up shelters under the newly authorised 30 GB active-project storage budget (0 B external assets downloaded; all upgrades built with procedural geometry, shaders, and existing CC0 PBR maps).

- **Step A · Stormy dusk atmosphere & wet city surfaces** (`1a23a88` -> `c752070`): Deepened overcast sky into multi-octave stormy dusk clouds with a cool silver horizon break so the distant wave wall silhouettes cleanly; added deterministic `storm_darkening` driven by shared wave proximity (`tsunami.signed_distance` + `sim_time`) modulating sky, lighting, fog, and wind/rain escalation without mutating `ocean_state` sliders. Replaced `sin*cos` circular road puddle artifacts in `city_surface.gdshader` with organic domain-warped wet streaks, curb pooling, tire-track sheen, and rain-streaked concrete weathering.
- **Step B · Heavier churning wave wall, mist curtain & tower plumes** (`1a23a88` -> `c752070`, polished in `e4e6da2` -> `336ca0a`): Deepened stormy slate/teal-green water core and steep-face shadowing in `ocean_surface.gdshader`, replacing smooth marbling with multi-scale wind-sheared sea-foam lace and streaks across the breaking crest lip and close-up wave face. Added deterministic wave-front mist bank and 7 coastal waterfront tower spray plumes in `impact_droplets.gd` / `impact_droplets.gdshader`.
- **Step C · HK/SG architecture, rolling coastal power outages, street life & swaying foliage** (`13beeaf` -> `ab136af`): Upgraded foreground and mid-ground buildings (`coastal_blockout.gd`) with 360-degree recessed window mullions, eyebrow ledges, balconies, exterior AC condensers, shopfront awnings, rooftop tanks/antennas/beacons, and warm lit interior windows. Added GPU-driven rolling coastal blackouts synced to `ocean_state.tsunami` (restoring cleanly on reset). Upgraded street life (`living_districts.gd`) with warm streetlamps, traffic signals, zebra crosswalks, sheltered bus stops, glowing vehicle headlights/taillights with wet-road sheen pools, and multi-layered tropical tree canopies with wave-intensifying wind sway.
- **Step D · Shelter close-up realism, glass impact & structural tremor** (`bb4f94f` -> `a1393a5`, polished in `d2d349a` -> `0c3cc10`):
  - *Apartment*: Warm practical bedside lamp bounce + ceiling light fixture + pleated curtains, stepped baseboards, door trim/intercom, and lived-in desk/nightstand props; heavier two-scale rain rivulets, lower-edge condensation, turbulent submerged foaming press, thicker churning meniscus (preserving 29.9% sustained glass coverage), and crest-impact camera micro-tremor (disabled on `reduced_motion`, pause, or menu).
  - *Rooftop*: Band-free wet concrete puddles and drainage staining (`rooftop_concrete.gdshader`), parapet flashing/conduits, detailed AC chillers, weathered roof access door with warm amber bulkhead light beside the red ladder shaft, and wind-blown mist sheets whipping over the north parapet.
  - *Ship*: 8 forged-iron pavilion lanterns with warm `OmniLight3D`s that swing deterministically with hull pitch/roll/impact, deepened timber plank grain/caulking/wear, Flemish rope coils, cast-iron bollards, and static world-anchored wooden quay pilings along the west-bank berth.
- **Validation**: Re-imported cleanly (`--headless --import`), passed all 7 headless and Forward+ Metal suites (`foundation`, `ocean`, `tsunami`, `apartment`, `rooftop`, `ship`, `unified`), and rebuilt and verified `exports/The Waves.app` (`161,812 KiB`, strict `codesign --verify --deep --strict` + 10 s Metal 4.0 launch).
- **1920 × 1080 Metal performance (Apple M3 Pro, Forward+, VSync 1; pre-edit -> post-M10.3)**:
  - *Apartment High*: 114.3–128.2 FPS (p95 9.81–10.81 ms) -> **74.9–91.9 FPS** (p95 12.34–14.78 ms, GPU p50 10.87–13.39 ms).
  - *Rooftop High*: 90.3–117.7 FPS (p95 9.80–12.37 ms) -> **71.7–93.5 FPS** (p95 12.15–15.48 ms, GPU p50 10.68–13.82 ms).
  - *Ship High*: 71.4–105.5 FPS (p95 11.80–19.58 ms) -> **63.8–91.5 FPS** (p95 12.56–16.79 ms, GPU p50 10.89–15.66 ms).
  - *Apartment Ultra*: **55.8–65.8 FPS** (p95 16.51–18.98 ms, GPU p50 15.16–17.96 ms).
- **Footprint**: `./tools/disk_usage.sh` measured 962,980 KiB (~0.92 GiB) checkout total and 995,492 KiB (~0.95 GiB) total attributable footprint against the authorised 30 GB active-project budget. Handover archive `reports-local/m10_2/The-Waves-Handover.zip` refreshed. Ready for Paul's manual playtest and next authorised task.

## M11.1 · Cinematic lighting, wave curl, living city dread & coastal sirens

Completed the M11.1 visual and audio realism pass across three parallel feature slices plus a QA-caught river-corridor breaking-lip polish fix, preserving all shared water physics, protection envelopes, and the 29.9% sustained apartment glass coverage.

- **Cinema lighting, storm sheet-lightning, emerald SSS & breaking-crest lip** (`36e294e` -> `352d24d`, polished in `2b1b10b` -> `15f4420`): Enabled `TONE_MAPPER_AGX` with restrained HDR bloom (Medium+ quality) in `evening_weather.gd`; added deterministic `sim_time`-driven rare distant sheet-lightning during approach and crest (`reduced_motion`-damped, zero flashes in ordinary/receded/paused states) illuminating clouds, horizon silhouette, and water (`ocean_atmosphere.gdshaderinc`, `ocean_sky.gdshader`). Added view-dependent backlit emerald-teal subsurface translucency on the steep upper crest in `ocean_surface.gdshader` and a 4,480-triangle overhanging breaking-crest lip ribbon (`ocean_surface.gd`, `breaking_lip.gdshader`) masked cleanly around protected interiors, the routed western river corridor, and the ship berth.
- **Living city dread & 3D interior mapping** (`7245e1d` -> `2797685`): Upgraded lit coastal windows in `coastal_blockout.gd` with ray-casted 3D parallax interiors (ceilings, walls, warm ceiling lamps, furniture silhouettes, and blinds) while keeping M10.3 rolling coastal power outages. Added pre-impact traffic panic (deceleration, crimson brake lights with wet-road reflections, 2.15 Hz amber hazard blinkers), 44 deterministic MultiMesh seabirds fleeing inland ahead of the wave front, and 54 deterministic MultiMesh floating flood debris pieces bobbing on flooded avenues and the river in `living_districts.gd`.
- **Refracting apartment glass & coastal warning sirens** (`ba25ab0` -> `c8bf736`): Added analytical 2D normal-refraction sampling `hint_screen_texture` for two-scale rain rivulets, static beads, and receding drips in `apartment_glass.gdshader` / `glass_interaction.gd` (with clamped UV offsets, crisp rim highlights, intact submerged foam/meniscus, and `reduced_motion` damping). Synthesised `the_waves/assets/soundscape/coastal-siren.wav` (2,304,044 bytes, 48 kHz stereo 16-bit PCM) and routed it through the `Environment` bus in `soundscape.gd` so it triggers on tsunami start, muffles behind closed apartment glass, ducks beneath the oncoming wave roar, and resets cleanly.
- **Validation**: Re-imported cleanly (`--headless --import`), passed all 7 headless and Forward+ Metal suites (`foundation`, `ocean`, `tsunami`, `apartment`, `rooftop`, `ship`, `unified`), visually verified `01-ordinary` through `04-surge` across `apartment`, `rooftop`, and `ship` at 1920 × 1080 High plus `apartment` Ultra, and rebuilt and verified `exports/The Waves.app` (`162,304 KiB`, strict `codesign --verify --deep --strict` + 10 s Metal 4.0 launch).
- **1920 × 1080 Metal performance (Apple M3 Pro, Forward+, VSync 1; M10.3 -> M11.1)**:
  - *Apartment High*: 74.9–91.9 FPS (p95 12.34–14.78 ms) -> **74.5–75.7 FPS** (p95 14.32–14.61 ms, GPU p50 11.24–13.45 ms).
  - *Rooftop High*: 71.7–93.5 FPS (p95 12.15–15.48 ms) -> **72.0–75.7 FPS** (p95 14.35–15.23 ms, GPU p50 11.03–13.81 ms).
  - *Ship High*: 63.8–91.5 FPS (p95 12.56–16.79 ms) -> **64.9–75.7 FPS** (p95 14.39–16.38 ms, GPU p50 11.28–15.36 ms).
  - *Apartment Ultra*: 55.8–65.8 FPS (p95 16.51–18.98 ms) -> **56.5–76.0 FPS** (p95 15.79–18.60 ms, GPU p50 14.76–18.06 ms).
- **Footprint**: `./tools/disk_usage.sh` measured 1,046,516 KiB (~1.00 GiB) checkout total and 1,086,484 KiB (~1.04 GiB) total attributable footprint against the authorised 30 GB active-project budget. Handover archive `reports-local/m10_2/The-Waves-Handover.zip` refreshed. Ready for Paul's manual playtest and next authorised task.

## M11.2 · Environment overhaul, CC0 glTF/PBR apartment, tall sailing ship, Kowloon rooftop & organic city

Completed the M11.2 full-world visual overhaul across four parallel slices merged cleanly to `main`, preserving shared water physics, dry-apartment exclusion, 29.9% sustained apartment glass coverage, single-platform ship carry, and 60+ FPS across all 1920 × 1080 High Metal phases.

- **Apartment close-up photorealism** (`e72ec10`): Integrated 12 verified CC0 Poly Haven glTF 2.0 hero models with runtime AABB-grounded placement (`studio_geometry.gd`) — nightstand, alarm clock, sculpted throw pillows, wooden cabinet, articulated desk lamp, modern ceiling pendant, tall corner potted plant, tabletop succulent, encyclopedia book set, classic laptop, hanging picture frame, and mid-century lounge chair — plus 4 verified 2K CC0 PBR material sets (`wool_boucle`, `mocha_oak_veneer`, `rough_linen`, `plastered_wall_04`) in `studio_surface.gdshader` with all 57 textures VRAM-compressed (`compress/mode=2`, mipmapped, ~98 MB source).
- **Historic 3-masted wooden tall sailing ship** (`bd1d1b3` -> `4bfa943`): Replaced the pavilion roof with an 18th/19th-century 3-masted wooden tall sailing ship (`ship_geometry.gd`, `ship_observation.gd`, `ship_timber.gdshader`, `ship_film.gdshader`) featuring dark tarred hull with ochre gunport stripe, curved wooden bulwarks, ornate bowsprit & golden figurehead, 3 towering masts with fighting tops, standing rigging/ratlines, GPU wind-billowing square sails/jibs/spanker, open waist deck (cargo grating, capstan, barrels, cannons, bollards, rope coils), twin walkable stairs to the raised forecastle and stern quarterdeck (`deck_floor_at` hook in `core/player/first_person_observer.gd`), and an enterable stern captain's cabin beneath the quarterdeck with swinging lantern, chart table, bunk, and stern gallery windows.
- **Rooftop glare fix, realistic brief crest submersion & Kowloon overhaul** (`7ef9dce` -> `1f68d9f`): Fixed the grazing-angle white puddle glare bug via energy-clamped custom `light()` functions in `rooftop_concrete.gdshader` and `rooftop_film.gdshader`. Disabled the invisible rooftop dry-cap depression (`roof_shape.w = 0.0` in `roof_observation.gd` and `ocean_surface.gd`) so the crest washes over the deck with an immersive full-screen underwater submersion overlay (turbulent blue-green refraction, caustics, aerated bubble currents, waterline meniscus, streaming wet vision) and smooth underwater low-pass audio filtering & current rumble in `soundscape.gd`, emerging cleanly as the wave passes. Overhauled the deck with Kowloon clutter (ribbed teal water tank on rusted stand, rusted chain-link fence keeping the north sightline open, corrugated tin shed overhang, satellite dish, 4 Yagi TV antenna masts with sagging overhead cables, upgraded HVAC chillers, and perimeter crates) while preserving `y = 33.89 m` walkability and the guarded red access ladder.
- **Organic coastal city, dense HK/SG skyline, Kowloon tenements, 3D multi-arterial traffic & lush trees** (`364db9d` -> `3cb7f20`): Removed disconnected secondary grid roads in favour of a connected 4-lane arterial hierarchy + 6-lane coastal highway with zero overlapping asphalt (`coastal_layout.gd`), dark damp urban alleys, organic city clusters, and twin-pylon cable-stayed and steel tied-arch river bridges. Packed dense stepped HK/SG skyscrapers with glowing rooftop helipads and illuminated corporate crown signage (`coastal_blockout.gd`), 35 gritty Kowloon *tong lau* tenements around `ROOFTOP_RESERVATION` (preserving the north `-Z` wave corridor), ~104 MultiMesh sculpted 3D vehicles (sedans, SUVs/vans, HK/SG double-decker buses) across all major arterials with panic braking/inundation/reset, and dense mature branching 3D trees lining avenues, parks, and both riverbanks (`living_districts.gd`).
- **Validation**: Re-imported cleanly (`--headless --import`), passed all 7 headless and Forward+ Metal suites (`foundation`, `ocean`, `tsunami`, `apartment`, `rooftop`, `ship`, `unified`), visually inspected combined `01-ordinary` through `04-surge` 1920 × 1080 High Metal renders across all three locations, and rebuilt and verified `exports/The Waves.app` (`601,968 KiB` / ~587.9 MiB, strict `codesign --verify --deep --strict` + 10 s Metal 4.0 launch).
- **1920 × 1080 Metal performance (Apple M3 Pro, Forward+, VSync 1; M11.1 -> M11.2)**:
  - *Apartment High*: 74.5–75.7 FPS (p95 14.32–14.61 ms) -> **65.2–145.5 FPS** (p95 9.14–16.43 ms, GPU p50 12.27–18.57 ms).
  - *Rooftop High*: 72.0–75.7 FPS (p95 14.35–15.23 ms) -> **60.5–73.2 FPS** (p95 15.11–18.47 ms, GPU p50 13.45–16.64 ms).
  - *Ship High*: 64.9–75.7 FPS (p95 14.39–16.38 ms) -> **69.0–75.7 FPS** (p95 14.72–16.07 ms, GPU p50 10.35–14.25 ms).
  - *Apartment Ultra*: 56.5–76.0 FPS (p95 15.79–18.60 ms) -> **45.2–60.7 FPS** (p95 17.44–24.33 ms, GPU p50 16.32–22.29 ms).
- **Footprint**: `./tools/disk_usage.sh` measured 2,143,284 KiB (~2.04 GiB) checkout total and 2,196,060 KiB (~2.09 GiB) total attributable footprint against the authorised 30 GB active-project budget. Handover archive `reports-local/m10_2/The-Waves-Handover.zip` refreshed. Ready for Paul's manual playtest and next authorised task.

## M11.3 · Dynamic 24-hour time-of-day, 4-mode weather, random city lights, siren toggle, refreshed menu previews & GitHub showcase

Completed the M11.3 atmospheric, lighting, UI, and release-polish milestone across three parallel slices (`time-weather`, `city-lights-fix`, `ui-siren`) merged cleanly into `main`, with an integration fix in `tests/unified_smoke.gd` verifying dry Windy mode `state.rain == 0.0` alongside preserved `state.rain_intensity == 0.65`.

- **Dynamic 24-hour time-of-day, real Sun/Moon/stars, 4-mode weather & ocean sun-glitter** (`178e06e`): Extended `OceanState` (`ocean_state.gd`) with `enum WeatherMode { CLEAR, RAINY, WINDY, SEVERE }` and shared atmospheric controls (`time_of_day`, `weather_mode`, `sky_clarity`, `wind_strength`, `rain_intensity`, `siren_enabled`, `daylight_factor`, `lightning_flash`). Upgraded `evening_weather.gd`, `ocean_atmosphere.gdshaderinc`, `ocean_sky.gdshader`, `ocean_surface.gdshader`, and `evening_rain.gdshader` with a continuous 24-hour solar/lunar arc, visible Sun disc + solar corona + Mie halo, Moon + procedural night starfield, 4 weather modes (`Clear`, `Rainy`, `Windy`, `Severe`) with Severe storm lightning + `reduced_motion` damping, two-lobe solar/lunar ocean glitter specular, and wind-slanted rain.
- **Uncorrelated random building window lights, time-of-day city lighting & dynamic wind** (`05c4c10`): Replaced correlated modular window formulas in `coastal_blockout.gd` and `living_districts.gd` with an uncorrelated 32-bit bit-mixed avalanche hash (`_mix32` / `window_hash_f`) + 2700K/3800K/5500K color temperatures and 3D `hash31` interior room seeds, completely eliminating diagonal/zig-zag window striping on skyscrapers and tenements. Added `daylight_factor` city dimming (preserving rolling coastal power outages) and wired dynamic `wind_strength` / `weather_mode` into tree canopies (`city_surface.gdshader`) and tall-ship billowing square sails (`ship_observation.gd`).
- **Time/weather Settings UI, warning siren toggle & weather/thunder audio** (`2a23e6e`): Added persisted **Time and weather** controls (`Time of day` 00:00–24:00 with `HH:MM · Phase` readout, `Weather` selector, `Sky clarity`, `Rain intensity`, `Wind strength`) and **Warning siren** toggle under **Sound** in `experience_menu.gd` and `apartment_scene.gd`, preserving preferences across `reset_lab()`. Added immediate siren silencing, weather-adaptive rain/wind mix, and Severe-mode distant thunder rumble in `soundscape.gd`, plus regression assertions in `tests/unified_smoke.gd`.
- **Refreshed menu previews, GitHub showcase & standalone app**: Refreshed all 4 in-game menu thumbnails (`the_waves/ui/previews/title-coast.jpg`, `apartment.jpg`, `rooftop.jpg`, `ship.jpg`) from live M11.3 Metal renders and visually verified both the Title and Perspective Select screens. Added 6 curated 1920 × 1080 JPEG showcase screenshots in `docs/screenshots/` and embedded them in `README.md`. Re-imported cleanly (`--headless --import`), passed all 7/7 headless and Forward+ Metal suites (`foundation`, `ocean`, `tsunami`, `apartment`, `rooftop`, `ship`, `unified`), and rebuilt and verified `exports/The Waves.app` (`605,380 KiB` / ~591.2 MiB, strict `codesign --verify --deep --strict` + 10 s Metal 4.0 launch).
- **1920 × 1080 High Metal performance (Apple M3 Pro, Forward+, VSync 1; M11.3)**:
  - *Apartment High*: **61.7–75.2 FPS** (`01-ordinary` 75.2, `02-approach` 67.7, `03-crest` 62.9, `04-surge` 64.2, `05-recession` 61.7; p95 14.68–17.32 ms).
  - *Rooftop High*: **62.2–75.7 FPS** (`01-ordinary` 75.7, `02-approach` 72.0, `03-crest` 62.2, `04-surge` 74.9, `05-recession` 75.7; p95 14.22–17.64 ms).
  - *Ship High*: **70.1–75.7 FPS** (`01-ordinary` 75.7, `02-approach` 70.1, `03-crest` 75.7, `04-surge` 75.6, `05-recession` 75.7; p95 14.45–15.65 ms).
- **Footprint**: `./tools/disk_usage.sh` measured 2,187,232 KiB (~2.09 GiB) checkout total and 2,245,832 KiB (~2.14 GiB) total attributable footprint against the authorised 30 GB active-project budget. Handover archive `reports-local/m10_2/The-Waves-Handover.zip` refreshed and `main` pushed to GitHub.
