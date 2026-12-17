# Development history

**Applies to M10.2 rebranding (built on performance baseline `fc88679`).** The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2. Earlier commits are retained as review and recovery points. The local `release/v1.0.0` tag records the approved functional baseline. [Current state](CURRENT_STATUS_AND_FUTURE_ROADMAP.md) · [Decision register](../DECISIONS.md) · [Progress](../PROGRESS.md)

| Checkpoint | Commit | Result, feedback and consequence |
| --- | --- | --- |
| M00 · Foundation | `458b925` | Pinned Apple Silicon Godot, stable first-person platform, renderer and controls. The blockout was a technical fixture. |
| M00.1 · Isolation | `2d0cf5f`, `addddc8` | Local engine, lifecycle previews and verified file ownership. The early external engine was removed later with approval. |
| M01 · Ocean | `a2ff888` | Indexed polar grid, four deep-water dispersive harmonics, shared CPU sampler and GPU displacement. Kept separate lab perspectives. |
| M01.1 · Ocean look | `8906319` | Refined clean water and cloudy late-afternoon lighting, with matched Metal timing. Pursued water colour and lighting before large scene work. |
| M02 · Event | `7351c3e` | Added a continuous crest, leading rise, hold and recession, live controls and CPU/GPU probes. Lab calibration remains 24 m crest and 17 m hold. |
| M03 · Apartment | `9655c14` | Level-six prototype, three large glass faces, protected dry room and independent exterior overlay. Navy carpet and the initial city view became historical. |
| M03.1 · Apartment refinement | `f23e062` | Level 11, charcoal carpet, reoriented highway and modern towers, layered coastal sightline. Increased height and water calibration to keep the intended 30% sustained coverage. |
| M04 · Living coastal city | `536ba2d` | Continuous shared scene with traffic, façades, older and modern districts. The review called for a believable inland city and connected roads. |
| M04.1 · City correction | `c59021b` | Connected mainland, repaired carriageways and moved the shore far out. Opaque terrain now hides ordinary water in the city while floodwater rises continuously above it. |
| M05 · Rooftop | `2f49bb8` | Added the protected higher viewpoint on the same clock. Local crest deformation kept the eye safe, and a separate film supplied wash. The early broad dry margin looked like a depression. |
| M05.1 · Environment refinement | `8ba8e09` | Green corridors replaced two quiet local road segments. Concrete, drainage detail and the guarded red ladder recess improved rooftop character. |
| M06 · The Ship | `143da8b` | Open pavilion wooden ship, sampled buoyancy and collision-aware moving observer. Applied the vessel pose delta once to avoid doubled carry. |
| M06.1 · Environment integration | `29f665b` | Darker shared 6 PM rain, near-centre ladder, historical three-masted ship and curved river. The authored arc-length remap gave the inland berth a lateral impact. |
| M07 · Unified experience | `e75c96e` | One entry, menu and settings. Development launchers and test scenes survived, with no second production world. |
| M08.0 · Geography | `13dff80` | Two clusters of distant towers frame the crest opening. Extended the rooftop neighbourhood and moved the ship to the opposite west bank with a deeper river bend. |
| M08.1 · Materials and geometry | `6b481a6` | CC0 PBR maps, cloth, curved ship panels, timber fittings, canopy and façade detail. The environment still relies on procedural forms. |
| M08.2 · Graphics | `fedd57b` | Four presets, sky and lighting refinement, AgX, depth/height fog, selective screen-space effects and a room probe. Global volumetric fog cost more than the reviewed visual benefit. |
| M08.3 · Solver experiment | `a4ebbab` | Detached Metal shallow-water solver passed numerical fixtures yet missed the coastal timing and drainage target. Production added offshore swells and bounded transport without changing elevation authority. |
| M08.4 · Water optics | `e819c7d` | Differentiated open water, river and streets, shore/roof/berth grid refinement, local film and instanced contact droplets. Protection was verified against rendered probes. |
| M08.5 · Audio | `521a5dd` | Seven verified CC0 recordings, eight edited loops and two authored accents, audible-state controls and spatial effects. Added behavioural and objective stereo checks. |
| M08.6 · Integrated review | `d6acdc6` | Seventeen matched M07 pairs, Metal play checks and 1080p endurance profiling. Corrected unstable stretched foam coordinates. Remaining steep-water artifacts are known. |
| M09 · Standalone release | `e7401a4` | 1.0.0 local Apple Silicon app, native title and pause flow, persistent settings, 62-second audio walkthrough and lifecycle fixture check. Paul accepted it as the stable functional baseline. His subsequent feedback identified lag and blocky visuals. |
| M10.0 · Performance recovery | `fc88679` | Measured walking and turning, isolated combined limiter/V-Sync slowdowns, bounded Retina load, smoothed eye translation and culled independent city batches. Preserved the four presets, physics and playable locations. |
| M10.1 · Handover | `git log -1 -- docs/handover` | Ten documents with a portable ZIP. Future visual redevelopment and solver work need separate scope. |
| M10.2 · Official rebranding | Current M10.2 revision | Renamed the project from Dream-Simulator to standalone **The Waves** across app metadata, UI, launcher (`Launch The Waves.command`), export (`The Waves.app`), docs and `The-Waves-Handover.zip`, preserving settings and historical records. |

The development scenes remain useful for exact checks such as water probes or controller tests. Some historical ocean material and shape variants were superseded by the current common shader paths. Early dry or stationary vessel volumes were replaced with deformation that follows the actual deck plane. Rendered height near a protected location can differ from the authoritative unrestricted field, so both measurements are essential. Local water marks, foam and splash shapes should remain tied to the same clock even when an observation is inactive.

The highest-fidelity goal did not justify merging the numerical solver or preserving multiple competing games. The current package therefore keeps the experiment and the lab checks reproducible and gives visual work a focused authoring path. The measured reasons for rejecting the solver and the current limits are in [water engineering](WATER_PHYSICS_AND_RENDERING.md). Older reports remain available from [docs/reports](../reports) for the precise milestone evidence.
