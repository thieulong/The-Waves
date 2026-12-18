# M13 · Next-Generation GPU Water & Wave Realism Report

**Milestone**: M13 (M13.1 GPU Compute FFT Ocean + Foam Advection, M13.2 Volumetric Beer-Lambert Optics, Run-Up & Contact Polish)  
**Engine & Hardware**: Godot 4.8.stable (`6b1d9928d`), Forward+ Metal 4.0, Apple M3 Pro (`Apple9`), macOS arm64  
**Status**: Complete, integrated on local `main`, 7/7 graphical Metal suites + M13 GPU compute smoke verified, `exports/The Waves.app` rebuilt and strictly codesign-verified (**not pushed** pending owner review).

---

## 1. Architecture & Implemented Systems

M13 upgrades the water surface, foam persistence, wave-structure interaction, and close-up spray/glass/deck contact across three disjoint slices integrated cleanly into the single shared world (`OceanState` + `TsunamiEvent`):

### M13.1 · GPU Compute FFT Ocean Simulation & Persistent Foam Advection (`0563d5b`)
- **`FFTOceanCompute`** (`the_waves/water/fft_ocean_compute.gd`) + 4 GLSL compute shaders (`the_waves/shaders/compute/fft_ocean_{init,step,ifft,pack}.glsl`):
  - 256×256 directional JONSWAP spectrum responding dynamically to `OceanState.wind`, `OceanState.swell`, and `OceanState.weather_mode` (`CLEAR` `rms_dy=0.2620 m` → `WINDY` `0.6744 m` → `SEVERE` `0.8634 m`).
  - Time-evolving Hermitian spectra + shared-memory 256-point Stockham auto-sort radix-2 2D IFFT + displacement/normal/Jacobian whitecap packing into zero-copy `Texture2DRD` (`RGBA16F`) directly on Godot's main `RenderingDevice`.
  - Graceful `--headless` fallback (`available == false`) and deterministic `reset()` (diff `< 0.001`).
- **`FoamAdvectionCompute`** (`the_waves/water/foam_advection_compute.gd`) + `the_waves/shaders/compute/foam_advection.glsl`:
  - 512×512 ping-pong `RGBA16F` semi-Lagrangian advection with curl swirl, diffusion, and exponential decay over world bounds `(-1100, -1200, 1/1800, 1/1800)`.
  - Injects persistent foam along the `OceanState.tsunami` breaking front (R), flooded `city_proximity` building collision turbulence (G), and moving/impacted ship hull wake (B).
  - Freezes cleanly when `paused == true` (`diff == 0.0`), stays bounded at `8×` playback speed, and clears to `0.0` on `reset()`.
- **Combined GPU Compute Dispatch Timing** (`tests/m13_water_compute_smoke.gd`, 60 frames on Apple M3 Pro Metal 4.0): **0.103 ms/frame** (well under the 1.5 ms target).

### M13.2 Core · Volumetric Beer-Lambert Optics, Local Run-Up & Live Compute Binding (`f8d7e81` + QA integration fix)
- **`the_waves/water/ocean_surface.gd`**:
  - Dynamically binds `FFTOceanCompute` (`fft_disp_tex`, `fft_norm_tex`, `fft_enabled = 1.0`) and `FoamAdvectionCompute` (`advected_foam_tex`, `foam_world_bounds`, `advected_foam_enabled = 1.0`), automatically re-configuring with `city_proximity_image` inside `configure_city(...)`, resetting on `sim_time`/event reset, and freeing GPU resources in `_exit_tree()`.
  - QA integration fix verified during Step 2: passed scalar `clampf(maxf(vi.x, vi.y), 0.0, 1.0)` for `vessel_impact: float` and `Vector3(INF, INF, INF)` when `vc.w <= 0.0` so no phantom ship wake is injected at `(0, 0)` in apartment/rooftop/ocean views.
- **`the_waves/shaders/ocean_surface.gdshader`**:
  - Multi-cascade FFT 3D displacement, sharp normals, and Jacobian whitecap folding (`116 m` macro + `29 m` detail rotated 37°), smoothly masked near protected room/roof/hull envelopes and 100% disabled in `diagnostic_height || diagnostic_flow` modes so authoritative CPU/GPU sampler parity is untouched.
  - Persistent GPU-advected foam, turbulence, and building/ship wake sampling blended with fine domain-warped sea-foam lace.
  - Volumetric Beer-Lambert RGB depth absorption (`exp(-water_depth * absorption_coeff)`), turbidity and urban sediment in-scattering (deep offshore navy-teal → murky silty grey-emerald over flooded streets/river), crisp Schlick Fresnel reflections, and Beer-Lambert backlit emerald-teal subsurface crest translucency.
  - Local building wall (`+1.8–4.5 m`) and ship lateral hull (`+1.8–2.5 m`) run-up displacement outside protected interior/foredeck masks with boiling aerated whitewater collars.
