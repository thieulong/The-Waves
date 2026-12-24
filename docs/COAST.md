# The Waves · Coastal UE5 build (historical notes)

Use [the current setup guide](README_UE5_SETUP.md) for Stage 9 and later. Older installation and backup paths below have been retired.

Use `Builds/Coast/Mac/TheWaves.app`. The preceding playable package is in `Builds/Polished/Mac`. Godot remains the reference for gameplay. The intended final engine is UE5.

## Playing

Choose a perspective and weather at launch, set local time and the rain and wind percentages, then select **Enter world**. Tab or Escape opens the controls in play. Use WASD and mouse, 1–3 for locations, T for the tsunami, R to reset and P to pause. The clock advances at simulation speed. Sunlight and moonlight share the existing directional light.

## Coast and wave

The waterfront is 910 metres seaward of the apartment. The CBD spans four rows behind the coastal towers, with shorter neighbourhoods inland. A winding channel separates the western quay from the mainland. The deck starts near the second bend. The river profile in the world builder and the C++ wave sampler must stay in sync.

The current follows the channel tangent. A potential-flow approximation diverts water around circular proxies for the CBD buildings. The rendering pass estimates local run-up from velocity head and adds turbulent wakes. The main spray planes now face inland. Their random seeds and lifetimes stay positive, and the clouds shrink at either end of their lives. Shader changes break up the foam and soften rain. Traffic still responds to sampled depth and velocity.

