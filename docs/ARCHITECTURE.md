# Architecture

Godot 4, GDScript and GPU shaders form the native runtime. The reference machine is an Apple M3 Pro with 36 GB of unified memory. Forward+ over Metal is the M00 macOS baseline. Blender and procedural generation are options for later milestones where they reduce authoring effort or asset footprint.

The default entry is `dreams/the_waves/scenes/the_waves.tscn`. It inherits the shared city and observation scene from `dreams/the_waves/apartment/apartment.tscn` and adds the experience menu. The ocean and tsunami laboratory uses `laboratories/ocean/ocean_lab.tscn`. The original `laboratories/foundation/foundation.tscn` remains available for regression checks. `core/player/` provides reusable observer controls and `core/ui/` holds the FPS and keyboard display. Input actions are configured centrally. Mouse capture is opt-in and releases on focus loss. Reset restores the chosen spawn and clears observer velocity.

The `dreams/the_waves/` tree groups locations, world scenes, shaders, water and assets (retained from the original project layout; the project was previously named Dream-Simulator and was officially renamed The Waves during M10.2). `core/` is for reusable player, simulation, environment, audio and UI code. `shared_assets/` is for shared reusable assets, `laboratories/` for isolated development scenes, `tools/` for automation and `tests/` for validation. Empty directories use tracked placeholders. Introduce runtime boundaries as features require them.

## Shared world

The apartment, rooftop and ship use one coordinate system, clock, weather state and ocean event. Perspective switching preserves time and water state. An explicit reset restores the shared initial state and respawns at the selected location.

## Water layers

| Layer | Current responsibility |
| --- | --- |
| A · Global ocean | Dispersive vertical swells, wind-driven normal detail and view-dependent water optics on an indexed radial grid |
| B · Tsunami propagation | Continuous mathematical height, gradients, leading rise, crest, sustained surge and recession. CPU and GPU evaluate the same authored profile |
| C · Urban flooding | The global height field overlays terrain and details via depth testing. A curved river remap and bounded transport estimate guide local motion. A separate numerical laboratory remains outside the production scene |
| D · Local interactions | GPU-oriented foam, bubbles, splashes, turbulence, glass impacts and underwater visibility, rooftop overflow, and buoyancy and strikes along the hull |

Use a hybrid approximation suited to the dream and target hardware. Global 3D fluid dynamics and scientific tsunami prediction are outside the design.

## Local toolchain

`tools/setup.sh` installs the pinned, verified Apple Silicon Godot bundle under `.local/engine/`. The launcher and smoke runner prefer that executable. Godot's supported self-contained editor marker sits beside the signed bundle. Project logs and script temporary output use `.local/runtime/`. The macOS backend stores runtime `user://` data in Application Support, including shader caches. Register the exact project directory and leave the shared Godot parent untouched. See the [dependency register](DEPENDENCIES.md).

## M01 ocean

`OceanState` is a scene-owned water service. It exposes time, pause, base sea elevation, displacement, normal and world-space elevation for an X/Z position and explicit timestamp. Four directional, harmonically sharpened swells use deep-water dispersion for phase speed. The model moves vertices vertically, which makes world-space evaluation direct. The two decks share the state and switch camera spawn independently of simulation time.

An indexed polar grid has closely spaced inner rings and widening outer rings. Each successive ring connects to the previous one. Shorter wave terms fade earlier toward the outer mesh. The CPU sampler and GPU wave include share the attenuation ranges, phases and derivative convention. GPU rasterisation approximates the continuous function between vertices. Wind adds shader-only surface ripples. These visual normal details are outside the physical sampler.

Water treats the sky reflection, screen-space transmitted light and in-water scattering separately. The shader uses Schlick Fresnel, reverse-Z depth reconstruction, Beer–Lambert attenuation and bounded screen-space distortion. It uses directional sky colour sampling, with reduced detail in the reflection, and a far-distance blend to the horizon colour. The forward opaque buffer supplies refraction samples. This design can only refract visible opaque geometry and is subject to screen bounds and disocclusion.

The fixed-step physics clock advances at the selected simulation rate, drives waves and the tiled cloud layers, and resets explicitly. The sky and its reflection use a shared cloud sample time quantised to eighth-second intervals. The event model adds vertical lift and derivatives in world space without changing the mesh ownership or clock.

## M02 event

