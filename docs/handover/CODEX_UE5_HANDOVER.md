# The Waves (UE 5.9) — Codex Technical Handover & Limitations

**Project**: The Waves (Unreal Engine 5.9.0 Port — Milestone M14.3 Complete)  
**Target Platform**: Apple Silicon (macOS, Metal SM6, Lumen + Nanite + TSR)  
**UE5 Project Root**: `/Volumes/SSD-250GB/The-Waves-UE5`  
**Unreal Engine 5.9 Install**: `/Volumes/SSD-250GB/UnrealEngine/UE_5.9`  
**Shared / Local DDC**: `/Volumes/SSD-250GB/UnrealDDC`  
**Standalone Packaged Build**: `/Volumes/SSD-250GB/The-Waves-UE5/Builds/Mac/TheWaves.app` (`1.4 GB`, Development, `METAL_SM6`)  
**Sibling Godot Reference Repo**: `/Users/thieulong/Personal/The-Waves`

---

## 1. Environment Variables (CRITICAL — Always Export First)

To keep the internal Mac SSD clean and reuse the warm Derived Data Cache on the external SSD, **always export these two environment variables** before invoking `Build.sh`, `UnrealEditor-Cmd`, or `RunUAT.sh`:

```bash
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC
```

---

## 2. Complete UE 5.9 Project Map

### C++ Runtime & Editor Module (`Source/TheWaves/`)
| Path | Responsibility |
|---|---|
| `Source/TheWaves/TheWaves.Build.cs`, `TheWaves.h/.cpp` | Module dependencies (`ProceduralMeshComponent`, `Slate`, `SlateCore`, `InputCore`, `UMG`, `RenderCore`, `RHI`, etc.). |
| `Source/TheWaves/Simulation/TheWavesTsunamiMath.h/.cpp` | Canonical C++ port of Godot's analytical tsunami wave math (recession, bore arrival, crest elevation, surge decay, shared world coordinates). |
| `Source/TheWaves/Simulation/TheWavesSimulationSubsystem.h/.cpp` | `UWorldSubsystem` owning the single shared simulation clock (`sim_time`), pause/timescale, weather (`Clear`/`Windy`/`Rainy`/`Severe`), time-of-day, scalability tier, and perspective state (`Apartment` / `Rooftop` / `Ship`). |
| `Source/TheWaves/Water/TheWavesOceanActor.h/.cpp` | Dynamic front-following `144×192` `UProceduralMeshComponent` ocean surface (45% of Y-rows dynamically clustered at `1.8–3.0 m` around `CrestFrontYM`), `C2`-continuous asymmetrical breaking wave profile, dry Apartment interior cutout, 128-card `BreakingSprayInstances` ISM plumes, and dynamic `MPC_TheWavesWater.Wetness` driver. |
| `Source/TheWaves/Water/TheWavesWeatherActor.h/.cpp` | Drives directional sun/moon, skylight, exponential height fog, volumetric clouds, rain sheet cards, and dry-to-wet `MPC_TheWavesWater.Wetness` response. |
| `Source/TheWaves/Ship/TheWavesTallShipActor.h/.cpp` | Walkable Tall Ship (`ship_pinnace`) berthed in the curved river bend (`(-396m, -624m)`). 4-point damped C++ buoyancy (heave/pitch/roll), mooring spring constraints, `WalkableDeckCollider` (`Local Z = 0`), `GetDeckSpawnTransformUE()`, and per-frame delta transform (`ComputeCarriedWorldDelta`, `LastFrameDeltaYawDeg`). |
| `Source/TheWaves/Player/TheWavesCharacter.h/.cpp` | First-person character (`88 cm` capsule half-height, `FirstPersonCamera` at `+78 cm` → `168 cm` human eye height), free WASD + mouse look + jump across all 3 perspectives, `MoveToPerspective()`, unambiguous ship deck carry without `TeleportPhysics` lock, and `VerifyMovementCheck()`. |
| `Source/TheWaves/Player/TheWavesPlayerController.h/.cpp`, `TheWavesGameMode.h/.cpp` | Input routing (`1/2/3` perspectives, `T` trigger tsunami, `Space` pause, `R` reset, `Esc`/`Tab` Slate menu, weather/time-of-day shortcuts). |
| `Source/TheWaves/Traffic/TheWavesTrafficManager.h/.cpp` | 4-lane coastal avenue ISM traffic (`SedanISM`, `SuvISM`, `VanISM`) with explicit ISM-safe material binding (`EnsureVehicleMaterials()`), flood halting, and surge sweeping/floating physics. |
| `Source/TheWaves/UI/STheWavesMenuWidget.h/.cpp`, `TheWavesHUD.h/.cpp` | Native Slate interactive menu & HUD overlay (perspective switcher, trigger/pause/reset, time-of-day, weather, graphics scalability). |