The solution uses a prescribed travelling wave and local approximations. It cannot resolve reflected waves, conserve displaced volume around every structure, or simulate collapsing buildings. The rise is intentionally exaggerated. A coupled shallow-water simulation would be the next step for realistic street-scale routing. Compare the leading edge and sustained flow with the [NWS tsunami FAQ](https://www.tsunami.gov/?page=tsunamiFAQ).

The historic [Poly Haven pinnace](https://polyhaven.com/a/ship_pinnace) is the same source mesh as the Godot version. The deck, fittings and berth changed. Trees, the apartment plant, equipment and cannons use the existing asset collection. The parks use simple lawns. Towers and vehicles still use generated geometry. Car paint varies per instance, and glazing uses grouped office lights with a daylight response.

## Building and checking

From this directory's project root, use the editor build and asset generator in the previous comparison notes. The full rebuild driver is `Tools/ue5_scripts/rebuild_review_assets.py`. Keep the imported asset manifest in Saved/Logs. Run the Mac Development cook with -build -cook -allmaps -stage -pak. Copy the signed staged app from Saved/StagedBuilds/Mac to a fresh destination. The earlier archive command could mix an old asset container with new code.

Run `./Tools/review_coast.sh` to capture the menu and seven in-game views under Saved/Comparison/Coast. The review exercises menu opening and dismissal programmatically, applies weather through the simulation subsystem and sends W through the controller. Event snapshots use time jumps. The ship distance uses moving deck coordinates. The result marker covers walking and grounding. It does not rate the quality of the image or test every menu click.

## Packaged Mac review

Strict code signature check passed. Three automated runs passed the locomotion checks. The warm High run captured eight 1280×720 frames. See Saved/Comparison/Coast/runtime.log and the PNGs. The reduced run used the same launch with -ExecCmds="sg.ShadowQuality 0,sg.PostProcessQuality 0,sg.ReflectionQuality 0,sg.GlobalIlluminationQuality 0,r.ScreenPercentage 65,csvprofile frames=85". See reduced.log. Review throughput was about 5.6 and 6.9 frames/s respectively including screenshots and time jumps. These measurements cannot establish interactive FPS. The original 480 frame capture exceeded the test length, so future reviews request a 100 frame startup sample.

Priorities for the next pass

1. Compare rendered water height with the deck sampler every frame through 57–61 s. The ship-crest image shows the underside of the water and a gap in the channel despite valid deck grounding. Fix surface alignment and underwater rendering before accepting this shot.
2. Profile a continuous run without captures and separate CPU mesh work, shader stalls and GPU cost. Test menu clicks and rain continuity interactively.
3. Break up the straight white spray band, reduce daytime facade emission, open up the skyline and restore foreground depth. Inspect the ladder, plant and AC positions manually. The current views do not cover them.

## Water performance experiment 1

The signed Development build in Builds/WaterLab/Mac adds a development-only -WaterBench mode. From the project root run `Tools/water_bench.sh full frozen small opaque full2 half scale both`. Each process enters the rainy rooftop at 15:00, jumps once to 66 seconds and runs continuously to 82. Samples use elapsed wall time between ocean ticks from 70 to 82 seconds. No screenshot requests or walking inputs occur. Saved/WaterLab contains the raw logs and full-run Unreal CSVs. Reusing a mode name replaces that log. The 1280×720 request used the existing mixed scalability settings (shadow, GI, reflection and postprocessing at 0, effects and AA at 3). The HUD tier label alone cannot establish the actual settings.

| Variant | FPS | Mean frame ms | p95 ms | CPU geometry ms |
|---|---:|---:|---:|---:|
| Full 144 × 192 | 9.00 | 111.11 | 161.07 | 4.28 |
| Freeze geometry after 69 s | 8.47 | 118.12 | 173.17 | 0 |
| Smaller 96 × 128 | 8.71 | 114.82 | 174.91 | 2.28 |
| All translucency disabled | 12.41 | 80.60 | 115.49 | 4.34 |
| Full repeat | 8.63 | 115.91 | 170.98 | 4.76 |
| Separate translucency 50% | 8.85 | 112.97 | 164.77 | 4.32 |
| Screen percentage 65% | 8.98 | 111.31 | 159.72 | 3.88 |
| Both settings | 9.12 | 109.65 | 158.19 | 4.20 |

The full runs averaged 109.80 and 113.27 ms GPU time versus 6.41 and 6.96 ms game thread time in Python CSV rows [45:115] including header at index 0. Full modes alone ran the 120-frame CSV profiler. Resolution overrides were acknowledged by the console, actual internal render sizes were not independently measured. Freezing geometry leaves the shader, spray and scene active. Disabling translucency affects the whole scene and cannot isolate spray. No test overrides have been applied to the playable defaults.

Next isolate individual passes with rain, crest mist, windows and distant city geometry disabled one at a time, preserving camera and weather. Pin effective graphics settings and compare frame times and matched screenshots before changing any assets. Preserve full water resolution.

## Render isolation experiment 2

Use `Tools/render_bench.sh full rain mist windows city water light shadow clouds fog opaque full2` and `Tools/render_bench.sh full3 shader trees direct sky volume compact full4`. Reusing labels overwrites the corresponding log and screenshots. Use unique numeric suffixes for repeats. The script targets Builds/RenderLab2/Mac/TheWaves.app. The first series used Builds/RenderLab/Mac, before adding the tree probe and ensuring the diagnostic water material survives topology changes. Both used the existing coastal cook.

Each process runs the same rainy rooftop approach at 15:00. Console overrides request 100% screen percentage, dynamic resolution and VSync off, shadows, GI, reflections and post at 0 and other quality groups at 3. The menu tier label does not reflect those overrides. Only 70–82 s contribute to timing. Afterward the test rewinds to 76 s, pauses and captures a 1280 × 720 frame under Saved/RenderLab. Animation history, debris and temporal effects can still differ. The HUD rate at capture is outside the timing interval. Rates below use wall time between ocean ticks, without a CSV profiler. No performance overrides are applied to normal play.

| First series | FPS | Mean ms | p95 ms |
|---|---:|---:|---:|
| Baseline | 8.75 | 114.3 | 163.9 |
| Hide rain curtain | 8.51 | 117.5 | 171.7 |
| Hide breaking spray | 8.74 | 114.4 | 158.5 |
| Default material on 272 tower facade and glass slots | 8.78 | 113.9 | 161.8 |
| Hide 73 tower meshes | 5.93 | 168.5 | 221.9 |
| Hide ocean surface | 9.12 | 109.7 | 159.5 |
| Disable lighting show flag | 13.64 | 73.3 | 90.1 |
| Disable dynamic shadows with shadow quality already at 0 | 8.67 | 115.3 | 168.7 |
| Disable volumetric cloud | 9.45 | 105.8 | 152.4 |
| Disable fog | 8.85 | 113.0 | 166.3 |
| Disable all translucency | 11.44 | 87.4 | 134.9 |
| Baseline repeat | 8.83 | 113.3 | 157.9 |

The tower test leaves separate signs floating and exposes background pixels. The windows test still shows some lit panes. Neither isolates all window lighting. Hiding the surface removes the bright foam band while hiding mist leaves it intact. The full lighting and translucency toggles affect multiple overlapping passes. Do not add their savings together.

| Second series | FPS | Mean ms | p95 ms |
|---|---:|---:|---:|
| Baseline | 9.06 | 110.4 | 149.4 |
| Default surface instead of single-layer ocean material | 18.81 | 53.2 | 91.4 |
| Hide 154 tree components | 19.20 | 52.1 | 63.4 |
| Direct lighting off | 9.10 | 109.8 | 154.2 |
| Sky lighting off | 8.79 | 113.8 | 154.4 |
| Translucency lighting volume off | 8.77 | 114.1 | 161.3 |
| Volume dimension 32 instead of 64 | 8.81 | 113.5 | 160.2 |
| Baseline repeat | 8.76 | 114.1 | 172.6 |
| Trees hidden repeat | 19.28 | 51.9 | 65.4 |
| Default surface repeat | 18.34 | 54.5 | 92.1 |
| Request distance refraction culling at 60 m | 8.73 | 114.6 | 168.7 |
| Single layer reflections off | 8.75 | 114.2 | 157.6 |
| Final baseline | 8.94 | 111.9 | 157.9 |

The final five rows use `Tools/render_bench.sh trees2 shader2 refraction reflection full5`. Console values were accepted, but refraction culling has renderer prerequisites and activation was not confirmed in a GPU capture. The first batch runner exited with a shell parsing error after printing the last result because the script was edited in place during the run. All 25 logs show normal game exit and were reanalysed together with their PNG dimensions using `python3 Saved/RenderLab/check.py`. Subsequent batches completed successfully.

The checkerboard test changes the shading model, depth and visibility of underlying surfaces along with the shader code. It does not prove the procedural foam alone costs 60 ms. Trees hidden behind water are a plausible contributor. Next compare a four-way test with default and single-layer surfaces, each with and without trees. Then test distance-based foliage detail and visibility against views from the ship and apartment, including recession. Require intact riverbanks and no visible popping before promoting changes.

## Foliage and water experiment 3

Correction to experiment 2. The old substring filter for tree also matched street_lamp. Of the 154 components, 128 are trees and 26 are lamps. The new controller checks four tree mesh names explicitly. Use the TreeControl and TreeLOD development packages for corrected results. The older RenderLab binaries still have the old filter.

From the project root, run `Tools/foliage_bench.sh` for the full comparison. The runner replaces its own previous logs and PNGs in Saved/FoliageLab/control and candidate. The tree count includes 22 island_tree_01, 64 island_tree_02, 21 island_tree_03 and 21 jacaranda_tree. The control uses the original cooked assets. During the first matrix Unreal was also reducing meshes in the editor. The final control is collected separately.

| Original geometry | FPS | Mean ms | p95 ms |
|---|---:|---:|---:|
| Original ocean, trees visible | 8.30 | 120.51 | 167.82 |
| Original ocean, only trees hidden | 18.72 | 53.42 | 66.16 |
| Original ocean, only lamps hidden | 8.37 | 119.42 | 168.70 |
| Default material, trees visible | 17.27 | 57.92 | 103.04 |
| Default material, trees hidden | 20.12 | 49.69 | 63.41 |
| Original ocean, trees visible repeat | 8.38 | 119.40 | 170.27 |

With trees hidden, replacing the ocean material saves only 3.73 ms in this matrix. With trees visible the same substitution saves 62.59 ms. This is evidence of an interaction. The benchmark cannot assign that difference to a particular GPU pass.

The four source meshes and starting controller are backed up in Saved/FoliageLab/original. Tools/ue5_scripts/tree_lods.py uses UE static mesh reduction with target triangle fractions 1, 0.32, 0.07 and 0.015 at screen sizes 1, 0.42, 0.18 and 0.065. It skips assets with multiple existing levels. No distance cutoff or blanket hiding is applied in normal play. The benchmark's -OriginalTrees option forces LOD 0. -TreeViews captures the apartment, roof and ship at 2 s and the ship at 245 s after timing. These are paused snapshots following clock jumps. They cannot establish whether transitions are smooth during free movement.

### Playable result

Use Builds/TreeLOD/Mac/TheWaves.app for testing. Builds/Coast/Mac remains the previous playable package. All 128 tree components reported four cooked levels in TreeLOD and one in TreeControl. Both candidate runs used the production ocean, original lighting settings of the benchmark and normal automatic LOD selection. No editor mesh generation was running during these four tests.

| 1280 × 720 rainy roof, 70–82 s | FPS | Mean ms | p95 ms |
|---|---:|---:|---:|
| Candidate full | 17.82 | 56.12 | 70.65 |
| Candidate full2 forced highest tree detail | 8.87 | 112.74 | 154.26 |
| Candidate full3 automatic repeat | 17.96 | 55.67 | 69.54 |
| Control full3 original cook | 8.80 | 113.65 | 161.92 |

Strict codesign verification and all seven scripted movement checks passed. The full-0 through full-3 images retain roadside and riverside trees. Saved/FoliageLab/review/ship-crest.png still shows the underside of the water with a gap in the channel. A grounded observer does not establish visual validity. The approach still has excessive white foam. These tests do not measure sustained FPS in the other locations.

Next compare mesh height against the moving deck and analytic water sampler along the river at 57–61 s. Profile the optimised build across all locations before committing to another performance change. Keep the full geometry fallback for comparison, and check foliage transitions while walking.

## Stage 4 · Tall ship and crest

Select ship with 3. The default view stays on deck. V switches between deck and a horizon-level exterior camera that follows the mooring, H hides the overlay and T triggers the event. A location change returns the player to first person. The camera changes the view only. The observer remains on the deck.

### Assets and motion

The original local CC0 ship_pinnace consists of seven glTF parts. The previous builder hid four of them and raised the replacement deck to the 6.5 m model datum. The builder now retains the stern, hull, deck, interior, details, sails and rigging. The weather deck uses a 4.85 m datum at 1.35 scale with the bow toward local negative Y. A planked section covers the open hold. The mast, gun carriage and perimeter colliders are simplified. The visible imported details are not individually collidable.

Tools/ue5_scripts/build_world.py contains build_vessel. Tools/ue5_scripts/vessel_pass.py replaces the attached ship group in the existing map, binds local materials from pinnace_materials.py, regenerates the ocean, spray, deck wash and topsail materials and saves the level. Source/TheWaves/Ship/VesselRig.cpp adds four curved sails, yards, stays, shrouds, ratlines and rails. Cloth motion is shader-driven by wind and simulation time. Config/DefaultGame.ini includes /Game/Maritime in the cook for runtime loading.

The ship now samples the same yaw as its actual transform. The bow-to-stern height difference rotates about the beam and the side difference rotates about the length. The ocean ticks after the vessel, snapshots its transform before parallel mesh work, and adds eleven columns along the berth. A feathered hull clearance region constrains surface vertices against the deck plane. Small GPU-only swells fade out over the mooring to avoid extra vertical displacement. Wash responds to the side impact signal. The travelling wave still uses prescribed motion and local flow approximations. The contact patch does not conserve displaced volume and the rig does not solve cloth physics.

### Validation

From the project root run `Tools/vessel_review.sh Stage4`. The review invokes the signed Mac Development package with -VesselReview at 1280 × 720. Output is Saved/Vessel/Stage4. Frames 017 and 029 show the exterior, 041 and 052 look forward and aft, 076 through 156 sample the wave, 168 shows sustained surge and 181 shows recession. The scripted camera test calls the same handler as V. It does not test a physical keypress. The stepped 55–65 s sweep tests 101 samples. TopSurface in Player/VesselReview.cpp finds the highest triangle directly below or above the eye XY by interpolating the CPU procedural mesh. It excludes GPU material offsets. Samples test the default position, not every possible place on deck. Frame rates shown on the paused captures are not benchmarks.

To reproduce the moving observer test, launch the same executable with -WavesPlayabilityReview -ReviewStartMenu. For the independent rooftop performance test run `RENDER_APP=Builds/Stage4/Mac/TheWaves.app RENDER_OUT=Saved/Vessel/Stage4/bench Tools/render_bench.sh full`. Use the original 70–82 s interval. The control under Saved/Vessel/VesselBefore recorded 21 submerged samples and a minimum clearance of −2.64 m. It used the previous spawn and deck, so the comparison measures the whole change.

### Verified Stage 4 package

Builds/Stage4/Mac/TheWaves.app passed strict local signature verification. All seven locomotion checks and both camera transitions passed. The stepped test measured 0 of 101 submerged samples and a minimum +2.24 m eye clearance at the default location. The independent rooftop approach benchmark reported 18.44 FPS, 54.24 ms mean and 67.78 ms p95 over 221 intervals. These data do not verify every walking position, accelerated playback or real-world fluid response. Captures and logs are in Saved/Vessel/Stage4. Previous TreeLOD package preserved.

The final run had no ship_pinnace Nanite material fallback warnings. There were 33 warnings about missing Nanite material usage on other meshes. Inspect those bindings before the next environment pass. The upper canvas still differs from the weathered lower sails. The rooftop approach shows separate foam patches but the extreme close-up still has a repeated vein pattern. Next test continuous approach and crest from multiple deck positions and speeds, then refine the riverbank, breaking crest and spray with matched timing runs.

### Stage 5 waterfront review

The Stage4 package remains the control. The first Stage5 trial exposed angular hills and an empty gap between the path and the western district. The second pass Stage5B smooths the horizon, instances existing island trees across this gap, lays streets, corrects the offshore wake bounds and distributes impact spray across the CBD rows. In the optional TreeViews benchmark, resetting vehicle state on rewind prevents debris from the end of the approach remaining overhead in the ordinary apartment capture.

The map migration Tools/ue5_scripts/harbour_pass.py is for a Stage4 map only. The updated build_world.py handles future placements. Tools/ue5_scripts/harbour_materials.py duplicates the imported parent chains locally and repoints the affected project materials using the Stage4 log. Both scripts have already run. Original map, affected material copies and source snapshots live in Saved/Harbour/original. Keep the generated Maritime materials when rebuilding the map. Rebuild the editor target before inspecting the new C++ in Play In Editor.

Source/TheWaves/Water/HarbourLandscape.cpp builds scenery at game start. It uses the river function from Simulation/TheWavesTsunamiMath.cpp. Decorative shoreline geometry has no collision, navigation or per-frame simulation. Only the 43 primary CBD towers use the relocated grid for local wakes and flow deflection. The low-rise buildings are visual stand-ins. The model still approximates impacts and does not resolve water around every facade. Keep tower placement, UrbanObstacles and the flow sampler together.

Run from the UE review root on macOS.

```sh
Tools/vessel_review.sh Stage5B
RENDER_APP=Builds/Stage5B/Mac/TheWaves.app RENDER_OUT=Saved/Vessel/Stage5B/bench TREE_VIEWS=1 Tools/render_bench.sh full
Builds/Stage5B/Mac/TheWaves.app/Contents/MacOS/TheWaves -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -WavesPlayabilityReview -ReviewStartMenu > Saved/Vessel/Stage5B/play.log 2>&1
grep -F '[WavesReview]' Saved/Vessel/Stage5B/play.log
```

The first Stage5 run achieved 17.86 FPS, 56.00 ms mean and 69.67 ms p95 over 213 intervals. The older Polished game was running in the background during this pass. These measurements cannot isolate the cost of geometry. The scripted clearance test steps time at the default deck position. It does not cover all deck locations or playback speeds.

Stage5B passed strict signature verification, seven movement checks and two camera transitions. Minimum clearance +2.24 m, zero submerged samples out of 101. Zero missing Nanite usage warnings or logged errors in the three test logs. Traffic returned to highway level in full-0.png. The approach measured 17.14 FPS, mean 58.36 ms and p95 73.40 ms across 204 intervals at 1280×720 with the render_bench mixed settings. Keep this as a visual review package. Next isolate one game process for matched GPU timing, test vegetation and water cost separately, then address daytime window emission, repetitive facades, open pavement and foam patterning. Images and logs in Saved/Vessel/Stage5B.

### Stage 6 architectural and street pass

Use Builds/Stage6/Mac/TheWaves.app. Replace this target after verifying future signed builds. Source snapshots from Stage 5B are in Saved/Street/original. No external assets were required. Apply Tools/ue5_scripts/street_pass.py after rebuilding the Stage 5B map. It resets tower emission parameters, removes excess park trees, shortens old roads, staggers the tenements and fits the imported condenser units to rails. Tools/ue5_scripts/street_bounds.py logs actor bounds. The bottom of a condenser mesh is a drain line. Verify cabinet support visually with view 4 even if its bounds pass. The in-progress material editing warning about a missing single layer input must be checked against the final cook.

Water/HarbourLandscape.cpp builds four local streets with aligned kerbs and lots. The main highway carries the simulated traffic. The new side streets are scenery without traffic, pedestrian navigation or extra hydraulic obstacles. The buildings are procedural, with visible repetition. The custom water shader in Tools/ue5_scripts/build_water_and_atmosphere.py uses broken noise fields and a crest mask for foam. It changes surface shading only.

Repeat on macOS from the review root with no other game instance running.

```sh
export RENDER_APP=Builds/Stage6/Mac/TheWaves.app RENDER_OUT=Saved/Vessel/Stage6/bench
TREE_VIEWS=1 STREET_VIEWS=1 Tools/render_bench.sh full
Tools/vessel_review.sh Stage6
"$RENDER_APP/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -WavesPlayabilityReview -ReviewStartMenu > Saved/Vessel/Stage6/play.log 2>&1
grep -F '[WavesReview]' Saved/Vessel/Stage6/play.log
```

The timed approach precedes the paused review poses. full-0 through full-3 are the previous game views. full-4 through full-7 are inspection cameras for AC supports, street level, elevated neighbourhood and parapet. The latter four do not represent playable locations. Stage 5B matched full run 34.56 FPS, 28.93 ms mean and 35.15 ms p95. Disabling tree components yielded 39.07 FPS. The subsequent water and tower probes overlapped with editor startup and should not be used to attribute costs. First Stage 6 trial 36.11 FPS, 27.69 ms mean and 34.09 ms p95. Live Computer Use on this trial confirmed viewpoint switching, roof movement and tsunami input. The second pass corrects cabinet support, excess foam, blank house backs, pavement and a street camera inside a yard.

Stage 6 final passed strict local signature verification, seven movement cases, two vessel camera transitions and 101 stepped deck samples with minimum eye clearance 2.24 m. No runtime errors or missing Nanite usage flags in the three test logs. The mixed-settings 1280×720 approach achieved 35.76 FPS across 428 intervals, 27.97 ms mean and 34.43 ms p95. Single-run comparison only. The AC trays now visibly carry the cabinets. Roof-crest shows less repetitive foam but still reads as a dark wall. Next refine a single street block with recessed glazing, shops, side-road junctions and parked traffic, test against this timing, then iterate on breaking spray and crest lighting. Recheck at native display resolution.

### Stage 7 district review

The stable app location is Builds/Stage6/Mac/TheWaves.app. The Stage6 directory name is retained for existing links. Use Play Balanced.command beside it for 1600×900 at 80% internal scale and reduced rendering costs. It uses Tools/render_profile.sh from this checkout. The HUD preset name does not describe these command-line overrides. Open the app directly for normal settings.

Tools/ue5_scripts/district_pass.py builds the Stage 7 ocean, spray and M_Estuary materials. Run it after harbour_pass.py and street_pass.py when regenerating assets. The level map is unchanged. HarbourLandscape.cpp selects glazing, masonry, render or terrain by vertex alpha. Traffic/DistrictRoad.h defines the shared curved centre lines. TrafficManager uses negative lane indexes for parked cars and resets state when the simulation clock rewinds. This avoids reusing positions from the flood in ordinary-world captures. The side roads have parked cars and four cross streets. Moving traffic still uses the highway. Decorative buildings have no player collision or individual hydrodynamic response.

Reproduce the captures from the UE review root with other instances closed.

```sh
export RENDER_APP=Builds/Stage6/Mac/TheWaves.app
export out=Saved/Vessel/Stage7
RENDER_OUT="$out/bench" TREE_VIEWS=1 STREET_VIEWS=1 DISTRICT_VIEWS=1 Tools/render_bench.sh full
VESSEL_OUT="$out" Tools/vessel_review.sh Stage6
"$RENDER_APP/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -WavesPlayabilityReview -ReviewStartMenu > "$out/play.log" 2>&1
BENCH_X=1600 BENCH_Y=900 BENCH_SCALE=80 BENCH_BALANCED=1 RENDER_OUT="$out/balanced" Tools/render_bench.sh full
BENCH_X=3024 BENCH_Y=1964 RENDER_OUT="$out/native" Tools/render_bench.sh full
```

Views 8 and 9 show the advancing crest at 74 and 82 s. View 10 looks down a side street toward a junction. Views 4–10 are HUD-free inspection cameras. The pre-revision native test under Saved/Stage7/trial/native verified a 3024×1964 image and averaged 8.91 FPS. The trial at the same output size with 60% internal scale and reduced TSR history achieved 21.01 FPS. The 1600×900 alternative reached 37.39 FPS. These use the same benchmark graphics overrides and a 70–82 s rooftop segment. Full game performance varies with weather, camera, display and background load.

Final Stage 7 passed strict local signature verification, 7 movement cases, 2 camera transitions and 101 stepped deck checks (minimum clearance 2.24 m). Matched 720p approach averaged 35.15 FPS, mean 28.45 ms, p95 34.60 ms. Balanced measured 37.99 FPS, mean 26.32 ms, p95 32.56 ms. Confirmed a parked vehicle entered transport at 70.55 s with 0.91 m local depth. On the live Balanced playthrough, tested perspective switching, movement, tsunami, reset and accelerated ship view. Rainy 4× ship view showed 26.3 FPS at one instant and detached bright mist above the distant wave. Investigate crest attachment and distance fade, parked vehicle detail, repetitive windows and the costs of wet evening lighting next. Camera 10 has a van in the foreground. Use camera 5 for the main street.

### Stage 8 vehicle and architectural review

Builds/Stage6/Mac/TheWaves.app remains the canonical playable location. The first trial is logged under Saved/Stage8/trial and original changed assets under Saved/Stage8/original. This pass uses the project mesh generator and existing texture library. No third-party vehicle downloads were imported.

To regenerate only the fleet GLBs from the project root, run

```sh
python3 - <<'PY'
from Tools.arch_gen.generate_arch_meshes import build_fleet
for kind in ('Sedan','SUV','DeliveryVan'):
    build_fleet(kind).export_glb('RawAssets/Vehicles/SM_Vehicle_'+kind+'.glb')
PY
```

Run Tools/ue5_scripts/fleet_pass.py via the UE editor ExecutePythonScript option. It reimports the vehicle meshes into their existing paths, binds materials, generates four screen-size LODs and runs district_pass.py for ocean, mist and M_Estuary. Keep the original material slot names for the traffic manager. Building changes in HarbourLandscape.cpp include stepped roofs, stair cores, projecting bays and rear balconies. Wall and road finish selection still uses vertex alpha. M_Estuary samples the existing brick_wall_02, concrete_wall_006 and asphalt_04 diffuse textures. The revised wave anchors spray nearer the surface and dims it at dusk. This remains an approximation using translucent planes.

The new Balanced menu option uses 80% internal resolution with lower shadows, reflection, GI and post-processing settings at the current output size. The optional Play Balanced.command launcher still sets 1600×900 and explicitly overrides rendering variables, including TSR and fog. The launcher and menu are separate measurements. Some project settings override scalability. Use the standard app when testing the menu. G cycles Low, Balanced, High and Ultra.

```sh
export RENDER_APP=Builds/Stage6/Mac/TheWaves.app
export out=Saved/Vessel/Stage8
RENDER_OUT="$out/bench" TREE_VIEWS=1 STREET_VIEWS=1 DISTRICT_VIEWS=1 FLEET_VIEWS=1 Tools/render_bench.sh full
VESSEL_OUT="$out" Tools/vessel_review.sh Stage6
"$RENDER_APP/Contents/MacOS/TheWaves" -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput -WavesPlayabilityReview -ReviewStartMenu > "$out/play.log" 2>&1
BENCH_X=1600 BENCH_Y=900 BENCH_SCALE=80 BENCH_BALANCED=1 RENDER_OUT="$out/balanced" Tools/render_bench.sh full
```

Review poses after the benchmark are paused time samples. View 11 is the car inspection, 12 is the river and 13 is a rainy rooftop. They do not establish continuous frame pacing. The first trial averaged 32.73 FPS at 720p and 35.24 FPS in the Balanced launcher profile.

### Stage 8 packaged results

The signed Mac Development build remains in Builds/Stage6/Mac. The final rooftop runs over seconds 70–82 averaged 34.84 FPS at 720p (28.70 ms mean, 34.86 ms p95) and 37.59 FPS at 1600×900 Balanced with 80% internal scale (26.60 ms mean, 32.82 ms p95). Stage 7 recorded 35.15 and 37.99 FPS respectively. These are individual runs. The menu preset retains the current output size.

Saved/Vessel/Stage8 contains the results. All seven movement checks passed. The live High session visited the apartment, roof and ship, triggered the tsunami and reached ordinary ocean restoration. Both ship views passed scripted review. The deck camera cleared water by at least 2.24 m across 101 samples. Fixed diagnostic pose 12 falls underwater at 65 s. Switch that pose to a ship-relative exterior view for surge review. Next focus on vehicle contact shadows, facade variation and local impact spray where the wave meets buildings, then repeat the two rooftop runs.

## Stage 9 packaged checkpoint

The current build is Builds/Mac/TheWaves.app. Use Play The Waves.command at the root. Commands and keyboard controls are in README_UE5_SETUP.md. Keep only this package for future iterations.

The first Balanced rooftop run recorded 37.48 FPS. Applying the revised Balanced rendering overrides at 1600 × 900 with 80 percent internal resolution gave 54.39 FPS over 651 intervals during simulation seconds 70–82, averaging 18.38 ms with 25.13 ms p95. The profiles differ in lighting and AA. The timed test bypasses the menu. All seven movement checks passed, including both ship camera checks in the separate vessel suite and 101 deck samples above water. The mouse input test sent MouseX / MouseY through Unreal and recorded 4.90 degrees yaw and 2.80 degrees pitch. In live play keyboard startup, scenario changes, pause, reset, manual triggering and a five-second delay worked. Automated native clicks and drag were inconclusive. Confirm physical tracking and menu hit testing on the three-monitor Mac before marking mouse input resolved.

Known visual gaps include broad untextured lawns, sparse contact shadows, repeating residential silhouettes and the uniform wave band. Clarity is a shading approximation. No third-party city was substituted. Next capture right-facing apartment and roof views in daylight and trace the remaining empty lots before adding detail. Compare graphics profiles with identical scripted events.

## Stage 10 water and inland streets

The production surface uses 432 × 272 cells plus ship refinement. The finite-depth wave components in SampleProfile contribute to elevation, gradient and vertical speed. The ocean material adds falling foam. The ship response uses earlier water levels on the steep front, then tracks the mean again. The roof and deck no longer clamp crest height to protect the player. The apartment remains dry. Actual immersion depends on height, speed, viewpoint and position.

Run the verification commands in README_UE5_SETUP.md. Tools/vessel_review.sh compares eye height against mesh triangles in 0.1 second steps on the default event, checks the first and last samples are clear and requires temporary immersion on both decks. Inspect Saved/Vessel/current/Roof_198.png, Roof_235.png, Roof_277.png and Vessel_086.png, Vessel_116.png. The scripted clock is independent of display FPS.

Saved/RenderLab/full-14.png is the aerial road inspection. Views 15–17 show the apartment exterior, inland rooftop and east neighbourhood respectively. The moving traffic still follows the original corridors. Added residential streets are scenery. Keep the first hill beyond the eastern boulevard join at Y=190 m. Check that the existing roadway reaches the collector before raising any terrain.

Content/Slate/Breaker.png is generated title art loaded into a transient texture. Build/Mac/Resources/Assets.xcassets supplies the generated app icon. The start screen is separate from the live water renderer. The glass uses world height to drive falling streaks. Rebuild the glass and ocean materials with Tools/ue5_scripts/build_water_and_atmosphere.py after shader edits and cook again. The Git checkout alone excludes most Content assets, so preserve the SSD project.

Final local Mac package passed signature verification and all seven automated movement checks. In the default event the ship was under for 2.8 seconds and the roof for 3.4 seconds, then both cleared. The aerial inspection exposed a buried section of the east boulevard. The updated grade restored its connection in the final capture. At 1600 × 900 Balanced with 80 percent scale the preceding revision averaged 51.25 FPS. The final build recorded 19.95 FPS over 238 intervals with another process using over six CPU cores. Repeat in isolation before attributing the difference to geometry. Remaining work includes close-range foam and roof clipping, sparse outer lots, live review of rain direction and mouse navigation.

## Stage 11 breaking front and coastal blocks

The leading rise in Simulation/TheWavesTsunamiMath.cpp now contains a short, steep bore with variable arrival across the waterfront. Its height and derivatives feed surface samples, boat motion and vehicle transport. The rendered mesh adds staggered pitching lips, foam and shallow-water turbulence. The finer foam shader is in Tools/ue5_scripts/build_water_and_atmosphere.py.

Water/HarbourLandscape.cpp registers residential footprints and roof elevations with Water/UrbanBreaker.h at startup. A 32 m spatial index lets concurrent ocean updates query only nearby lots. The local response uses a bounded velocity head, opposing flank jets and reduced elevation behind buildings. It fades when the water overtops them. This is a surface approximation for the incoming +Y wave. Rotated houses use bounding rectangles. Downstream effects do not feed back into vehicle trajectories or conserve displaced volume. Existing coastal towers still use radial obstacles and their own potential flow.

Run the full render command in README_UE5_SETUP.md. Check Saved/RenderLab/full.log for FacadeResponse PASS and the registered footprint count. Full views 18 and 19 observe the same street at 72.6 and 74 seconds. View 20 looks between the office towers at 47 seconds. View 21 looks back across the crest at 81.4 seconds. These are paused inspection poses. The continuous benchmark ends before them.

Stage 11 verification on Mac recorded 517 residential footprints and a passing facade response test. All seven movement checks passed. The default crest covered the ship camera for 3.3 simulation seconds and the rooftop camera for 3.6 seconds. The final Balanced 1600 × 900 run at 80 percent internal scale averaged 52.51 FPS over 629 intervals with a 25.62 ms 95th percentile. A live keyboard run started indoors, triggered the wave, switched through ship and roof, toggled the ship camera, changed speed and preset, and reset. The menu now owns its texture via a strong reference. The packaged regression passed without the previous Slate assertion.

Inspect the remaining rooftop parapet intersection during drainage and the broad foam band on close approach. Next isolate a local patch around the roof and compare drainage at several event heights. Improve remaining bare parcels at the edges of the office precinct without changing the street continuity. Avoid comparing throughput during asset compilation or unrelated CPU-heavy workloads.

## Stage 12 · Technical closeout

Open `/Volumes/SSD-250GB/TheWaves.app`. Build instructions and controls are in README_UE5_SETUP.md. The Mac game and editor targets compiled. The signed game at the volume root passed the three packaged reviews. Raw logs and temporary thumbnails were retired after inspection. The scripts regenerate them.

- Seven floor and movement checks passed. Both ship cameras passed. The default event covered the Ship camera for 3.1 seconds and Rooftop for 3.5 seconds. With a nominal 100 m crest at simulation time 84 s, sampled water reached 104.49 m at Rooftop and 84.74 m at Apartment. Height varies with location and time. The default apartment protection is disabled above 40 m.
- FacadeResponse passed with 684 registered footprints. The 1600 × 900 Balanced pass at 80 percent scale measured 52.01 FPS over 623 intervals, 19.23 ms mean and 26.22 ms p95. Compare only at matching resolution and scale.
- The breaking lip, cargo drift and building response are approximations. Opacity changes absorption colour. The existing premade ship has exposed spars, a deck shelter and bounded drift up to 32 m. The original river centreline remains. Small decorative fittings can still be walked through. The new signs use colour. No crowd simulation was added.
- Saved/RenderLab views 16–17 cover inland streets, 18–19 the breaker, 22 the service room and 23 the print. Saved/Vessel/current shows the berth and rail. Saved/Comparison/Coast includes the title and gameplay.
- Final acceptance only. Check live mouse and menu interaction, slow camera pans across carpet and distant windows, walking into the shelter and the default and 100 m events. Desktop input automation was unavailable on the last run. Single frames cannot confirm temporal stability. Keep one playable app at the volume root.

## Stage 13 · Final presentation and verification

The installed app passed six Slate button actions through Quit to title, seven movement checks and FacadeResponse. The 77 new illuminated shopfronts loaded without missing materials after adding the Materials directory to the cook. The ship and roof cameras were underwater for 3.1 and 3.5 seconds. The 100 m event again overtopped both land viewpoints. The Balanced benchmark at 1600 × 900 and 80 percent scale measured 51.54 FPS across 617 intervals with a 26.19 ms 95th percentile. Stage 12 recorded 52.01 FPS.

The concrete slab used to share Z = 3300 cm with the apartment carpet. It now ends 4 cm lower. At 1920 × 1080 in editor game mode, views 24–27 showed 745729 of 828824 central floor pixels varying by more than eight green levels before the change, two after. At 1600 × 900 packaged the equivalent count was zero of 576288. This checks the fixed camera only. The desktop helper was unavailable, so physical mouse hover, recapture and live look remain manual checks. No crowd simulation or fluid solver replacement was added.

## Mac release 2.0.0

The new Controls page groups movement and wave commands. Both Quit labels are contextual. The settings action resets to the title. The title action exits. Eight simulated Slate clicks and seven movement checks passed. Desktop control was unavailable, so physical cursor and focus changes remain unverified. The tests are reproducible using README_UE5_SETUP.md with the complete local content library.

The render pass recorded 724 wave-interaction footprints, 156 new verge trees and 10 illuminated blades across 77 storefronts. The utility runs use a 16.5 m pole interval before crossing exclusions. The default Ship and Rooftop observer submersions lasted 3.1 and 3.5 seconds. The 1600 × 900 Balanced benchmark at 80 percent scale averaged 51.98 FPS over 622 intervals, with 26.13 ms p95. Visual limits include repeated distant facades and stylised traffic.
