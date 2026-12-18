class_name FoamAdvectionCompute
extends RefCounted

const GRID_SIZE := 512
const WORKGROUP_2D := 16
const MAX_STEP_DT := 0.25
const SHADER_PATH := "res://the_waves/shaders/compute/foam_advection.glsl"
const DEFAULT_CITY_BOUNDS := Vector4(-452.0, -912.0, 1.0 / 868.0, 1.0 / 1424.0)

var available: bool = false
var foam_texture: Texture2DRD
var world_bounds: Vector4 = Vector4(-1100.0, -1200.0, 1.0 / 1800.0, 1.0 / 1800.0)
var city_bounds: Vector4 = DEFAULT_CITY_BOUNDS

var _rd: RenderingDevice
var _ocean_state: OceanState
var _wind_dir: Vector2 = Vector2(0.544639, 0.838671)

var _shader: RID
var _pipeline: RID
var _sampler_linear: RID
var _ubo_params: RID
var _tex_foam_a: RID
var _tex_foam_b: RID
var _tex_city: RID
var _us_a_to_b: RID
var _us_b_to_a: RID

var _ping_index: int = 0 # 0: read A write B; 1: read B write A
var _has_city: bool = false
var _has_prev_vessel: bool = false
var _prev_vessel_xz: Vector2 = Vector2.ZERO


func configure(ocean_state: OceanState, city_proximity_image: Image = null) -> bool:
	cleanup()
	_ocean_state = ocean_state
	if _ocean_state != null:
		_wind_dir = Vector2.from_angle(deg_to_rad(_ocean_state.headings_degrees.x)).normalized()

	if DisplayServer.get_name() == "headless":
		available = false
		return false

	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		available = false
		return false

	var shader_file: RDShaderFile = load(SHADER_PATH) as RDShaderFile
	if shader_file == null:
		push_error("FoamAdvectionCompute: failed to load shader file: %s" % SHADER_PATH)
		available = false
		return false
	var spirv: RDShaderSPIRV = shader_file.get_spirv()
	if spirv == null or not spirv.compile_error_compute.is_empty():
		var err: String = spirv.compile_error_compute if spirv != null else "null SPIRV"
		push_error("FoamAdvectionCompute: compute shader compile error: %s" % err)
		available = false
		return false

	var city_rgba: Image = _prepare_city_image(city_proximity_image)
	_has_city = city_proximity_image != null

	foam_texture = Texture2DRD.new()
	_ping_index = 0
	_has_prev_vessel = false
	_prev_vessel_xz = Vector2.ZERO

	RenderingServer.call_on_render_thread(_setup_gpu_resources.bind(spirv, city_rgba))
	return available


func update(sim_time: float, dt: float, paused: bool,
		vessel_pos: Vector3, vessel_yaw: float, vessel_impact: float) -> void:
	if not available or _rd == null:
		return
	if paused:
		return
	var step_dt: float = clampf(dt, 0.0, MAX_STEP_DT)
	if step_dt <= 0.000001:
		return

	var vessel_xz := Vector2(vessel_pos.x, vessel_pos.z)
	var vessel_active: float = 1.0 if vessel_pos.is_finite() else 0.0
	var vessel_speed: float = 0.0
	if vessel_active > 0.5:
		if _has_prev_vessel:
			vessel_speed = vessel_xz.distance_to(_prev_vessel_xz) / maxf(step_dt, 0.001)
		_prev_vessel_xz = vessel_xz
		_has_prev_vessel = true

	var wind: float = _ocean_state.wind if _ocean_state != null else OceanState.DEFAULT_WIND
	var swell: float = _ocean_state.swell if _ocean_state != null else OceanState.DEFAULT_SWELL
	var tsunami: TsunamiEvent = _ocean_state.tsunami if _ocean_state != null else null

	var t_active: float = 1.0 if (tsunami != null and tsunami.active) else 0.0
	var t_dir: Vector2 = tsunami.direction() if tsunami != null else Vector2(0.0, 1.0)
	var t_start_time: float = tsunami.start_time if tsunami != null else 0.0
	var t_start_dist: float = tsunami.start_distance if tsunami != null else 2000.0
	var t_speed: float = tsunami.speed if tsunami != null else 25.0
	var t_surge_dur: float = tsunami.surge_duration if tsunami != null else 28.0
	var t_rec_dur: float = tsunami.recession_duration if tsunami != null else 90.0
	var t_shape: Vector4 = tsunami.shape_parameters() if tsunami != null else Vector4(24.0, 17.0, 79.5, 70.5)
	var t_river: Vector4 = tsunami.river_profile if tsunami != null else Vector4.ZERO

	var ubo_bytes: PackedByteArray = PackedFloat32Array([
		# 0: world_bounds
		world_bounds.x, world_bounds.y, world_bounds.z, world_bounds.w,
		# 1: city_bounds
		city_bounds.x, city_bounds.y, city_bounds.z, city_bounds.w,
		# 2: time_wind
		sim_time, step_dt, wind, swell,
		# 3: wind_dir_flags
		_wind_dir.x, _wind_dir.y, t_active, 1.0 if _has_city else 0.0,
		# 4: tsunami_dir_timing
		t_dir.x, t_dir.y, t_start_time, t_start_dist,
		# 5: tsunami_speed_dur
		t_speed, t_surge_dur, t_rec_dur, TsunamiEvent.BIRTH_SECONDS,
		# 6: tsunami_shape
		t_shape.x, t_shape.y, t_shape.z, t_shape.w,
		# 7: river_profile
		t_river.x, t_river.y, t_river.z, t_river.w,
		# 8: vessel_info
		vessel_xz.x, vessel_xz.y, vessel_yaw, vessel_impact,
		# 9: vessel_prev
		_prev_vessel_xz.x, _prev_vessel_xz.y, vessel_speed, vessel_active,
	]).to_byte_array()

	RenderingServer.call_on_render_thread(_dispatch_step.bind(ubo_bytes))


