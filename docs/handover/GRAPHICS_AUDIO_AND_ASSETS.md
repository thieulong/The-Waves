# Graphics, audio and assets

**Applies to source commit `fc88679`.** [Creative vision](CREATIVE_VISION.md) · [Geography](WORLD_AND_SCENARIOS.md) · [Asset inventory and licence register](../ASSETS.md)

## Renderer and materials

Godot 4.8 Forward+ over Metal uses a cloud-filtered directional light, a procedural sky, AgX at 1.17 exposure and depth/height haze. Default ambient energy is 0.43 and directional light energy 0.31. Depth fog begins at 140 m and ends at about 1,060 m. Sky and water share cloud timing. The cubemap uses a simpler broad sky gradient for indirect light and material reflections. Screen-space reflection and refraction are visibility-dependent. The glass and water each have local shading and an explicit relationship to the opaque and transparent passes.

| Preset | Native 1080p treatment | Local impact budget |
| --- | --- | ---: |
| Low | 0.70 scale, simplified water, 48 m shadow range | 84 drops |
| Medium | 0.92 scale, intermediate optics, 78 m shadows | 260 drops |
| High | 1.00 scale, FXAA, SSAO, 117 m shadows with blended splits | 620 drops |
| Ultra | 1.00 scale, TAA, SSAO, SSIL, optional SSR and nearby water traces, 148 m shadows and a room probe | 1,200 drops |

With preset render scale, Low/Medium/High bound their 3D load above 1080p-equivalent area. Explicit scale and Ultra remain user-selectable. The supported device can use MetalFX Spatial for sub-native rendering while interface output stays native. The title and cards are [game renders](../../dreams/the_waves/ui/previews), and the app icon is original art.

[Shaders](../../dreams/the_waves/shaders) cover sky, city, studio, glass, ocean, rain, wet roof, timber, local films and contact droplets. Repeated city meshes share finish resources in spatial MultiMesh batches. Asphalt and concrete have mipmapped albedo and normal/roughness detail. Roads darken independently with rain and stronger water contact. Tree crowns and tapered limbs use procedural shapes. Furniture, textiles, window frames and small props use authored and procedural meshes. The roof has service props and a real recessed shaft. The ship uses a curved hull, masts, canvas rigs, fittings and local wet timber. Highway traffic batches bodies, cabins and wheels and removes them as water reaches calibrated depths.

Repeated primitive silhouettes, shallow façade relief, simplified foliage and familiar roof modules are the main reasons for the blocky look. Normal maps can add surface detail while retaining the original silhouette. Prioritize a small distinct architecture kit with balconies, windows and roof depth, natural tree variants, convincing interior models and refined ship fittings. Next use material atlases and viewpoint-aware LOD, adjust broad light and wet materials, and refine dynamic foam, whitewater and spray, including continuity on steep slopes. Use matched protected-eye views before investing in distant detail that is mostly misted or obscured.

## Asset provenance and audio

The [canonical register](../ASSETS.md) holds individual source URLs, authors, licences, attribution, source and import sizes and active destinations. M08 uses 13 active 1K–2K PBR maps from the ambientCG CC0 Asphalt012, Concrete034, Carpet009, Fabric030 and Planks009 families. The [PBR maps](../../dreams/the_waves/assets/pbr) and [base city maps](../../dreams/the_waves/assets/city_surfaces) are JPEGs imported with GPU compression and mipmaps where configured. Keep the OpenGL normal convention. Retain the ETC2/ASTC import feature for Apple Silicon export. Source and generated import caches follow the project's separated storage and cleanup paths.

Seven verified CC0 Freesound recordings supply wind, roof and closed-window rain, city traffic, rigging, surf and runoff. Eight edited WAV loops, including a low-passed surf variant for wave rumble, import as QOA. Two authored accents supply soft impact and timber creak. [Active audio source paths](../../dreams/the_waves/assets/soundscape) · [Mix code](../../dreams/the_waves/audio/soundscape.gd) · [Bus layout](../../default_bus_layout.tres)

Master has a limiter. Environment and Water Effects provide independent gains and smoothly changing low-pass filters. The apartment has reduced exterior noise and focussed glass/rain treatment, the roof has open wind/rain and runoff, and the ship adds a sheltered transition with rigging, hull and stereo side impacts. Shared heights, velocity, phase and distance drive the event. Positional emitters follow the front, local drainage and moving vessel. Transition tests and objectively recorded stereo output passed. Human listening, speaker translation, impact taste and atmospheric balance remain future review work.

## Bounded Blender pipeline

Blender is an optional proposed tool. Check availability before asking to install anything, keep the toolchain project-local and register it in [dependencies](../DEPENDENCIES.md). Use original work or sources with verified redistribution rights and seek authorization before buying assets.

1. Choose a narrow pilot such as one façade module, tree species or interior prop. Identify its current replacement and the real sightlines.
2. Model in metres with deliberate UVs, origins, tangents, a small material set and reusable PBR maps. Export selected geometry to GLB/glTF 2.0. Use shared maps or atlases for repeated modules. Keep editable masters according to Paul's storage preference.
3. Separate detailed render meshes from simple colliders. Set useful detail ranges or LODs. Use a shared mesh/material and bounded batches for repeated assets.
4. Import to `dreams/the_waves/`, or `shared_assets/` for shared reusable assets. Verify scale, normals, mips, transparency, wet appearance, shadowing and collision. Test protected water contact if the geometry is near the glass, roof or ship.
5. Register attribution, source/import byte counts and active use. Compare before/after actual game captures and normal-speed Metal measurements. Preserve the geographic reservations and shared water API.

[Godot scene import](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_3d_scenes/index.html) · [Validation](PERFORMANCE_AND_VALIDATION.md)
