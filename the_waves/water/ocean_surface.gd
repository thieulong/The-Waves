extends MeshInstance3D

@export var state: OceanState

const SECTORS := 256
const RINGS := 310
const BERTH_DIVISIONS := 8
const CITY_RASTER := Rect2(-452, -912, 868, 1424)
const CITY_PIXEL := 2.0
const BREAKING_LIP_SHADER := preload("res://the_waves/shaders/breaking_lip.gdshader")
const FFT_OCEAN_SCRIPT_PATH := "res://the_waves/water/fft_ocean_compute.gd"
const FOAM_ADVECTION_SCRIPT_PATH := "res://the_waves/water/foam_advection_compute.gd"
const LIP_HALF_SPAN := 560.0
const LIP_LATERAL_SEGMENTS := 160
const LIP_CURL_SEGMENTS := 14

var city_refinement := false

var water_material: ShaderMaterial
var breaking_lip_mesh: MeshInstance3D
var breaking_lip_material: ShaderMaterial

var fft_ocean: Object = null
var foam_advection: Object = null
var _fft_ready: bool = false
var _foam_ready: bool = false
var _foam_vessel_pos_type: int = TYPE_VECTOR3
var _city_proximity_image: Image = null
var _last_sim_time: float = -1.0
var _last_tsunami_active: bool = false


func _ready() -> void:
	water_material = material_override
	mesh = build_radial_mesh(SECTORS, RINGS)
	water_material.set_shader_parameter("directions", state.directions)
	water_material.set_shader_parameter("wave_numbers", state.wave_numbers)
	water_material.set_shader_parameter("frequencies", state.frequencies)
	water_material.set_shader_parameter("amplitudes", state.amplitudes)
	water_material.set_shader_parameter("steepness", state.steepness)
	water_material.set_shader_parameter("phases", OceanState.PHASES)
	water_material.set_shader_parameter("detail_fade_start", OceanState.DETAIL_FADE_START)
	water_material.set_shader_parameter("detail_fade_end", OceanState.DETAIL_FADE_END)
	water_material.set_shader_parameter("offshore_wavelengths", OceanState.OFFSHORE_WAVELENGTHS)
	water_material.set_shader_parameter("offshore_amplitudes", OceanState.OFFSHORE_AMPLITUDES)
	water_material.set_shader_parameter("offshore_headings", PackedVector2Array(OceanState.OFFSHORE_HEADINGS))
	# Keep rooftop dry-cap depression disabled so the tsunami crest washes naturally across the roof deck.
	water_material.set_shader_parameter("roof_shape", Vector4.ZERO)
	water_material.set_shader_parameter("fft_enabled", 0.0)
	water_material.set_shader_parameter("fft_patch_size", 116.0)
	water_material.set_shader_parameter("fft_detail_patch_size", 29.0)
	water_material.set_shader_parameter("advected_foam_enabled", 0.0)
	water_material.set_shader_parameter("foam_world_bounds", Vector4(
		CITY_RASTER.position.x, CITY_RASTER.position.y,
		1.0 / CITY_RASTER.size.x, 1.0 / CITY_RASTER.size.y))
	_setup_breaking_lip()
	_bind_fft_ocean()
	_bind_foam_advection()
	state.time_changed.connect(sync_time)
	state.settings_changed.connect(sync_state)
	state.event_changed.connect(sync_event)
	sync_time()
	sync_state()
	sync_event()


func _exit_tree() -> void:
	_cleanup_compute_modules()


func _process(delta: float) -> void:
	_update_compute_modules(delta, false)
	_sync_breaking_lip_runtime()


func _cleanup_compute_modules() -> void:
	if fft_ocean != null:
		if fft_ocean.has_method("cleanup"):
			fft_ocean.cleanup()
		fft_ocean = null
	_fft_ready = false
	if foam_advection != null:
		if foam_advection.has_method("cleanup"):
			foam_advection.cleanup()
		foam_advection = null
	_foam_ready = false