### Headless Python Asset, Shader & World Builders (`Tools/`)
| Script | Purpose |
|---|---|
| `Tools/arch_gen/generate_arch_meshes.py` | Procedural `.glb` architectural building & vehicle mesh generator. |
| `Tools/ue5_scripts/import_assets.py` | Imports textures (84), creates PBR master & instanced materials (54, including `UseSolidColor`, `MPC_TheWavesWater.Wetness`, ISM-compatible glossy car paints, neon signs, skyscraper facades), and imports 10 arch + 3 vehicle + 485 CC0 Poly Haven meshes. |
| `Tools/ue5_scripts/build_water_and_atmosphere.py` | Builds & compiles `MPC_TheWavesWater`, `M_TheWaves_Ocean` (4-cascade GPU WPO Gerstner swells, dark storm-ocean troughs, backlit emerald-teal curl SSS, crest-restricted lacy whitewater foam), `M_TheWaves_BreakingSpray`, `M_TheWaves_ApartmentGlass`, `M_TheWaves_ShipDeckWash`, and `M_TheWaves_RainSheet` on Metal SM6. |
| `Tools/ue5_scripts/build_world.py` | Assembles `/Game/Maps/TheWaves_Main` deterministically: clean modern Apartment (exact grounded layout, zero clipping), Kowloon Rooftop (real-world cm props + 240 cm perimeter containment), Tall Ship open dark-oak deck (`NoCollision` hull parts + perimeter railing colliders), GTA-5-style coastal skyline with ~50 neon signs, 32 urban trees (`7.5–11.8 m`), and coastal highway. |
| `Tools/ue5_scripts/capture_review.py` | Fast synchronous 8-view `1920×1080` Metal SM6 `SceneCapture2D` QA script saving to `Saved/ReviewCaptures/`. |

### Config (`Config/`)
- `DefaultEngine.ini`, `DefaultGame.ini`, `DefaultInput.ini`, `DefaultScalability.ini` — Configures Metal SM6, Lumen, Nanite, TSR, default map `/Game/Maps/TheWaves_Main`, and Low/High/Ultra scalability tiers.

---

## 3. Exact CLI Commands

> **Important**: Never run two `UnrealEditor-Cmd` instances concurrently against the same `.uproject` (SQLite/DDC & asset lock contention). Run them sequentially.

### 1. Compile C++ Editor Target
```bash
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC

/Volumes/SSD-250GB/UnrealEngine/UE_5.9/Engine/Build/BatchFiles/Mac/Build.sh \
  TheWavesEditor Mac Development \
  -Project=/Volumes/SSD-250GB/The-Waves-UE5/TheWaves.uproject \
  -WaitMutex -FromMsBuild
```