An event holds its start time and configuration. World X/Z coordinates are projected onto the propagation direction and its perpendicular. A compact lateral offset curves the crest in plan, and a small cross-crest height variation preserves the exact configured peak on the reference axis. Each time sample adds a C1 height profile to the ordinary ocean. A steep leading ramp climbs to the crest, the back shoulder drops into the surge plateau, and a smooth trailing ramp restores the normal level. Vertical velocity comes from differentiating these same functions.

The grid now reaches 5.51 km, with near rings unchanged, radial spacing capped to 18 m through the initial approach region and wider rings outside it. The tsunami lift remains visible beyond the ordinary-swell distance attenuation. Elevated water uses a lighter haze attenuation rate to retain its silhouette while the normal sea keeps the late-afternoon distance blend. The material uses the same optical path with additional crest whitewater and a double-sided underwater response.

Playback speed and pause change only clock advancement. The event’s shape controls lock while active so on-screen water does not jump. The origin is the reference for ETA and reported phase. Local water elevation is sampled at the observer independently, which may lead or lag the reference. The submerged camera remains a safe development viewpoint with a distinct fog treatment.

## M03 apartment

The default scene inherits the laboratory's shared ocean, renderer, observer and event-control composition. It supplies its own studio, exterior blockout, observer spawn, glass surfaces and audio. The development platforms and fixture are removed from the apartment instance. The standalone laboratories remain selectable from the launcher.

World-space scope and sightline reservations are recorded in the [world layout](WORLD_LAYOUT.md). The studio has a 6 × 6 m footprint and a 3 m ceiling. M03 started at 18 m and M03.1 raised the floor to 33 m using `ApartmentLayout.FLOOR`. A scene-scoped axis-aligned volume clips visible ocean fragments within the six-by-six interior and its 3.16 m vertical interval. Physics colliders separately protect the observer. The apartment camera uses the ordinary above-water environment while the shared wave can exceed the roof.

Each wall is one shader-driven pane behind opaque steel mullions and in front of the shared water in transparent sort order. The local controller samples 13 exterior positions per wall and sends absolute elevation, vertical motion, gradient magnitude and a receding wetness mark. Glass shaders interpolate these sections to render the contact line, flowing colour, bubbles, whitewater and residual drops. The opaque scene snapshot remains the source for the ocean's screen-space refraction. The later glass layer uses analytic absorption and blending, so it composes with the rendered ocean without making a second screen grab. The motion across a pane is a direction-based visual approximation. [Godot transparency sorting](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_rendering_limitations.html) · [Godot screen reads](https://docs.godotengine.org/en/4.8/tutorials/shaders/screen-reading_shaders.html)

## M03.1 and M04 shared coast

`CoastalLayout` defines the road and district anchors. `coastal_blockout.gd` owns material batches, traffic, ground footprints and shared-state updates. `living_districts.gd` authors the older storefronts, river, bridges, quays and expanded neighbourhoods in the same world coordinates. Repeated surfaces are instanced with MultiMesh. Detail concentrates near the apartment and commercial waterfront, with simpler silhouettes at distance. The apartment environment adds depth fog and High-quality ambient occlusion. Selected local surfaces cast shadows within the 105 m lighting range.

Water remains the shared height field. Opaque terrain and architecture give a depth boundary to visible floodwater, and local samplers drive glass effects, exterior contact foam and highway traffic. There is no street-scale horizontal flow, obstacle reflection or drainage solver. Road wetness is an inexpensive shared-event approximation rather than a per-point fluid history. The traffic murmur follows the surviving vehicle fraction and returns on reset.

## M04.1 mainland and road surfaces

Three contiguous terrain volumes at y=1.75 cover the mainland and resolve ordinary-water occlusion through depth testing. The west river remains an open cut from the new coast into the harbour district. During the event the same continuous water mesh rises above grade. The shared wave evaluator defines the timing, and ground geometry defines the visible interface. Fixed-height roads are assembled as disjoint intersection squares and edge-to-edge spans. The highway uses its original cross section and raised deck with access ramps at the end collectors. New density uses rendered details near the locations and simple façade strips and roof silhouettes in the distance.

## M05 perspectives and rooftop protection

The default scene instantiates the city, apartment and roof together. The location selector moves one observer, with a location-specific spawn and mix. It preserves the existing ocean node, clock, event, weather, traffic state and continuously updated local effects. Reset intentionally restores the shared event and respawns at the selected location. A future ship can bind its own spawn, local interaction and mix to the same scene.