func _bind_fft_ocean() -> void:
	if fft_ocean != null:
		if fft_ocean.has_method("cleanup"):
			fft_ocean.cleanup()
		fft_ocean = null
	_fft_ready = false
	if water_material != null:
		water_material.set_shader_parameter("fft_enabled", 0.0)
	if not ResourceLoader.exists(FFT_OCEAN_SCRIPT_PATH):
		return
	var script: Script = load(FFT_OCEAN_SCRIPT_PATH) as Script
	if script == null:
		return
	var instance: Object = script.new()
	if instance == null or not instance.has_method("configure"):
		return
	var ok: bool = bool(instance.configure(state))
	if ok and bool(instance.get("available")):
		fft_ocean = instance
		var disp_tex: Variant = fft_ocean.get("displacement_texture")
		var norm_tex: Variant = fft_ocean.get("normal_texture")
		var patch_sz: Variant = fft_ocean.get("patch_size")
		var detail_sz: Variant = fft_ocean.get("detail_patch_size")
		if disp_tex != null and norm_tex != null and water_material != null:
			water_material.set_shader_parameter("fft_disp_tex", disp_tex)
			water_material.set_shader_parameter("fft_norm_tex", norm_tex)
			if patch_sz is float or patch_sz is int:
				water_material.set_shader_parameter("fft_patch_size", maxf(float(patch_sz), 1.0))
			if detail_sz is float or detail_sz is int:
				water_material.set_shader_parameter("fft_detail_patch_size", maxf(float(detail_sz), 1.0))
			water_material.set_shader_parameter("fft_enabled", 1.0)
			_fft_ready = true
			return
	if instance.has_method("cleanup"):
		instance.cleanup()


func _bind_foam_advection() -> void:
	if foam_advection != null:
		if foam_advection.has_method("cleanup"):
			foam_advection.cleanup()
		foam_advection = null
	_foam_ready = false
	if water_material != null:
		water_material.set_shader_parameter("advected_foam_enabled", 0.0)
	if not ResourceLoader.exists(FOAM_ADVECTION_SCRIPT_PATH):
		return
	var script: Script = load(FOAM_ADVECTION_SCRIPT_PATH) as Script
	if script == null:
		return
	var instance: Object = script.new()
	if instance == null or not instance.has_method("configure"):
		return
	var ok: bool = bool(instance.configure(state, _city_proximity_image))
	if ok and bool(instance.get("available")):
		foam_advection = instance
		_foam_vessel_pos_type = TYPE_VECTOR3
		for m: Dictionary in foam_advection.get_method_list():
			if m.get("name", "") == "update":
				var args: Array = m.get("args", [])
				if args.size() >= 4:
					var arg_type: int = int(args[3].get("type", TYPE_VECTOR3))
					if arg_type != TYPE_NIL:
						_foam_vessel_pos_type = arg_type
				break
		var foam_tex: Variant = foam_advection.get("foam_texture")
		var bounds: Variant = foam_advection.get("world_bounds")
		if foam_tex != null and water_material != null:
			water_material.set_shader_parameter("advected_foam_tex", foam_tex)
			if bounds is Vector4:
				water_material.set_shader_parameter("foam_world_bounds", bounds)
			water_material.set_shader_parameter("advected_foam_enabled", 1.0)
			_foam_ready = true
			return
	if instance.has_method("cleanup"):
		instance.cleanup()


