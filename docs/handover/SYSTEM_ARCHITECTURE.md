# System architecture

**Applies to source commit `fc88679`.** [Onboarding](START_HERE.md) · [Water internals](WATER_PHYSICS_AND_RENDERING.md) · [World layout](WORLD_AND_SCENARIOS.md)

## Entry and ownership

[project.godot](../../project.godot) selects [the_waves.tscn](../../dreams/the_waves/scenes/the_waves.tscn). This scene inherits [apartment.tscn](../../dreams/the_waves/apartment/apartment.tscn), which inherits [ocean_lab.tscn](../../laboratories/ocean/ocean_lab.tscn). The scene inheritance reuses OceanState, the observer, water, environment and event controls. The production instance discards the old diagnostic platforms and adds the city, studio, roof, ship, glass, soundscape and menu. The active game uses a single observer and world rather than three duplicated scene trees. No autoload owns the game state. The pinned runtime imports the game resources, then initializes one already-authored world from PackedScene and script references.

```mermaid
flowchart TD
  Project["project.godot"] --> Waves["the_waves.tscn"]
  Waves --> Menu["ExperienceMenu CanvasLayer"]
  Waves --> City["apartment.tscn shared world"]
  City --> Lab["Inherited ocean lab composition"]
  City --> Places["Studio, roof, ship, coast"]
  City --> Local["GlassInteraction, Soundscape, evening weather"]
  Lab --> Clock["OceanState plus TsunamiEvent"]
  Lab --> Observer["Observer capsule and camera"]
  Lab --> Graphics["Ocean mesh, sky and event HUD"]
  Menu --> Observer
  Menu --> Clock
  Places --> Clock
  Local --> Clock
```