The roof is a collidable deck with perimeter parapets. A localized vertex deformation limits the ocean surface to just below the deck near the footprint during a high crest, leaving a 7 m flat margin for mesh interpolation. The deformation blends back to the unmodified height field over the next 35 m. The shader also blends gradients and adds foam where the displaced surface surrounds the structure. The authoritative water evaluator remains available throughout the city and supplies lip elevation and velocity to the roof. A thin shaded film and damp concrete approximate shallow overflow, interrupted edges, pooling and drainage. Their state is reconstructed from shared timestamps so pause, seeking and switching agree. This is a local rendering approximation without solved momentum or volume conservation.

## M06 sampled vessel

The scene adds a third protected spawn on a collidable timber vessel at the existing western river berth. Bow, stern, port and starboard share the same OceanState with the apartment and rooftop. Three weighted samples over the preceding 0.42 s smooth the four support points without accumulating a separate clock, so seeking, pausing and switching reproduce the response. Differences between supports set bounded pitch and roll. Heave follows damped mean water plus a 4.63 m freeboard, with a centre-level reserve on the advancing front. The ordinary near-berth swell uses the existing wave phases with a 48% sheltered weight and a radial fade. CPU and shader both use this weight and its gradient. The apartment and laboratories are outside the new swell region.

The single ocean disk gains an eight-way local subdivision at the berth. Boundary fans match the refined edge vertices. The deforming surface uses the moving deck plane and hull width, blends outside the hull and masks residual over-deck intersections. Exterior foam, side spray and limited deck wash use short-lived local samples, while retained wetness follows the event age. These changes are local render approximations. The shared evaluator has no calculated wake, water-volume transfer or solved horizontal current.

The observer receives the vessel transform delta once. Ship colliders are on their own layer and automatic platform velocity is excluded for that layer. The body stays upright and its vertical motion is kept at deck level even at 8×. Movement and railing or column contact still use the first-person character collision solver. No ship state is reset by entering or leaving its perspective. The two floating guides travel with the vessel under a fixed X/Z constraint.

## M06.1 river and weather

The canonical west waterfront uses ruled bank strips based on the curve shared by `CoastalLayout` and the tsunami profile. CPU and shader map the same river coordinates to a delayed, oblique copy of the global profile, with a fade by the mouth, head and banks. They sample one blended coordinate and transform its gradients with the same finite-difference Jacobian. The elsewhere-global plateau and event parameters are shared. The ship samples that same field.

The evening controller reads the clock, rain and exposure from the shared session. A bounded camera-layer rain shader serves exposed locations, with a separate exterior pane treatment and damp materials. Wetness from rain is distinct from event contact and drainage. The ship reduces visible rain under its pavilion. The audio layer reuses the persisting clock and applies a location volume and pitch treatment.

## M07 entry and preferences

The single player entry inherits the active world and adds a canvas layer for title, pause and settings. Selecting a live observation moves the one observer. Entering a screen suppresses player input and holds the authoritative clock. Ordinary settings use a small ConfigFile in the exact project runtime directory already registered for clean uninstall. The six technical suites exercise the world directly, and the unified suite exercises the production entry and isolated test preferences.

## M08 water verification and shared sampling

Production playback reads elevation and space/time derivatives from `OceanState`, including offshore dispersive components and the curved-channel remap. `horizontal_flow_at` adds an approximate velocity response for the existing interaction layer. Its Metal counterpart drives directional surface detail. Both derive transport from the same event phase and use the authored river tangent and bank fade. Event timing, heave and flood depths remain anchored to the elevation field.

The detached `laboratories/water/solver_benchmark.gd` runs numerical fixtures and a rectilinear coastal grid through the pinned Metal RenderingDevice. The benchmark evaluates mass change against logged inlet and outlet flux. It has no production listeners, textures or readbacks. Full results and the integration decision are in the [M08 realism report](reports/M08_REALISM_REPORT.md).

## M10 frame delivery

Player translation interpolates two physics positions at render cadence. The collision body, ship carry and authoritative water remain on their existing schedules. Look stays responsive and detached diagnostic cameras retain control of their transform. Large repeated city batches share meshes within each material group and use 192 m spatial buckets so the renderer can cull them independently. The same building footprints feed the water detail raster.

High is the default preset for fresh preferences. Preset-based Low, Medium and High bound internal pixel load on large drawables. Explicit scale and Ultra can use the full drawable. Apple Silicon uses MetalFX Spatial for sub-native scales when the rendering device advertises support. Fixed macOS limits use software pacing. Unlimited can follow display sync. See [performance findings](PERFORMANCE.md).