func _update_compute_modules(frame_delta: float, from_time_sync: bool) -> void:
	if state == null:
		return
	var time_reset: bool = _last_sim_time >= 0.0 and (
		state.sim_time < _last_sim_time - 0.0001
		or (state.sim_time == 0.0 and _last_sim_time > 0.0)
	)
	var event_reset: bool = _last_tsunami_active and not state.tsunami.active
	if time_reset or event_reset:
		if _fft_ready and fft_ocean != null and fft_ocean.has_method("reset"):
			fft_ocean.reset()
		if _foam_ready and foam_advection != null and foam_advection.has_method("reset"):
			foam_advection.reset()
	var sim_dt: float = 0.0
	if from_time_sync:
		if _last_sim_time >= 0.0 and not time_reset:
			sim_dt = clampf(state.sim_time - _last_sim_time, 0.0, 0.5)
	elif not state.paused:
		sim_dt = clampf(frame_delta * state.playback_speed, 0.0, 0.25)
	_last_sim_time = state.sim_time
	_last_tsunami_active = state.tsunami.active
	if _fft_ready and fft_ocean != null and fft_ocean.has_method("update"):
		fft_ocean.update(state.sim_time, state.wind, state.swell, state.weather_mode)
	if _foam_ready and foam_advection != null and foam_advection.has_method("update"):
		var vc_var: Variant = water_material.get_shader_parameter(&"vessel_center")
		var vc: Vector4 = vc_var if vc_var is Vector4 else Vector4.ZERO
		var vy_var: Variant = water_material.get_shader_parameter(&"vessel_yaw")
		var vy: float = float(vy_var) if (vy_var is float or vy_var is int) else 0.0
		var vi_var: Variant = water_material.get_shader_parameter(&"vessel_impact")
		var vi: Vector2 = vi_var if vi_var is Vector2 else Vector2.ZERO
		var vessel_pos: Variant
		if _foam_vessel_pos_type == TYPE_VECTOR4:
			vessel_pos = vc
		elif _foam_vessel_pos_type == TYPE_VECTOR2:
			vessel_pos = Vector2(vc.x, vc.z) if vc.w > 0.0 else Vector2(1e6, 1e6)
		else:
			vessel_pos = Vector3(vc.x, vc.y, vc.z) if vc.w > 0.0 else Vector3(INF, INF, INF)
		var vessel_impact_scalar: float = clampf(maxf(vi.x, vi.y), 0.0, 1.0) if vc.w > 0.0 else 0.0
		foam_advection.update(state.sim_time, sim_dt, state.paused, vessel_pos, vy, vessel_impact_scalar)


func _setup_breaking_lip() -> void:
	breaking_lip_material = ShaderMaterial.new()
	breaking_lip_material.shader = BREAKING_LIP_SHADER
	breaking_lip_material.set_shader_parameter("lip_half_span", LIP_HALF_SPAN)
	breaking_lip_mesh = MeshInstance3D.new()
	breaking_lip_mesh.name = "BreakingCrestLip"
	breaking_lip_mesh.top_level = true
	breaking_lip_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	breaking_lip_mesh.mesh = build_breaking_lip_mesh(LIP_LATERAL_SEGMENTS, LIP_CURL_SEGMENTS, LIP_HALF_SPAN)
	breaking_lip_mesh.material_override = breaking_lip_material
	breaking_lip_mesh.visible = false
	add_child(breaking_lip_mesh)
	breaking_lip_mesh.global_transform = Transform3D.IDENTITY


