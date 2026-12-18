# M12 High-Fidelity Environment Asset Reconstruction Report

**Milestone:** M12 · High-Fidelity Environment Asset Reconstruction  
**Date:** 18 December 2026  
**Platform:** Apple Silicon M3 Pro (Apple9), macOS, Godot 4.8 stable official (`6b1d9928d`), Forward+ Metal 4.0  
**Pre-M12 Git Baseline:** `220a9f1` (`Fix sky seam/jitter and cut shadow/cubemap overhead for smooth M11.3 pacing`)  
**Integrated M12 Merge Commit:** `85e464f` (local `main`; not pushed to GitHub)

---

## 1. Initial Baseline (Pre-M12)

Before acquiring or integrating any M12 assets, matched 1920 × 1080 Metal 4.0 baselines were captured on `220a9f1` (clean working tree, 148 GiB free disk space, total attributable footprint `2,273,024 KiB` / ~2.17 GiB, `shared_assets/` = `0 KiB`):

- **Apartment High (`apartment-high-1920x1080.Do07mfag`)**: 60.2–74.6 FPS (5-phase mean **64.5 FPS**, p95 15.02–18.18 ms)
- **Rooftop High (`rooftop-high-1920x1080.59QpjTlo`)**: 61.7–75.7 FPS (5-phase mean **71.4 FPS**, p95 14.43–18.38 ms)
- **Ship High (`ship-high-1920x1080.DRBbj04g`)**: 70.1–75.8 FPS (5-phase mean **74.6 FPS**, p95 14.75–16.30 ms)
- **Apartment Ultra (`apartment-ultra-1920x1080.K2kCWugY`)**: 44.2–53.4 FPS (5-phase mean **47.3 FPS**, p95 21.27–25.17 ms)

Pre-M12 audit confirmed that while the Apartment already contained 12 Poly Haven CC0 glTF props (`the_waves/assets/shelter_props/`), all exterior trees/bushes, streetlamps, benches, urban furniture, rooftop equipment/clutter, and the entire ship hull/rigging/deck/cabin fittings remained procedural primitives (`BoxMesh`, `CylinderMesh`, `TorusMesh`, or low-poly `ArrayMesh` tufts).

---

## 2. Reconstruction Strategy

M12 executed in four disciplined stages without altering shared water simulation, wave timing, protection envelopes, or physics navigation:

1. **Stage A (Baseline & Audit):** Locked pre-M12 Git/disk/Metal baselines and produced a 12-category Replacement Coverage Inventory.
2. **Stage B (CC0 1.0 Asset Library Acquisition):** Acquired 111 verified Poly Haven CC0 1.0 assets (93 glTF 2.0 3D models + 18 2K PBR texture sets, ~1.0 GiB total) under `shared_assets/`, validated every `.gltf` and 495 textures in Godot 4.8 with VRAM GPU compression (`compress/mode=2`, mipmaps enabled), and recorded full provenance in `shared_assets/M12_ASSET_CATALOG.json`.
3. **Stage C (Parallel Environment-Wide Reconstruction):** Reconstructed all three perspectives and the surrounding coastal city across three disjoint branches:
   - `m12-city` (`aca4b70`): MultiMesh-instanced real 3D branching CC0 trees/shrubs, CC0 urban furniture & Kowloon rooftop props, and 2K CC0 PBR city/road/facade shaders (`the_waves/city/asset_kit.gd`, `coastal_blockout.gd`, `living_districts.gd`, `city_surface.gdshader`).
   - `m12-apt-roof` (`e3e4aca`): Completed Apartment interior CC0 reconstruction (`studio_geometry.gd`, `studio_surface.gdshader`) and Kowloon Rooftop CC0 equipment/fence/PBR reconstruction (`roof_observation.gd`, `rooftop_concrete.gdshader`).
   - `m12-ship` (`88e6422`): Integrated real CC0 historic sailing ship `ship_pinnace` visual shell + 16 AABB-grounded CC0 maritime props + 2K PBR plank/sail shaders (`ship_geometry.gd`, `ship_timber.gdshader`) decoupled cleanly from walkable deck/stair/cabin physics proxies.