- **`the_waves/shaders/breaking_lip.gdshader`**:
  - Upgraded overhanging breaking-crest ribbon with Beer-Lambert optical path crest translucency, anisotropic aerated foam webbing, wet shoulder specular glint, and dark hollow barrel underside while preserving western river corridor fade and all dry exclusions.

### M13.2 Contact Polish · Breaking Spray Curtains, Submerged Glass & Ship Deck Wash (`4be9280`)
- **`the_waves/water/impact_droplets.gd` & `the_waves/shaders/impact_droplets.gdshader`**:
  - Multi-layer breaking spray curtains (base boiling mist, wind-sheared curtain, high backlit spindrift veil), coastal tower impact plumes + lateral street-mouth wrap billows, soft multi-octave FBM noise alpha, `hint_depth_texture` soft intersection edges, and 100% `sim_time` determinism.
- **`the_waves/shaders/apartment_glass.gdshader` & `the_waves/apartment/glass_interaction.gd`**:
  - Beer-Lambert murky urban floodwater optics, high-shear aerated foam ribbons, 3-scale swirling rising micro-bubbles driven by `flow_speed`, and a thick 3-layer churning waterline meniscus (dark TIR underside lip, boiling foam collar, luminous surface-tension crest) while preserving dry raindrop refraction, dry-interior protection, and exact `29.9%` sustained glass coverage calibration.
- **`the_waves/shaders/ship_film.gdshader`**:
  - Domain-warped ridged aerated foam ribbons, churning broadside lateral surge streaks, lacy leading-edge whitewater lip, murky Beer-Lambert river-bore water pockets, and analytical ripple normal perturbation with crisp wet clearcoat sheen over the 2K oak planks.

---

## 2. Verification & Regression Test Results

All checks ran on Godot 4.8.stable (`6b1d9928d`) with Forward+ Metal 4.0 on Apple M3 Pro (`Apple9`), zero script/shader/Metal validation errors:

| Suite / Check | Mode | Result | Key Metrics |
| --- | --- | --- | --- |
| `--headless --import` | Headless | **PASS** | 5 GLSL compute shaders + 9 refreshed textures imported cleanly (0 errors) |
| `tests/m13_water_compute_smoke.gd` | Headless + Metal 4.0 | **PASS** | Headless fallback clean; Metal FFT+Foam dispatch **0.103 ms/frame**; `rms_dy=0.6744 m`, `max_nlen_err=0.0005` |
| Integrated `ocean_surface.gd` bind check | Metal 4.0 | **PASS** | `fft_enabled=1.0`, `advected_foam_enabled=1.0`, live `Texture2DRD` RIDs valid, 0 NaN/black pixels |
| `./tools/test_foundation.sh --graphical` | Headless + Metal 4.0 | **PASS** | All input, collision, HUD, reset assertions pass |
| `./tools/test_ocean.sh --graphical` | Headless + Metal 4.0 | **PASS** | GPU 8-bit probe max abs error: elevation `0.01207 m`, gradients `0.00300` |
| `./tools/test_tsunami.sh --graphical` | Headless + Metal 4.0 | **PASS** | Rendered height parity: CPU `19.0356 m` vs GPU `19.0355 m`; CPU `19.5619 m` vs GPU `19.5599 m` |
| `./tools/test_apartment.sh --graphical` | Headless + Metal 4.0 | **PASS** | Sustained mean glass coverage **29.9%** (range 12.4–50.8%, peak 1.000); interior stays dry |
| `./tools/test_rooftop.sh --graphical` | Headless + Metal 4.0 | **PASS** | Deck GPU sample `40.73 m` vs `40.73 m`; roof edge `39.98 m` vs `39.98 m` |
| `./tools/test_ship.sh --graphical` | Headless + Metal 4.0 | **PASS** | Protected foredeck, single-platform carry, 8× playback & curved channel parity pass |
| `./tools/test_unified.sh --graphical` | Headless + Metal 4.0 | **PASS** | Menu, 3-perspective switching, settings persistence, time/weather/siren, reset pass |
| `exports/The Waves.app` (`export_macos.sh --replace`) | Apple Silicon arm64 | **PASS** | `codesign --verify --deep --strict` PASS; 10 s Metal 4.0 launch (`1280×720`) PASS |

---

## 3. Matched 1920 × 1080 Metal Performance (M12 vs M13)

Measured via `./tools/visual_review.sh` on Apple M3 Pro (Forward+ Metal 4.0, VSync mode 1, uncontended sequential runs):