| Responsibility | Ownership, inputs and outputs | Extension boundary |
| --- | --- | --- |
| Shared clock and wave state | [OceanState](../../dreams/the_waves/water/ocean_state.gd) extends Node. Its physics tick increments `sim_time` by delta × `playback_speed` when unpaused. `time_changed`, `event_changed` and `settings_changed` connect producers and consumers. It provides world X/Z and timestamp sampling. [TsunamiEvent](../../dreams/the_waves/water/tsunami_event.gd) is a scene-owned RefCounted value object for the event shape, start time and routing. | Keep explicit timestamp sampling deterministic. Update CPU sampler, matching shader includes and probes together. |
| Main composition and controls | [apartment_scene.gd](../../dreams/the_waves/apartment/apartment_scene.gd) configures the preset, coast, structures and weather. `set_view()` changes the spawn, deck layer and audio profile. `reset_lab()` resets authoritative water and restores the current spawn. [ocean_lab.gd](../../laboratories/ocean/ocean_lab.gd) binds and dispatches event, weather, quality and lab controls. | Change composition and `tests/unified_smoke.gd` together when switching, reset or pause semantics change. |
| Renderer | [ocean_surface.gd](../../dreams/the_waves/water/ocean_surface.gd) builds geometry and depth/color-sampling uniforms. The city stamps a footprint texture. `set_quality()` sets lighting and effects, `apply_render_scale()` selects 3D scale and supported spatial filtering. The renderer consumes the authoritative fields and keeps theatre-specific deformations in shaders. | Preserve protected-camera probes, output resolution measurement and opaque/transparent sort assumptions. |
| City and traffic | [CoastalLayout](../../dreams/the_waves/city/coastal_layout.gd) contains fixed reservations. [coastal_blockout.gd](../../dreams/the_waves/city/coastal_blockout.gd) and [living_districts.gd](../../dreams/the_waves/city/living_districts.gd) generate streets, terrain, districts, traffic and batches. Traffic samples flood depth at 0.25-second steps, latches stops and removal, and resets explicitly. Submitting visible batches occurs on the render/update path. | Preserve footprints, connectivity and deterministic appearance. M10's 192 m repeated-geometry buckets share a mesh and material by group. Culling changes submissions while preserving authored geometry. |
| Apartment | [studio_geometry.gd](../../dreams/the_waves/apartment/studio_geometry.gd) builds the interior, colliders, panes and probe. [glass_interaction.gd](../../dreams/the_waves/apartment/glass_interaction.gd) samples each pane and updates height, vertical velocity, wet marks and spray on the shared clock. The ocean shader clips the protected interior. | Update glass shader, bounds, sampling positions and the apartment suite if moving glazing or floor height. Test dry interior and sustained coverage. |
| Rooftop | [roof_observation.gd](../../dreams/the_waves/rooftop/roof_observation.gd) creates deck, guard, rails and props. `sync_surface()` samples lip/deck and estimates retained water. A local deformation caps the ocean and a separate film takes shallow wash. | Review aperture/film mask, roof mesh subdivision, culled margins and sampled height together. Retain real shaft and collision. |
| Vessel | [ship_observation.gd](../../dreams/the_waves/ship/ship_observation.gd) listens to shared state and recomputes flotation even when another view is active. [ship_geometry.gd](../../dreams/the_waves/ship/ship_geometry.gd) builds hull, physics deck, fittings, film and spray. `pose_changed` supplies the delta to `carry_ship_observer()`. | Preserve fixed mooring, phase, ascending deck protection and a single platform carry. Inspect capsule and GPU surface together at 1×, accelerated, paused and reset. |
| Observer | [first_person_observer.gd](../../core/player/first_person_observer.gd) moves via CharacterBody3D in physics and keeps the ship deck walk direction in its local plane. The camera renders between two body translations. `carry_with_platform()` moves both samples with the current deck. Mouse and arrow look use live rotation, and `reset_eye_motion()` snaps both samples on teleport. | Presentation smoothing leaves capsule position, water time and the detached diagnostic camera under their existing owners. Preserve protected bounds and resets. |
| Weather | [evening_weather.gd](../../dreams/the_waves/weather/evening_weather.gd) reads clock, wind, rain and shelter. It updates wet materials and visible rain only when exposed. The ship's computed shelter also feeds audio when rain is off. Sky and reflected cloud motion share a quantized eighth-second timestamp. | Change weather without changing propagation or touching the dry-room mask. Test outdoor and sheltered views. |
| Audio | [soundscape.gd](../../dreams/the_waves/audio/soundscape.gd) preloads loops and accents and updates their gains, locations and filters in `_process()`. Wind/rain/traffic beds and spatial wave, runoff and hull effects share the event and a listener. [Bus layout](../../default_bus_layout.tres) has Master, Environment and Water Effects. | Respect gain smoothing, paused mix and cooldown reset. Verify scope filters and matching pose. |
| Menu and preferences | [experience_menu.gd](../../dreams/the_waves/ui/experience_menu.gd) loads a typed, bounded ConfigFile. `save_options()` renames a pending sibling file over `user://settings.cfg` (`app_userdata/The Waves/`), migrating once from legacy `Dream-Simulator/settings.cfg` if needed. It builds title, locations, pause, settings, guide and about over the shared scene. It holds the clock and disables observer processing while the overlay is active. | Preserve preference keys and enum indices. On macOS, one pacing mechanism owns each settings combination. Avoid reapplying render settings for unrelated changes. |

## Event flow

```mermaid
flowchart LR
  Input["T or optional start delay"] --> Event["Event start time and active flag"]
  Clock["OceanState fixed-step clock"] --> Field["Absolute elevation, gradients, vertical velocity"]
  Event --> Field
  Field --> Walk["Ship flotation and one observer carry"]
  Field --> Traffic["Highway inundation state"]
  Field --> Local["Roof wash, glazing and hull contact"]
  Event --> Shader["GPU profile parameters"]
  Clock --> Shader
  Shader --> Image["Ocean displacement and optics"]
  Local --> Image
  Walk --> Image
  Local --> Audio["Filtered environmental and contact audio"]
  Clock --> Weather["Rain, wetness and cloud clock"]
  View["V or label selection"] --> Observer["Spawn, layer and audio exposure"]
```

Turning or switching never resets the event. Reset and a new title-selected session do. The controlled dry room, protected deck and optical overlays are presentation/protection consumers of the same unrestricted field. Confusing them with height authority can produce discontinuities, invisible collisions or double-counted ship lift. A normal editor import is needed for textures, QOA audio imports and shaders. The production CLI, Finder bundle, smoke tests and profiling tools load the same main content with different entry surfaces.