4. **Stage D–F (Integration, QA, Media & Packaging):** Merged all three branches cleanly into `main` (`85e464f`), validated 7/7 headless + Metal suites, captured matched 1080p Low/High/Ultra reviews and a normal-speed ship gameplay video with stereo audio, refreshed all menu thumbnails and README screenshots, and rebuilt & verified `exports/The Waves.app`.

---

## 3. Acquired Asset Collections, Sources & Licences

All 111 newly acquired assets reside under `shared_assets/` and are catalogued in [`shared_assets/M12_ASSET_CATALOG.json`](../../shared_assets/M12_ASSET_CATALOG.json). Every asset is sourced from **[Poly Haven](https://polyhaven.com/)** under the **[CC0 1.0 Universal](https://polyhaven.com/license)** public domain dedication (commercial redistribution permitted, attribution optional, `godot_ready = true`, `unreal_portable = true`, zero temporary `.zip` archives retained).

| Collection | Path | Count | Resolution | Disk Size | Representative Assets |
| --- | --- | ---: | --- | ---: | --- |
| Vegetation | `shared_assets/vegetation/` | 11 glTF | 1K | 472.9 MB | `jacaranda_tree`, `island_tree_01..03`, `fir_sapling`, `pine_sapling_small`, `shrub_01..04`, `fern_02` |
| Urban | `shared_assets/urban/` | 20 glTF | 1K | 79.7 MB | `street_lamp_01..02`, `painted_wooden_bench`, `modular_street_seating`, `concrete_road_barrier` (×2), `metal_trash_can`, `fire_hydrant`, `power_box_01`, `utility_box_01..02`, `korean_public_payphone_01`, `modular_chainlink_fence`, `modular_fire_escape`, `security_camera_01` |
| Vehicles | `shared_assets/vehicles/` | 4 glTF | 1K | 9.8 MB | `covered_car`, `old_tyre`, `rusted_wheel_rim_01..02` |
| Rooftop | `shared_assets/rooftop/` | 21 glTF | 1K–2K | 92.2 MB | `exterior_aircon_unit`, `modular_airduct_rectangular_01`, `modular_airduct_circular_01`, `modular_industrial_pipes_01`, `modular_metal_gutter`, `Barrel_01..02`, `plastic_crate_01/03`, `wooden_crate_01`, `portable_generator`, `garden_hose_wall_mounted_01`, `industrial_caged_sconce`, `flood_lights`, `propane_tank`, `metal_jerrycan`, `korean_fire_extinguisher_01`, `plastic_monobloc_chair_01`, `steel_frame_shelves_01` |
| Maritime | `shared_assets/maritime/` | 19 glTF | 1K–2K | 207.2 MB | `ship_pinnace`, `dutch_ship_medium`, `dutch_ship_large_01`, `cannon_01`, `wine_barrel_01`, `wooden_barrels_01`, `wooden_crate_02`, `treasure_chest`, `Lantern_01`, `wooden_lantern_01`, `vintage_oil_lamp`, `wooden_bucket_01`, `WoodenTable_01`, `WoodenChair_01`, `wooden_stool_01`, `lifebuoy`, `seadogs_compass`, `ocean_buoy`, `wooden_ladder` |
| Interior | `shared_assets/interior/` | 18 glTF | 1K–2K | 74.9 MB | `old_bed_frame`, `vintage_day_bed`, `sofa_02`, `modern_coffee_table_01`, `television_02`, `dining_table`, `dining_chair_02`, `wooden_bookshelf_worn`, `chinese_tea_table`, `tea_set_01`, `vintage_electric_kettle`, `ceiling_fan`, `wall_clock`, `hanging_picture_frame_01`, `ornate_mirror_01`, `vintage_suitcase`, `rubber_boots`, `pachira_aquatica_01` |
| 2K PBR Materials | `shared_assets/materials/` | 18 sets | 2K | 187.5 MB | `asphalt_04`, `road_damaged`, `concrete_pavement_02`, `concrete_pavers_02`, `concrete_wall_006`, `damaged_plaster`, `concrete_tile_facade`, `brick_wall_02`, `red_brick_plaster_patch_02`, `rusty_corrugated_iron`, `corrugated_iron_02`, `rusty_metal_sheet`, `dark_wooden_planks`, `brown_planks_07`, `hessian_230`, `bitumen`, `concrete_floor_damaged_01`, `fabric_pattern_05` |
| **Total** | **`shared_assets/`** | **111** | **1K–2K** | **1,124.3 MB** | **93 glTF scenes + 495 VRAM-compressed textures** |

---

## 4. Replacement Coverage Register

| Category | M12 Reconstruction Outcome | Status |
| --- | --- | --- |
| Buildings | Upgraded all HK/SG towers, Kowloon tenements, shophouses, and coastal blocks with 2K CC0 PBR materials (`concrete_tile_facade`, `concrete_wall_006`, `damaged_plaster`, `brick_wall_02`, `rusty_corrugated_iron`) plus instanced CC0 `modular_fire_escape`, `security_camera_01`, and Kowloon rooftop AC/barrels/crates/ducts; architectural massing remains parametric for sightline & blackout control. | Visually validated |
| Trees | 100% replaced procedural sphere-blob trees (`make_foliage_mesh` + `CylinderMesh`) across all parks, boulevards, `RESIDENTIAL_GREENS`, waterfront, and curving riverbanks with MultiMesh-instanced CC0 branching trees (`island_tree_01..03`, `jacaranda_tree`, `fir_sapling`) with wind-sway foliage shader. | Visually validated |
| Bushes | 100% replaced procedural `canopy` bush blobs with MultiMesh-instanced CC0 `shrub_01..04` and `fern_02`. | Visually validated |
| Ground / Roads | Upgraded `city_surface.gdshader` to sample 2K CC0 PBR `asphalt_04` + `road_damaged` secondary wear blend on wet roads/highways, `concrete_pavement_02` on sidewalks/promenades, and `concrete_wall_006` on riverbanks. | Visually validated |
| Bridges | Applied 2K CC0 PBR `asphalt_04` and `concrete_wall_006` to both river crossings (cable-stayed at `z = -515`, tied-arch at `z = -438`) plus CC0 `street_lamp_01` deck lighting; structural spans remain parametric to fit exact curved river width. | Visually validated |
| Vehicles | Added MultiMesh CC0 `covered_car`, `old_tyre`, and `rusted_wheel_rim_01` in urban side alleys/parking bays. Live moving MultiMesh sedans/vans/double-decker buses retain custom multi-material prism meshes because no realistic open-body CC0 car/van/bus glTF exists on Poly Haven. | Exception documented |
| Streetlights | Replaced procedural 4-box streetlamps across avenues, parks, bridges, and mooring quay with MultiMesh-instanced CC0 `street_lamp_01` and `street_lamp_02`. | Visually validated |
| Street furniture | Replaced procedural park/bus-stop benches, barriers, and sidewalk props with MultiMesh-instanced CC0 `painted_wooden_bench`, `modular_street_seating`, `concrete_road_barrier` (×2), `metal_trash_can`, `fire_hydrant`, `power_box_01`, `utility_box_01`, and `korean_public_payphone_01`. | Visually validated |
| Apartment furniture / bed / TV / curtains | Added 12 additional CC0 glTF models (`old_bed_frame`, `television_02`, `modern_coffee_table_01`, `tea_set_01`, `vintage_electric_kettle`, `wall_clock`, `ornate_mirror_01`, `hanging_picture_frame_01`, `wooden_bookshelf_worn`, `vintage_suitcase`, `rubber_boots`, `pachira_aquatica_01`) + 2K `fabric_pattern_05` duvet alongside the 12 existing `shelter_props/` models. Structural walls/mullions/curtains remain custom to preserve exact 29.9% glass coverage and dry-room collision. | Visually validated |
| Rooftop equipment / tank / shed / fence | Replaced procedural AC chillers, ducts, pipes, gutter, bulkhead light, crates, barrels, hose, chair, shelves, and wire fence with 18+ CC0 glTF models (`exterior_aircon_unit`, `modular_airduct_*`, `modular_industrial_pipes_01`, `modular_metal_gutter`, `industrial_caged_sconce`, `Barrel_01..02`, `plastic_crate_01/03`, `wooden_crate_01`, `portable_generator`, `garden_hose_wall_mounted_01`, `flood_lights`, `propane_tank`, `metal_jerrycan`, `korean_fire_extinguisher_01`, `plastic_monobloc_chair_01`, `steel_frame_shelves_01`, `modular_chainlink_fence`) + 2K `concrete_floor_damaged_01`, `bitumen`, `rusty_corrugated_iron`, and `rusty_metal_sheet` PBR. Iconic teal water tank and guarded red access ladder preserved. | Visually validated |
| Ship hull / deck / masts / sails / fittings | Replaced procedural hull/masts/rigging/sails with real CC0 `ship_pinnace` glTF (1.65× scale, oriented -Z bow) decoupled cleanly from smooth walkable main/forecastle/quarterdeck/cabin physics proxies; replaced all 16 deck & cabin fittings with CC0 glTFs (`cannon_01`, `wine_barrel_01`, `wooden_barrels_01`, `wooden_crate_02`, `treasure_chest`, `Lantern_01`, `wooden_lantern_01`, `vintage_oil_lamp`, `wooden_bucket_01`, `WoodenTable_01`, `WoodenChair_01`, `wooden_stool_01`, `lifebuoy`, `seadogs_compass`, `ocean_buoy`, `wooden_ladder`) + 2K `brown_planks_07`, `dark_wooden_planks`, and `hessian_230`. | Visually validated |
| Riverfront infrastructure | Upgraded mooring quay and riverbanks with 2K CC0 PBR concrete/paving, CC0 `street_lamp_01`, `old_tyre` quay fenders, and `ocean_buoy` river markers alongside weathered quay pilings. | Visually validated |

---

## 5. Perspective & City Composition Changes

- **The Apartment (Level 11):** Now fully furnished with 24 verified CC0 glTF models (`shelter_props/` + `shared_assets/interior/`), real metal bed frame with 2K `fabric_pattern_05` draped duvet, CRT/flat-style TV (`television_02`), coffee table with tea service, worn wooden bookshelf, ornate mirror, wall clock, suitcase, and rain boots, looking out over real branching 3D boulevard trees, wet 2K PBR roads, and 2K PBR HK/SG towers.
- **The Rooftop (Kowloon Deck, `y = 33.89 m`):** Deck concrete upgraded to 2K `concrete_floor_damaged_01` + `bitumen` with energy-clamped `light()` (zero grazing white glare); perimeter fitted with real CC0 chain-link fencing (central ocean sightline and dark-red ladder/`LadderGuard` completely open), CC0 HVAC units/ducts/pipes/gutter, caged amber sconce, blue/red barrels, plastic/wood crates, monobloc chair, coiled hose, and surrounding 2K damaged-plaster/brick Kowloon tenements topped with instanced CC0 AC units and barrels.
- **The Ship (Moored Tall Sailing Ship):** Now rendered with the real CC0 `ship_pinnace` curved wooden hull, ornate rails, iron-banded masts, standing rigging, and weathered canvas sails, dressed with 16 real CC0 maritime fittings (cannons with cannonballs, WIC crates, barrels, lanterns, lifebuoys, captain's cabin table/chair/chest/compass) over 2K fore-to-aft deck planks, while retaining full multi-level walkability, enterable captain's cabin, buoyancy, and broadside river wave response.

---

## 6. Simulation Compatibility & Test Results (7/7 PASS)

All seven headless and Forward+ Metal regression suites passed 100% on the merged `main` (`85e464f`):

| Suite | Headless | Forward+ Metal 4.0 | Key Verified Invariants |
| --- | --- | --- | --- |
| `tools/test_foundation.sh --graphical` | PASS | PASS | First-person look/walk, parapet collision, reset |
| `tools/test_ocean.sh --graphical` | PASS | PASS | Deterministic wave sampling, CPU/GPU parity, pause/resume |
| `tools/test_tsunami.sh --graphical` | PASS | PASS | Travelling C1 profile, crest/surge/recession, reset |
| `tools/test_apartment.sh --graphical` | PASS | PASS | Dry-room exclusion, 29.9% sustained glass coverage, Metal carpet readbacks |
| `tools/test_rooftop.sh --graphical` | PASS | PASS | `y = 33.89 m` deck, `LadderGuard` raycast, crest submersion & GPU wave samples |
| `tools/test_ship.sh --graphical` | PASS | PASS | Multi-level + cabin walkability, single platform carry, Metal foredeck protection |
| `tools/test_unified.sh --graphical` | PASS | PASS | Title/pause/settings/cinematic, 24 h time-of-day, 4 weather modes, siren toggle, persistence |

---

## 7. Performance Results (Before vs. After M12)

Measured on Apple M3 Pro (Apple9), macOS, Godot 4.8 Forward+ Metal 4.0, VSync 1, 1920 × 1080 window:

| Perspective / Preset | Pre-M12 Mean FPS (Range) | Post-M12 Mean FPS (Range) | Post-M12 p50 ms | Post-M12 p95 ms | Post-M12 GPU p50 ms | Output Folder |
| --- | --- | --- | --- | --- | --- | --- |
| `apartment` **Low** (0.70×) | — | **75.6 FPS** (75.6–75.6) | 13.29–13.32 | 14.23–15.08 | 9.50–10.33 | `reports-local/visual-review/apartment-low-1920x1080.iUr6MAO5` |
| `apartment` **High** (1.00×) | 64.5 FPS (60.2–74.6) | **50.4 FPS** (48.6–52.5) | 19.25–20.71 | 21.16–23.02 | 19.06–20.50 | `reports-local/visual-review/apartment-high-1920x1080.gWAJ1yLj` |
| `rooftop` **High** (1.00×) | 71.4 FPS (61.7–75.7) | **46.4 FPS** (40.8–51.1) | 19.82–24.85 | 21.80–27.25 | 19.66–24.62 | `reports-local/visual-review/rooftop-high-1920x1080.AG6ng02s` |
| `ship` **High** (1.00×) | 74.6 FPS (70.1–75.8) | **73.7 FPS** (65.9–75.7) | 13.27–15.25 | 15.05–17.16 | 10.83–15.03 | `reports-local/visual-review/ship-high-1920x1080.2oJ3hZ9l` |
| `apartment` **Ultra** (1.00×) | 47.3 FPS (44.2–53.4) | **37.9 FPS** (36.2–40.2) | 25.10–28.09 | 27.89–31.12 | 25.00–27.74 | `reports-local/visual-review/apartment-ultra-1920x1080.LrSRDSOs` |

- **Low (Performance)** locks solidly to the 75 Hz display cap (**75.6 FPS**, GPU ~10 ms).
- **Ship High** matches the pre-M12 baseline (**73.7 FPS** mean, 75.7 FPS peak) despite integrating the full `ship_pinnace` glTF and 16 maritime props.
- **Apartment High** (~50.4 FPS) and **Rooftop High** (~46.4 FPS) reflect the expected GPU vertex/fragment cost of instancing real branching 3D CC0 trees, shrubs, urban props, and 2K PBR city textures across the full skyline, remaining smooth and playable above 40–52 FPS at native 1080p.

---

## 8. Gameplay Video & Standalone App Verification

- **Representative Gameplay Video (1× normal speed with stereo audio):**
  - Path: `reports-local/visual-review/ship-high-1920x1080.2oJ3hZ9l/phase-clips.avi`
  - Verified with `ffprobe`: 1280 × 720 MJPEG video (628 frames @ 30 FPS, 20.93 s) + 48 kHz stereo `pcm_s16le` game audio, 55.4 MB.
- **Standalone macOS App (`exports/The Waves.app`):**
  - Rebuilt via `./tools/export_macos.sh --replace` (~2.35 GiB / `2,466,436 KiB` including all 111 VRAM-compressed CC0 assets).
  - Strict signature verification: `codesign --verify --deep --strict "exports/The Waves.app"` -> **PASS**.
  - Live Metal 4.0 launch (`--quit-after 10 --resolution 1280x720`) -> **PASS**.
- **Menu Thumbnails & README Showcase:**
  - Refreshed `the_waves/ui/previews/{title-coast,apartment,rooftop,ship}.jpg` and `docs/screenshots/{01-apartment-interior,02-apartment-approach-dusk,03-apartment-crest,04-rooftop-kowloon,05-rooftop-clear-noon,06-tall-ship}.jpg` from live M12 Metal renders.

---

## 9. Storage Consumption

Measured via `./tools/disk_usage.sh` after full import and macOS app rebuild (zero `.zip` archives remaining in `shared_assets/`):

| Component | Size (KiB) | Approx. GiB |
| --- | ---: | ---: |
| `the_waves/assets` (existing audio/PBR/shelter_props) | 219,836 | 0.21 |
| `shared_assets/` (111 M12 CC0 models & 2K PBR sets) | 1,081,116 | 1.03 |
| `.godot/` (Godot VRAM import cache) | 2,403,424 | 2.29 |
| `exports/The Waves.app` (standalone arm64 bundle) | 2,466,436 | 2.35 |
| `.git/` (repository history) | 1,013,772 | 0.97 |
| `.local/` (pinned Godot 4.8 + macOS template) | 248,940 | 0.24 |
| `reports-local/` (visual review evidence & handover ZIP) | 498,924 | 0.48 |
| **Checkout total** | **7,938,128** | **7.57 GiB** |
| External runtime data (`app_userdata/The Waves`) | 77,660 | 0.07 |
| **Total attributable footprint** | **8,015,788** | **7.64 GiB** |

Total attributable footprint is **7.64 GiB**, comfortably within the authorised **30 GB** active-project budget (25.5% utilised).

---

## 10. Remaining Visual Limitations & User Review Requirements

- **Remaining visual limitations:**
  - Moving arterial traffic vehicles (sedans, vans, double-decker buses) still use sculpted procedural multi-material meshes due to the absence of realistic open-body CC0 vehicle glTFs on Poly Haven (parked `covered_car` and wheels/tyres are CC0 glTF).
  - Building structural shells and river bridge spans remain parametric so window-light hashing, rolling coastal power outages, sightline corridors, and exact river-width crossings remain deterministic, though all surfaces now carry 2K CC0 PBR textures and instanced CC0 exterior/rooftop details.
  - Apartment/Rooftop High FPS sits at 46–52 FPS (vs. 65–71 FPS pre-M12) due to dense real 3D foliage geometry; further LOD distance tuning can reclaim 60+ FPS if desired.
- **User review & commit status:**
  - Subjective playtest feel (first-person walking across the `ship_pinnace` decks/cabin, inspecting Apartment/Rooftop CC0 props, and subjective audio balance) awaits Paul's manual review.
  - All M12 changes are committed **locally on `main` only** and have **NOT** been pushed to GitHub pending Paul's review and explicit push authorisation.