| Location & Preset | M12 Baseline (Avg FPS) | M13 Min FPS | M13 Avg FPS | M13 Max FPS | M13 p50 / p95 (ms) | M13 GPU p50 (ms) | Δ Avg vs M12 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Apartment · Low** (`0.70×`) | 75.6 | 75.6 | **75.6** | 75.6 | 13.31–13.34 / 14.21–14.39 | 10.10–11.25 | `0.0` |
| **Apartment · High** (`1.00×`) | 50.4 (48.6–52.5) | 44.0 | **46.2** | 49.5 | 20.35–23.09 / 21.97–25.16 | 19.85–22.33 | `-4.2` |
| **Apartment · Ultra** (`1.00×`) | 37.9 (36.2–40.2) | 33.2 | **35.2** | 38.8 | 26.14–30.58 / 28.20–33.79 | 25.60–30.14 | `-2.7` |
| **Rooftop · High** (`1.00×`) | 46.4 (40.8–51.1) | 36.3 | **43.0** | 48.3 | 20.82–27.93 / 22.41–30.34 | 20.30–27.28 | `-3.4` |
| **Ship · High** (`1.00×`) | 73.7 (65.9–75.7) | 62.4 | **71.4** | 75.6 | 13.34–15.99 / 14.42–17.68 | 11.18–15.52 | `-2.3` |

### Per-Phase Breakdown (1920 × 1080 Metal)
- **Apartment High** (`reports-local/visual-review/apartment-high-1920x1080.vsxDexwN`): `01-ordinary` 49.5, `02-approach` 49.1, `03-crest` 44.3, `04-surge` 44.1, `05-recession` 44.0 FPS.
- **Apartment Ultra** (`reports-local/visual-review/apartment-ultra-1920x1080.ZWbSt2AI`): `01-ordinary` 38.8, `02-approach` 37.3, `03-crest` 33.2, `04-surge` 33.2, `05-recession` 33.4 FPS.
- **Rooftop High** (`reports-local/visual-review/rooftop-high-1920x1080.RaYywUP8`): `01-ordinary` 44.1, `02-approach` 44.2, `03-crest` 36.3, `04-surge` 41.9, `05-recession` 48.3 FPS.
- **Ship High** (`reports-local/visual-review/ship-high-1920x1080.6IeAqDWt`): `01-ordinary` 74.9, `02-approach` 62.4, `03-crest` 70.1, `04-surge` 75.6, `05-recession` 73.8 FPS.

---

## 4. Visual Inspection, Media & Storage

- **Visually inspected renders** (`01-ordinary`, `02-approach`, `03-crest`, `04-surge` across `apartment-high`, `rooftop-high`, and `ship-high`): Verified cohesive integration of multi-cascade FFT waves, persistent advected foam, Beer-Lambert depth absorption and backlit emerald-teal crest translucency, building/hull run-up collars, multi-layer spray curtains, submerged glass micro-bubbles and 3-layer meniscus, and turbulent ship deck wash over 2K oak planks. Zero NaN pixels, black patches, UV seams, or dry-envelope clipping defects observed.
- **1× Gameplay Video + Stereo Audio**: `reports-local/visual-review/ship-high-1920x1080.6IeAqDWt/phase-clips.avi` (628 frames @ 30 FPS, 20.93 s, average CPU 0.82 ms/frame, GPU 13.47 ms/frame).
- **Refreshed Tracked Media**:
  - Menu thumbnails: `the_waves/ui/previews/{title-coast,apartment,rooftop,ship}.jpg`
  - Showcase screenshots: `docs/screenshots/{01-apartment-interior,02-apartment-approach-dusk,03-apartment-crest,04-rooftop-kowloon,06-tall-ship}.jpg`
- **Disk Usage** (`./tools/disk_usage.sh`):
  - Checkout total: `8,041,040 KiB` (~7.67 GiB)
  - Total attributable footprint (including external runtime data): **`8,124,648 KiB` (~7.75 GiB)** — well within the 30 GB active-project budget.
  - Exported bundle (`exports/The Waves.app`): `2,466,820 KiB` (~2.35 GiB).

---

## 5. Remaining Limits & Notes

- **Fragment shading cost on dense city views**: While GPU compute dispatch adds only `0.103 ms/frame`, the combined M13 fragment optics (multi-cascade FFT normals + advected foam + Beer-Lambert refraction + run-up + multi-layer spray) add ~2–4 FPS overhead on High/Ultra in dense Apartment/Rooftop city views (`44.0–49.5 FPS` Apartment High, `36.3–48.3 FPS` Rooftop High) while Low stays locked at `75.6 FPS` and Ship High averages `71.4 FPS`. Future optimisation can gate secondary FFT detail cascades or foam lace octaves by distance/quality tier if 60 FPS High is targeted across all city views.
- **Analytical tsunami envelope preserved**: By design, `OceanState` / `TsunamiEvent` remains the authoritative height/velocity source for deterministic physics, buoyancy, and protected dry zones; FFT displacement and local run-up operate as bounded visual layers masked outside protected interiors and disabled in diagnostic probes.
- **Human playtest & subjective audio**: Automated graphical validation and Movie Maker capture passed; direct physical playtest and subjective listening balance remain with Paul.
