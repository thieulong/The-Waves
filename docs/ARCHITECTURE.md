# Architecture

Godot 4, GDScript and GPU shaders form the native runtime. The reference machine is an Apple M3 Pro with 36 GB of unified memory. Forward+ over Metal is the M00 macOS baseline. Blender and procedural generation are options for later milestones where they reduce authoring effort or asset footprint.

The current entry scene is `laboratories/foundation/foundation.tscn`. The scene owns test geometry, lighting, sky and the spawn. `core/player/` provides reusable observer controls and `core/ui/` holds the FPS and keyboard display. The static platform uses scene-authored collision matching its deck and four parapets. Input actions are configured centrally, and movement speed, mouse sensitivity and pitch range are scene-tunable. Mouse capture is opt-in and releases on focus loss. Reset restores the scene-authored pose and clears observer velocity.

The reserved `dreams/the_waves/` tree groups locations, world scenes, shaders, water and assets. `core/` is for reusable player, simulation, environment, audio and UI code. `shared_assets/` is for cross-dream assets, `laboratories/` for isolated development scenes, `tools/` for automation and `tests/` for validation. Empty directories use tracked placeholders. Introduce runtime boundaries as features require them.

## Shared world

The apartment, rooftop and ship will use one coordinate system, clock, weather state and ocean event. Water elevations, propagation and reset behaviour must agree across all viewpoints. Perspective switching will preserve time and water state. One explicit reset will restore the shared initial state.

## Water layers

| Layer | Planned responsibility |
| --- | --- |
| A · Global ocean | Procedural displacement with Gerstner waves as the first candidate, wind-driven detail, reflections, refraction, absorption and distance-based geometry and shader scaling |
| B · Tsunami propagation | Configurable direction, starting distance, crest height, width and speed. Compute continuous elevation, a sustained trailing surge and recession. Keep transient crest and floodwater elevation distinct. Rendering and physical interaction should sample the same state |
| C · Urban flooding | Investigate terrain-aware 2D shallow-water simulation for obstacles, streets, river propagation, depth and horizontal velocity at a later milestone |
| D · Local interactions | GPU-oriented foam, bubbles, splashes, turbulence, glass impacts and underwater visibility, rooftop overflow, and buoyancy and strikes along the hull |

Use a hybrid approximation suited to the dream and target hardware. Global 3D fluid dynamics and scientific tsunami prediction are outside the design.

## Local toolchain

`tools/setup.sh` installs the pinned, verified Apple Silicon Godot bundle under `.local/engine/`. The launcher and smoke runner prefer that executable. Godot's supported self-contained editor marker sits beside the signed bundle. Project logs and script temporary output use `.local/runtime/`. The macOS backend stores runtime `user://` data in Application Support, including shader caches. Register the exact project directory and leave the shared Godot parent untouched. See the [dependency register](DEPENDENCIES.md).