func reset() -> void:
	_has_prev_vessel = false
	_prev_vessel_xz = Vector2.ZERO
	if not available or _rd == null:
		return
	RenderingServer.call_on_render_thread(_clear_foam_textures)


func cleanup() -> void:
	available = false
	if foam_texture != null:
		foam_texture.texture_rd_rid = RID()
		foam_texture = null
	if _rd != null:
		RenderingServer.call_on_render_thread(_free_gpu_resources)
	_ping_index = 0
	_has_city = false
	_has_prev_vessel = false
	_prev_vessel_xz = Vector2.ZERO


func get_active_foam_rid() -> RID:
	if foam_texture != null:
		return foam_texture.texture_rd_rid
	return RID()


func _prepare_city_image(source: Image) -> Image:
	if source == null or source.is_empty():
		var fallback := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		fallback.fill(Color(0.0, 0.0, 0.0, 0.0))
		return fallback
	var img: Image = source.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _make_sampler_uniform(binding: int, tex_rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_sampler_linear)
	u.add_id(tex_rid)
	return u


func _make_image_uniform(binding: int, tex_rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex_rid)
	return u


func _make_ubo_uniform(binding: int, buf_rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = binding
	u.add_id(buf_rid)
	return u


func _setup_gpu_resources(spirv: RDShaderSPIRV, city_rgba: Image) -> void:
	_shader = _rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():
		available = false
		return
	_pipeline = _rd.compute_pipeline_create(_shader)

	var samp_state := RDSamplerState.new()
	samp_state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	samp_state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	samp_state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	samp_state.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler_linear = _rd.sampler_create(samp_state)

	var foam_fmt := RDTextureFormat.new()
	foam_fmt.width = GRID_SIZE
	foam_fmt.height = GRID_SIZE
	foam_fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	foam_fmt.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	foam_fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_tex_foam_a = _rd.texture_create(foam_fmt, RDTextureView.new())
	_tex_foam_b = _rd.texture_create(foam_fmt, RDTextureView.new())

	var city_fmt := RDTextureFormat.new()
	city_fmt.width = city_rgba.get_width()
	city_fmt.height = city_rgba.get_height()
	city_fmt.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	city_fmt.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	city_fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	_tex_city = _rd.texture_create(city_fmt, RDTextureView.new(), [city_rgba.get_data()])

	var zero_ubo := PackedByteArray()
	zero_ubo.resize(160)
	_ubo_params = _rd.uniform_buffer_create(160, zero_ubo)

	_us_a_to_b = _rd.uniform_set_create([
		_make_sampler_uniform(0, _tex_foam_a),
		_make_image_uniform(1, _tex_foam_b),
		_make_sampler_uniform(2, _tex_city),
		_make_ubo_uniform(3, _ubo_params),
	], _shader, 0)

	_us_b_to_a = _rd.uniform_set_create([
		_make_sampler_uniform(0, _tex_foam_b),
		_make_image_uniform(1, _tex_foam_a),
		_make_sampler_uniform(2, _tex_city),
		_make_ubo_uniform(3, _ubo_params),
	], _shader, 0)

	_clear_foam_textures()
	available = _tex_foam_a.is_valid() and _tex_foam_b.is_valid() and _pipeline.is_valid()


func _clear_foam_textures() -> void:
	if _rd == null:
		return
	if _tex_foam_a.is_valid():
		_rd.texture_clear(_tex_foam_a, Color(0.0, 0.0, 0.0, 0.0), 0, 1, 0, 1)
	if _tex_foam_b.is_valid():
		_rd.texture_clear(_tex_foam_b, Color(0.0, 0.0, 0.0, 0.0), 0, 1, 0, 1)
	_ping_index = 0
	if foam_texture != null and _tex_foam_a.is_valid():
		foam_texture.texture_rd_rid = _tex_foam_a


func _dispatch_step(ubo_bytes: PackedByteArray) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	_rd.buffer_update(_ubo_params, 0, ubo_bytes.size(), ubo_bytes)

	var us: RID = _us_a_to_b if _ping_index == 0 else _us_b_to_a
	var out_tex: RID = _tex_foam_b if _ping_index == 0 else _tex_foam_a
	var groups: int = GRID_SIZE / WORKGROUP_2D

	var cl: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
	_rd.compute_list_bind_uniform_set(cl, us, 0)
	_rd.compute_list_dispatch(cl, groups, groups, 1)
	_rd.compute_list_end()

	_ping_index = 1 - _ping_index
	if foam_texture != null:
		foam_texture.texture_rd_rid = out_tex


func _free_rid(rid: RID) -> RID:
	if _rd != null and rid.is_valid():
		_rd.free_rid(rid)
	return RID()


func _free_uniform_set(rid: RID) -> RID:
	if _rd != null and rid.is_valid() and _rd.uniform_set_is_valid(rid):
		_rd.free_rid(rid)
	return RID()


func _free_gpu_resources() -> void:
	if _rd == null:
		return
	_us_a_to_b = _free_uniform_set(_us_a_to_b)
	_us_b_to_a = _free_uniform_set(_us_b_to_a)
	_pipeline = _free_rid(_pipeline)
	_shader = _free_rid(_shader)
	_sampler_linear = _free_rid(_sampler_linear)
	_ubo_params = _free_rid(_ubo_params)
	_tex_foam_a = _free_rid(_tex_foam_a)
	_tex_foam_b = _free_rid(_tex_foam_b)
	_tex_city = _free_rid(_tex_city)