func build_breaking_lip_mesh(lateral_segments: int, curl_segments: int, half_span: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var cols: int = lateral_segments + 1
	var rows: int = curl_segments + 1
	vertices.resize(cols * rows)
	uvs.resize(cols * rows)
	for j: int in range(rows):
		var v: float = float(j) / float(curl_segments)
		for i: int in range(cols):
			var u: float = float(i) / float(lateral_segments)
			var lateral: float = lerpf(-half_span, half_span, u)
			var idx: int = j * cols + i
			vertices[idx] = Vector3(lateral, v, 0.0)
			uvs[idx] = Vector2(u, v)
	indices.resize(lateral_segments * curl_segments * 6)
	var write: int = 0
	for j: int in range(curl_segments):
		for i: int in range(lateral_segments):
			var a: int = j * cols + i
			var b: int = a + 1
			var c: int = b + cols
			var d: int = a + cols
			indices[write] = a
			indices[write + 1] = b
			indices[write + 2] = c
			indices[write + 3] = a
			indices[write + 4] = c
			indices[write + 5] = d
			write += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface.custom_aabb = AABB(Vector3(-3200.0, -20.0, -3200.0), Vector3(6400.0, 120.0, 6400.0))
	return surface


func _mirror_lip_param(param_name: StringName) -> void:
	var val: Variant = water_material.get_shader_parameter(param_name)
	if val != null:
		breaking_lip_material.set_shader_parameter(param_name, val)


func _sync_breaking_lip_runtime() -> void:
	if breaking_lip_mesh == null or state == null or water_material == null:
		return
	var diag_h: Variant = water_material.get_shader_parameter(&"diagnostic_height")
	var diag_f: Variant = water_material.get_shader_parameter(&"diagnostic_flow")
	if (diag_h is bool and diag_h) or (diag_f is bool and diag_f):
		breaking_lip_mesh.visible = false
		return
	var event: TsunamiEvent = state.tsunami
	var age: float = state.sim_time - event.start_time
	if not event.active or age <= 0.0:
		breaking_lip_mesh.visible = false
		breaking_lip_material.set_shader_parameter(&"lip_fade", 0.0)
		return
	var crest_along: float = event.speed * age - event.start_distance
	if crest_along < -2050.0 or crest_along > 650.0:
		breaking_lip_mesh.visible = false
		breaking_lip_material.set_shader_parameter(&"lip_fade", 0.0)
		return
	var birth: float = smoothstep(0.0, TsunamiEvent.BIRTH_SECONDS, age)
	var approach_in: float = smoothstep(-1980.0, -1620.0, crest_along)
	var inland_out: float = 1.0 - smoothstep(380.0, 620.0, crest_along)
	var fade: float = clampf(birth * approach_in * inland_out, 0.0, 1.0)
	breaking_lip_mesh.visible = fade > 0.002
	breaking_lip_material.set_shader_parameter(&"lip_fade", fade)
	if not breaking_lip_mesh.visible:
		return
	_mirror_lip_param(&"evening")
	_mirror_lip_param(&"storm_darkening")
	_mirror_lip_param(&"lightning_flash")
	_mirror_lip_param(&"lightning_dir")
	_mirror_lip_param(&"time_driver")
	_mirror_lip_param(&"sun_dir")
	_mirror_lip_param(&"moon_dir")
	_mirror_lip_param(&"daylight_factor")
	_mirror_lip_param(&"twilight_factor")
	_mirror_lip_param(&"sky_clarity")
	_mirror_lip_param(&"weather_storm")
	_mirror_lip_param(&"clarity")
	_mirror_lip_param(&"wind")
	_mirror_lip_param(&"dry_room_enabled")
	_mirror_lip_param(&"dry_room_bounds")
	_mirror_lip_param(&"dry_room_heights")
	_mirror_lip_param(&"roof_shape")
	_mirror_lip_param(&"roof_footprint")
	_mirror_lip_param(&"vessel_center")
	_mirror_lip_param(&"vessel_plane")
	_mirror_lip_param(&"vessel_yaw")


func sync_time() -> void:
	water_material.set_shader_parameter("sim_time", state.sim_time)
	if breaking_lip_material != null:
		breaking_lip_material.set_shader_parameter("sim_time", state.sim_time)
	_update_compute_modules(0.0, true)
	_sync_breaking_lip_runtime()


func sync_state() -> void:
	water_material.set_shader_parameter("sea_level", state.sea_level)
	water_material.set_shader_parameter("swell", state.swell)
	water_material.set_shader_parameter("sheltered_swell", state.sheltered_swell)
	water_material.set_shader_parameter("clarity", state.clarity)
	water_material.set_shader_parameter("wind", state.wind)
	water_material.set_shader_parameter("cloud_coverage", state.cloud)
	if breaking_lip_material != null:
		breaking_lip_material.set_shader_parameter("sea_level", state.sea_level)
		breaking_lip_material.set_shader_parameter("cloud_coverage", state.cloud)
		breaking_lip_material.set_shader_parameter("clarity", state.clarity)
		breaking_lip_material.set_shader_parameter("wind", state.wind)


func sync_event() -> void:
	var event: TsunamiEvent = state.tsunami
	water_material.set_shader_parameter("tsunami_active", event.active)
	water_material.set_shader_parameter("river_profile", event.river_profile)
	water_material.set_shader_parameter("tsunami_direction", event.direction())
	water_material.set_shader_parameter("tsunami_shape", event.shape_parameters())
	water_material.set_shader_parameter("tsunami_timing", event.timing_parameters())
	water_material.set_shader_parameter("tsunami_recession", event.recession_duration)
	water_material.set_shader_parameter("tsunami_birth_seconds", TsunamiEvent.BIRTH_SECONDS)
	if breaking_lip_material != null:
		breaking_lip_material.set_shader_parameter("tsunami_active", event.active)
		breaking_lip_material.set_shader_parameter("river_profile", event.river_profile)
		breaking_lip_material.set_shader_parameter("tsunami_direction", event.direction())
		breaking_lip_material.set_shader_parameter("tsunami_shape", event.shape_parameters())
		breaking_lip_material.set_shader_parameter("tsunami_timing", event.timing_parameters())
		breaking_lip_material.set_shader_parameter("tsunami_birth_seconds", TsunamiEvent.BIRTH_SECONDS)
	_sync_breaking_lip_runtime()


func set_quality(tier: int) -> void:
	water_material.set_shader_parameter("quality", tier)


func configure_city(coast: Node3D) -> void:
	var resolution := Vector2i(CITY_RASTER.size / CITY_PIXEL)
	var terrain := Image.create_empty(resolution.x, resolution.y, false, Image.FORMAT_RGB8)
	for footprint: Rect2 in coast.building_footprints():
		var area: Rect2 = footprint.grow(15.0)
		var first := Vector2i(((area.position - CITY_RASTER.position) / CITY_PIXEL).floor()).max(Vector2i.ZERO)
		var last := Vector2i(((area.end - CITY_RASTER.position) / CITY_PIXEL).ceil()).min(resolution)
		for y: int in range(first.y, last.y):
			for x: int in range(first.x, last.x):
				var point: Vector2 = CITY_RASTER.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CITY_PIXEL
				var closest: Vector2 = point.clamp(footprint.position, footprint.end)
				var influence: float = 1.0 - smoothstep(0.0, 15.0, point.distance_to(closest))
				var old: Color = terrain.get_pixel(x, y)
				terrain.set_pixel(x, y, Color(maxf(old.r, influence), old.g, old.b))
	for street: Rect2 in coast.street_footprints:
		var first := Vector2i(((street.position - CITY_RASTER.position) / CITY_PIXEL).floor()).max(Vector2i.ZERO)
		var last := Vector2i(((street.end - CITY_RASTER.position) / CITY_PIXEL).ceil()).min(resolution)
		var longitudinal: bool = street.size.y > street.size.x * 1.3
		var transverse: bool = street.size.x > street.size.y * 1.3
		for y: int in range(first.y, last.y):
			for x: int in range(first.x, last.x):
				var old: Color = terrain.get_pixel(x, y)
				terrain.set_pixel(x, y, Color(old.r, maxf(old.g, float(transverse)), maxf(old.b, float(longitudinal))))
	_city_proximity_image = terrain
	water_material.set_shader_parameter("city_detail", ImageTexture.create_from_image(terrain))
	water_material.set_shader_parameter("city_bounds", Vector4(CITY_RASTER.position.x, CITY_RASTER.position.y,
		CITY_RASTER.size.x, CITY_RASTER.size.y))
	_bind_foam_advection()


## A single indexed disk with 0.72 m near rings and progressively wider rings
## outside 43 m. Adjacent tiers use the same vertices and cannot form T-junctions.
func build_radial_mesh(sectors: int, rings: int) -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.ZERO])
	var indices := PackedInt32Array()
	var radii: float = 0.0
	for ring: int in range(rings):
		var cap: float = 18.0 if radii < 2800.0 else 38.0
		radii += minf(0.72 * pow(1.092, maxi(ring - 59, 0)), cap)
		for sector: int in range(sectors):
			var radial := Vector2.from_angle(TAU * float(sector) / sectors) * radii
			vertices.append(Vector3(radial.x, 0.0, radial.y))
	var fine: Dictionary[int, bool] = {}
	var boundaries: Dictionary[int, int] = {}
	if city_refinement:
		mark_refined_cells(vertices, sectors, rings, fine, boundaries,
			Rect2(CoastalLayout.SHIP_CENTER - Vector2(52, 69), Vector2(104, 138)))
		mark_refined_cells(vertices, sectors, rings, fine, boundaries,
			Rect2(CoastalLayout.ROOFTOP_RESERVATION - Vector2(29, 32), Vector2(58, 64)))
		mark_refined_cells(vertices, sectors, rings, fine, boundaries,
			Rect2(-166.0, CoastalLayout.COAST_Z - 85.0, 344.0, 160.0))
	for ring: int in range(rings):
		for sector: int in range(sectors):
			var cell: int = ring * sectors + sector
			var current: int = 1 + cell
			var next: int = 1 + ring * sectors + (sector + 1) % sectors
			if ring == 0:
				indices.append_array([0, current, next])
				continue
			var quad := PackedInt32Array([current - sectors, current, next, next - sectors])
			if fine.has(cell):
				refine_quad(vertices, indices, quad)
			elif boundaries.has(cell):
				connect_quad(vertices, indices, quad, boundaries[cell])
			else:
				indices.append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface.custom_aabb = AABB(Vector3(-radii, -5.0, -radii), Vector3(radii * 2.0, 62.0, radii * 2.0))
	return surface