### 2. Rebuild Water/Atmosphere Materials, Import Assets & Rebuild World
```bash
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC
UE_CMD=/Volumes/SSD-250GB/UnrealEngine/UE_5.9/Engine/Binaries/Mac/UnrealEditor-Cmd
UPROJ=/Volumes/SSD-250GB/The-Waves-UE5/TheWaves.uproject

# Step A: Ocean, Spray, Glass, Rain materials & MPC_TheWavesWater
"$UE_CMD" "$UPROJ" -ExecutePythonScript=/Volumes/SSD-250GB/The-Waves-UE5/Tools/ue5_scripts/build_water_and_atmosphere.py -stdout -unattended -nop4 -nosplash -NoSound

# Step B: Import textures, PBR/car/neon materials & CC0/arch/vehicle meshes
"$UE_CMD" "$UPROJ" -ExecutePythonScript=/Volumes/SSD-250GB/The-Waves-UE5/Tools/ue5_scripts/import_assets.py -stdout -unattended -nop4 -nosplash -NoSound

# Step C: Rebuild & save /Game/Maps/TheWaves_Main
"$UE_CMD" "$UPROJ" -ExecutePythonScript=/Volumes/SSD-250GB/The-Waves-UE5/Tools/ue5_scripts/build_world.py -stdout -unattended -nop4 -nosplash -NoSound
```

### 3. Capture All 8 Visual QA Renders (1920×1080 Metal SM6)
```bash
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC

/Volumes/SSD-250GB/UnrealEngine/UE_5.9/Engine/Binaries/Mac/UnrealEditor-Cmd \
  /Volumes/SSD-250GB/The-Waves-UE5/TheWaves.uproject \
  -ExecutePythonScript=/Volumes/SSD-250GB/The-Waves-UE5/Tools/ue5_scripts/capture_review.py \
  -stdout -unattended -nop4 -nosplash -NoSound
```

### 4. Package Standalone `TheWaves.app`
```bash
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC

/Volumes/SSD-250GB/UnrealEngine/UE_5.9/Engine/Build/BatchFiles/RunUAT.sh BuildCookRun \
  -project=/Volumes/SSD-250GB/The-Waves-UE5/TheWaves.uproject \
  -noP4 -platform=Mac -clientconfig=Development -cook -allmaps -build -stage -pak -archive \
  -archivedirectory=/Volumes/SSD-250GB/The-Waves-UE5/Builds -utf8output
```

### 5. Launch Standalone `TheWaves.app` & Profile 1080p FPS (`CsvProfiler`)
```bash
/Volumes/SSD-250GB/The-Waves-UE5/Builds/Mac/TheWaves.app/Contents/MacOS/TheWaves \
  -WINDOWED -ResX=1920 -ResY=1080 -csvCapture \
  -ExecCmds="sg.ViewDistanceQuality 2, sg.ShadowQuality 2, sg.GlobalIlluminationQuality 2, sg.ReflectionQuality 2, sg.EffectsQuality 2, sg.PostProcessQuality 2, csvprofile frames=120"
# CSV output lands in:
# ~/Library/Containers/com.YourCompany.TheWaves/Data/Library/Application Support/Epic/TheWaves/Saved/Profiling/CSV/
```

---

## 4. What Works Well Right Now (M14.3 Verified)

- **Deterministic C++ Tsunami Math Parity**: Single shared simulation clock, recession → bore → crest → surge → reset lifecycle across all 3 protected perspectives (`Apartment`, `Kowloon Rooftop`, `Tall Ship`).
- **Free First-Person Controls & Human Scale (`168 cm` eye height)**:
  - **Apartment** (`(40, -120, 3392)`): Clean modern interior (off-white matte walls, white ceiling, dark charcoal carpet, centered master bed, solid dark-walnut console + glossy dark flat-screen TV, zero clipping, dry interior cutout).
  - **Kowloon Rooftop** (`(12610, 10540, 3481)`): True real-world cm utilities (AC units, generator, utility box, shortened dark-red access ladder) and `240 cm` invisible perimeter safety walls preventing accidental fall-offs.
  - **Tall Ship** (`Local (0, -450, 96)`): Unobstructed open dark-oak weather deck, `NoCollision` hull sub-meshes, level camera with `bIgnoreBaseRotation = true`, unambiguous single-application deck carry, and 4-point damped buoyancy.
