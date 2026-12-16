# Asset register

M00 has zero imported third-party game assets. Project-authored content has no third-party attribution requirement. The project owner retains control over its distribution licence.

| Asset | Source | Licence and attribution | File size |
| --- | --- | --- | --- |
| Foundation geometry, collision and materials | Project-authored Godot primitives embedded in `laboratories/foundation/foundation.tscn` | Project-owned | 4,688 bytes |
| Overcast sky | Project-authored `laboratories/foundation/overcast_sky.gdshader` | Project-owned | 872 bytes |

Godot is an external development dependency under the MIT licence. Record its engine notices when packaging a standalone release. [Godot licence](https://godotengine.org/license/)

For future assets, record the original source URL or author, licence, attribution text, project path and file size before including the asset.

## M01 additions

| Asset | Source | Licence and attribution | File size |
| --- | --- | --- | --- |
| Two concrete test decks and submerged reference fixture | Project-authored Godot primitives in `laboratories/ocean/ocean_lab.tscn` | Project-owned | Embedded in the 13,030-byte scene |
| Ocean surface, water material and cloud lighting | Project-authored geometry generator and shaders | Project-owned | Shader sources total 7,357 bytes; mesh generated on launch |
| Review evidence | Local Godot viewport readbacks, benchmark logs and encoded render | Project-owned | Measured separately in `reports-local/m01/`, ignored by Git |

## M03 additions

All apartment and exterior assets were authored for Dream-Simulator. They use no third-party source or attribution. The geometry and surface shaders generate their render data when the scene loads.

| Asset | Location | Ownership | Size |
| --- | --- | --- | --- |
| Studio shell, clothing, bed, pillows, blanket, lamp, furniture and furnishings | `dreams/the_waves/apartment/studio_geometry.gd`, `dreams/the_waves/shaders/studio_surface.gdshader` | Project-owned | Tracked script sources |
| Residential blocks, highway, vehicles, shoreline and bridge | `dreams/the_waves/city/coastal_blockout.gd` | Project-owned | Tracked script source |
| Exterior glass optics and local effects | `dreams/the_waves/apartment/glass_interaction.gd`, `dreams/the_waves/shaders/apartment_glass.gdshader` | Project-owned | Shader and script only |
| Muffled wind and water loops | `dreams/the_waves/assets/apartment_audio/window_wind.wav` and `water_rush.wav` | Project-owned, procedurally synthesised | 96,044 bytes each |
| Soft water impact | `dreams/the_waves/assets/apartment_audio/soft_impact.wav` | Project-owned, procedurally synthesised | 36,844 bytes |