func mark_refined_cells(vertices: PackedVector3Array, sectors: int, rings: int,
		fine: Dictionary[int, bool], boundaries: Dictionary[int, int], limit: Rect2) -> void:
	var radius: float = limit.get_center().length()
	var half_diagonal: float = limit.size.length() * 0.5
	for ring: int in range(1, rings - 1):
		var distance: float = vertices[1 + ring * sectors].x
		if absf(distance - radius) > half_diagonal + 20.0:
			continue
		for sector: int in range(sectors):
			var cell: int = ring * sectors + sector
			var outer: Vector3 = vertices[1 + cell]
			if not limit.has_point(Vector2(outer.x, outer.z)):
				continue
			fine[cell] = true
			var adjacent := [
				ring * sectors + posmod(sector - 1, sectors),
				cell + sectors,
				ring * sectors + posmod(sector + 1, sectors),
				cell - sectors,
			]
			for edge: int in range(4):
				var neighbour: int = adjacent[edge]
				boundaries[neighbour] = boundaries.get(neighbour, 0) | (1 << ((edge + 2) % 4))


func refine_quad(vertices: PackedVector3Array, indices: PackedInt32Array, corners: PackedInt32Array) -> void:
	var first: int = vertices.size()
	var stride: int = BERTH_DIVISIONS + 1
	for row: int in range(stride):
		var v: float = float(row) / BERTH_DIVISIONS
		var start: Vector3 = vertices[corners[0]].lerp(vertices[corners[3]], v)
		var finish: Vector3 = vertices[corners[1]].lerp(vertices[corners[2]], v)
		for column: int in range(stride):
			vertices.append(start.lerp(finish, float(column) / BERTH_DIVISIONS))
	for row: int in range(BERTH_DIVISIONS):
		for column: int in range(BERTH_DIVISIONS):
			var a: int = first + row * stride + column
			var b: int = a + 1
			indices.append_array([a, b, b + stride, a, b + stride, a + stride])


func connect_quad(vertices: PackedVector3Array, indices: PackedInt32Array,
		corners: PackedInt32Array, flags: int) -> void:
	var center: int = vertices.size()
	var middle := Vector3.ZERO
	for corner: int in corners:
		middle += vertices[corner] * 0.25
	vertices.append(middle)
	for edge: int in range(4):
		var start: int = corners[edge]
		var finish: int = corners[(edge + 1) % 4]
		var previous: int = start
		if flags & (1 << edge):
			for part: int in range(1, BERTH_DIVISIONS):
				var next: int = vertices.size()
				vertices.append(vertices[start].lerp(vertices[finish], float(part) / BERTH_DIVISIONS))
				indices.append_array([center, previous, next])
				previous = next
		indices.append_array([center, previous, finish])