- **Visible Coastal City**: ISM-compatible glossy painted cars (`Sedan`, `SUV`, `Van`), 32 lush non-Nanite urban trees (`7.5–11.8 m`), diverse skyscraper facades, ~50 neon/LED signs, and dynamic dry-to-wet asphalt (`MPC_TheWavesWater.Wetness = 0.0` in `Clear`/`Windy` before wave arrival → `0.92–1.0` during rain/inundation).
- **Standalone Metal SM6 `TheWaves.app` Performance (Apple M3 Pro, 1920×1080, 120-frame `CsvProfiler`)**:

| Preset | Scalability (`sg.*`) | Avg Frame Time | Avg FPS | p95 Frame Time | GameThread | RenderThread | GPU |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Low** | `0` | `32.73 ms` | **30.6 FPS** | `39.44 ms` (`25.4 FPS`) | `4.23 ms` | `32.95 ms` | `31.77 ms` |
| **High** | `2` | `33.59 ms` | **29.8 FPS** | `40.82 ms` (`24.5 FPS`) | `4.07 ms` | `33.76 ms` | `32.61 ms` |
| **Ultra** | `3` | `44.21 ms` | **22.6 FPS** | `53.44 ms` (`18.7 FPS`) | `4.43 ms` | `44.51 ms` | `42.95 ms` |

*(GameThread is ~4.1–4.4 ms across all presets; frame time is strictly GPU/RenderThread bound — tuning Lumen GI/Reflection trace budgets, Virtual Shadow Maps, and TSR `r.ScreenPercentage` is the fastest path to 60 FPS on Apple Silicon.)*

---

## 5. Honest Technical Limitations & Where Codex Can Take This to AAA / GTA-5 Level

1. **Water Physics & Fluid Simulation (Biggest Realism Leap)**:
   - *Current limitation*: `ATheWavesOceanActor` uses a CPU-driven `UProceduralMeshComponent` heightfield (`144×192`) + GPU WPO Gerstner swells + static ISM spray cards. A single-valued heightfield cannot simulate true 3D overturning breaking-wave cavities, real rigid-body building-collision splash jets, or multi-phase advected foam/spray sheets.
   - *Codex opportunity*: Build a native UE 5.9 **RDG / HLSL Compute Shader 2D FFT + Shallow-Water Equation (SWE) solver** driving a GPU-tessellated / clipmap ocean mesh, coupled with **Niagara Fluids (`Grid2D` / FLIP)** for genuine volumetric breaking-crest spray, skyscraper-impact plumes, and dynamic street-level debris/vehicle fluid coupling.
2. **GTA-5-Grade Urban Architecture & Asset Fidelity**:
   - *Current limitation*: Procedural Python `.glb` towers (`Tools/arch_gen/generate_arch_meshes.py`) + CC0 Poly Haven props provide solid silhouette scale and fast iteration, but lack high-detail street furniture, beveled architectural trim, parallax interior window rooms, and real scanned road/curb wear.
   - *Codex opportunity*: Integrate Epic's free **City Sample Buildings** and **Quixel Megascans** packs from Fab (or authored modular kits) with **UE5 PCG (Procedural Content Generation)** graphs for city blocks, streetlamps, traffic signals, signage, and parallax interior mapping (`InteriorMapping` shader) so daytime/dusk windows have true 3D depth instead of emissive masks.
3. **Interactive Editor-Only Authoring (Niagara, Sequencer, MetaSounds)**:
   - *Current limitation*: Headless `UnrealEditor-Cmd` Python scripts excel at C++ actors, materials, and level assembly, but binary `.uasset` graphs for **Niagara**, **MetaSounds** (procedural wave roar, glass stress creaks, rain impact audio), and **Sequencer** cinematics have limited Python authoring APIs.
   - *Codex opportunity*: Author native C++/HLSL Niagara Data Interfaces, MetaSounds spatial wave-front audio graphs, and GPU profiling/optimization passes (`UnrealInsights` / Metal GPU Capture) to push 1080p High from ~30 FPS to a locked 60 FPS on Apple Silicon.
