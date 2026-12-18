class_name FFTOceanCompute
extends RefCounted

const GRID_SIZE := 256
const WORKGROUP_2D := 16

const SHADER_INIT_PATH := "res://the_waves/shaders/compute/fft_ocean_init.glsl"
const SHADER_STEP_PATH := "res://the_waves/shaders/compute/fft_ocean_step.glsl"
const SHADER_IFFT_PATH := "res://the_waves/shaders/compute/fft_ocean_ifft.glsl"
const SHADER_PACK_PATH := "res://the_waves/shaders/compute/fft_ocean_pack.glsl"

var available: bool = false
var displacement_texture: Texture2DRD
var normal_texture: Texture2DRD
var patch_size: float = 116.0
var detail_patch_size: float = 29.0

var _rd: RenderingDevice
var _ocean_state: OceanState
var _wind_dir: Vector2 = Vector2(0.544639, 0.838671) # 57 deg matching OceanState primary heading

var _shader_init: RID
var _shader_step: RID
var _shader_ifft: RID
var _shader_pack: RID

var _pipe_init: RID
var _pipe_step: RID
var _pipe_ifft: RID
var _pipe_pack: RID

var _tex_h0: RID
var _tex_spec_h_dx: RID
var _tex_spec_dz: RID
var _tex_tmp_h_dx: RID
var _tex_tmp_dz: RID
var _tex_displacement: RID
var _tex_normal: RID

var _us_init: RID
var _us_step: RID
var _us_ifft_h_dx_horiz: RID
var _us_ifft_h_dx_vert: RID
var _us_ifft_dz_horiz: RID
var _us_ifft_dz_vert: RID
var _us_pack: RID

var _spectrum_dirty: bool = true
var _last_wind: float = -1.0
var _last_swell: float = -1.0
var _last_weather_mode: int = -1
var _last_patch_size: float = -1.0


func configure(ocean_state: OceanState) -> bool:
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

	var spirv_init: RDShaderSPIRV = _load_spirv(SHADER_INIT_PATH)
	var spirv_step: RDShaderSPIRV = _load_spirv(SHADER_STEP_PATH)
	var spirv_ifft: RDShaderSPIRV = _load_spirv(SHADER_IFFT_PATH)
	var spirv_pack: RDShaderSPIRV = _load_spirv(SHADER_PACK_PATH)
	if spirv_init == null or spirv_step == null or spirv_ifft == null or spirv_pack == null:
		available = false
		return false

	displacement_texture = Texture2DRD.new()
	normal_texture = Texture2DRD.new()
	_spectrum_dirty = true

	RenderingServer.call_on_render_thread(
		_setup_gpu_resources.bind(spirv_init, spirv_step, spirv_ifft, spirv_pack)
	)

	if available:
		var init_time: float = _ocean_state.sim_time if _ocean_state != null else 0.0
		var init_wind: float = _ocean_state.wind if _ocean_state != null else OceanState.DEFAULT_WIND
		var init_swell: float = _ocean_state.swell if _ocean_state != null else OceanState.DEFAULT_SWELL
		var init_mode: int = _ocean_state.weather_mode if _ocean_state != null else OceanState.WeatherMode.RAINY
		update(init_time, init_wind, init_swell, init_mode)

	return available


func update(sim_time: float, wind: float, swell: float, weather_mode: int) -> void:
	if not available or _rd == null:
		return
	var need_init: bool = _spectrum_dirty \
		or absf(wind - _last_wind) > 0.0005 \
		or absf(swell - _last_swell) > 0.0005 \
		or weather_mode != _last_weather_mode \
		or absf(patch_size - _last_patch_size) > 0.001
	if need_init:
		_last_wind = wind
		_last_swell = swell
		_last_weather_mode = weather_mode
		_last_patch_size = patch_size
		_spectrum_dirty = false

	RenderingServer.call_on_render_thread(
		_dispatch_frame.bind(sim_time, wind, swell, weather_mode, patch_size, need_init)
	)


func reset() -> void:
	if not available or _rd == null:
		return
	_spectrum_dirty = true
	var r_wind: float = _ocean_state.wind if _ocean_state != null else OceanState.DEFAULT_WIND
	var r_swell: float = _ocean_state.swell if _ocean_state != null else OceanState.DEFAULT_SWELL
	var r_mode: int = _ocean_state.weather_mode if _ocean_state != null else OceanState.WeatherMode.RAINY
	update(0.0, r_wind, r_swell, r_mode)


func cleanup() -> void:
	available = false
	if displacement_texture != null:
		displacement_texture.texture_rd_rid = RID()
		displacement_texture = null
	if normal_texture != null:
		normal_texture.texture_rd_rid = RID()
		normal_texture = null
	if _rd != null:
		RenderingServer.call_on_render_thread(_free_gpu_resources)
	_spectrum_dirty = true
	_last_wind = -1.0
	_last_swell = -1.0
	_last_weather_mode = -1
	_last_patch_size = -1.0


func get_displacement_rid() -> RID:
	return _tex_displacement


func get_normal_rid() -> RID:
	return _tex_normal


func _load_spirv(path: String) -> RDShaderSPIRV:
	var shader_file: RDShaderFile = load(path) as RDShaderFile
	if shader_file == null:
		push_error("FFTOceanCompute: failed to load shader file: %s" % path)
		return null
	var spirv: RDShaderSPIRV = shader_file.get_spirv()
	if spirv == null or not spirv.compile_error_compute.is_empty():
		var err: String = spirv.compile_error_compute if spirv != null else "null SPIRV"
		push_error("FFTOceanCompute: compute shader compile error in %s: %s" % [path, err])
		return null
	return spirv


func _create_storage_texture(format: RenderingDevice.DataFormat, extra_usage: int = 0) -> RID:
	var tf := RDTextureFormat.new()
	tf.width = GRID_SIZE
	tf.height = GRID_SIZE
	tf.format = format
	tf.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | extra_usage
	return _rd.texture_create(tf, RDTextureView.new())


func _make_image_uniform(binding: int, tex_rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex_rid)
	return u


func _setup_gpu_resources(spirv_init: RDShaderSPIRV, spirv_step: RDShaderSPIRV,
		spirv_ifft: RDShaderSPIRV, spirv_pack: RDShaderSPIRV) -> void:
	_shader_init = _rd.shader_create_from_spirv(spirv_init)
	_shader_step = _rd.shader_create_from_spirv(spirv_step)
	_shader_ifft = _rd.shader_create_from_spirv(spirv_ifft)
	_shader_pack = _rd.shader_create_from_spirv(spirv_pack)

	if not (_shader_init.is_valid() and _shader_step.is_valid()
			and _shader_ifft.is_valid() and _shader_pack.is_valid()):
		_free_gpu_resources()
		available = false
		return

	_pipe_init = _rd.compute_pipeline_create(_shader_init)
	_pipe_step = _rd.compute_pipeline_create(_shader_step)
	_pipe_ifft = _rd.compute_pipeline_create(_shader_ifft)
	_pipe_pack = _rd.compute_pipeline_create(_shader_pack)

	_tex_h0 = _create_storage_texture(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
	_tex_spec_h_dx = _create_storage_texture(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
	_tex_spec_dz = _create_storage_texture(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
	_tex_tmp_h_dx = _create_storage_texture(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
	_tex_tmp_dz = _create_storage_texture(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)

	var out_usage: int = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_tex_displacement = _create_storage_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, out_usage)
	_tex_normal = _create_storage_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, out_usage)

	_us_init = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_h0),
	], _shader_init, 0)

	_us_step = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_h0),
		_make_image_uniform(1, _tex_spec_h_dx),
		_make_image_uniform(2, _tex_spec_dz),
	], _shader_step, 0)

	_us_ifft_h_dx_horiz = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_spec_h_dx),
		_make_image_uniform(1, _tex_tmp_h_dx),
	], _shader_ifft, 0)

	_us_ifft_h_dx_vert = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_tmp_h_dx),
		_make_image_uniform(1, _tex_spec_h_dx),
	], _shader_ifft, 0)

	_us_ifft_dz_horiz = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_spec_dz),
		_make_image_uniform(1, _tex_tmp_dz),
	], _shader_ifft, 0)

	_us_ifft_dz_vert = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_tmp_dz),
		_make_image_uniform(1, _tex_spec_dz),
	], _shader_ifft, 0)

	_us_pack = _rd.uniform_set_create([
		_make_image_uniform(0, _tex_spec_h_dx),
		_make_image_uniform(1, _tex_spec_dz),
		_make_image_uniform(2, _tex_displacement),
		_make_image_uniform(3, _tex_normal),
	], _shader_pack, 0)

	displacement_texture.texture_rd_rid = _tex_displacement
	normal_texture.texture_rd_rid = _tex_normal
	available = _tex_displacement.is_valid() and _tex_normal.is_valid()


func _dispatch_frame(sim_time: float, wind: float, swell: float, weather_mode: int,
		cur_patch_size: float, run_init: bool) -> void:
	if _rd == null or not _pipe_pack.is_valid():
		return

	var groups_2d: int = GRID_SIZE / WORKGROUP_2D
	var cl: int = _rd.compute_list_begin()

	if run_init:
		var init_pc := PackedFloat32Array([
			cur_patch_size,
			wind,
			swell,
			float(weather_mode),
			_wind_dir.x,
			_wind_dir.y,
			0.0,
			0.0,
		]).to_byte_array()
		_rd.compute_list_bind_compute_pipeline(cl, _pipe_init)
		_rd.compute_list_bind_uniform_set(cl, _us_init, 0)
		_rd.compute_list_set_push_constant(cl, init_pc, init_pc.size())
		_rd.compute_list_dispatch(cl, groups_2d, groups_2d, 1)
		_rd.compute_list_add_barrier(cl)

	# 1. Time-evolving frequency spectra h(k,t), Dx(k,t), Dz(k,t)
	var choppiness: float = clampf(0.68 + 0.14 * float(weather_mode) + 0.12 * wind, 0.55, 1.35)
	var step_pc := PackedFloat32Array([sim_time, cur_patch_size, choppiness, 0.0]).to_byte_array()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe_step)
	_rd.compute_list_bind_uniform_set(cl, _us_step, 0)
	_rd.compute_list_set_push_constant(cl, step_pc, step_pc.size())
	_rd.compute_list_dispatch(cl, groups_2d, groups_2d, 1)
	_rd.compute_list_add_barrier(cl)

	# 2. Horizontal Stockham 256-pt IFFT (both h+Dx and Dz textures)
	var horiz_pc := PackedInt32Array([0, 0, 0, 0]).to_byte_array()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe_ifft)
	_rd.compute_list_set_push_constant(cl, horiz_pc, horiz_pc.size())
	_rd.compute_list_bind_uniform_set(cl, _us_ifft_h_dx_horiz, 0)
	_rd.compute_list_dispatch(cl, 1, GRID_SIZE, 1)
	_rd.compute_list_bind_uniform_set(cl, _us_ifft_dz_horiz, 0)
	_rd.compute_list_dispatch(cl, 1, GRID_SIZE, 1)
	_rd.compute_list_add_barrier(cl)

	# 3. Vertical Stockham 256-pt IFFT
	var vert_pc := PackedInt32Array([1, 0, 0, 0]).to_byte_array()
	_rd.compute_list_set_push_constant(cl, vert_pc, vert_pc.size())
	_rd.compute_list_bind_uniform_set(cl, _us_ifft_h_dx_vert, 0)
	_rd.compute_list_dispatch(cl, 1, GRID_SIZE, 1)
	_rd.compute_list_bind_uniform_set(cl, _us_ifft_dz_vert, 0)
	_rd.compute_list_dispatch(cl, 1, GRID_SIZE, 1)
	_rd.compute_list_add_barrier(cl)

	# 4. Pack displacement + Jacobian whitecaps + surface normals + steepness
	var foam_bias: float = 0.86 + 0.04 * float(weather_mode)
	var foam_scale: float = 1.65 + 0.25 * wind
	var pack_pc := PackedFloat32Array([cur_patch_size, foam_bias, foam_scale, 0.0]).to_byte_array()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe_pack)
	_rd.compute_list_bind_uniform_set(cl, _us_pack, 0)
	_rd.compute_list_set_push_constant(cl, pack_pc, pack_pc.size())
	_rd.compute_list_dispatch(cl, groups_2d, groups_2d, 1)

	_rd.compute_list_end()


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
	_us_init = _free_uniform_set(_us_init)
	_us_step = _free_uniform_set(_us_step)
	_us_ifft_h_dx_horiz = _free_uniform_set(_us_ifft_h_dx_horiz)
	_us_ifft_h_dx_vert = _free_uniform_set(_us_ifft_h_dx_vert)
	_us_ifft_dz_horiz = _free_uniform_set(_us_ifft_dz_horiz)
	_us_ifft_dz_vert = _free_uniform_set(_us_ifft_dz_vert)
	_us_pack = _free_uniform_set(_us_pack)

	_pipe_init = _free_rid(_pipe_init)
	_pipe_step = _free_rid(_pipe_step)
	_pipe_ifft = _free_rid(_pipe_ifft)
	_pipe_pack = _free_rid(_pipe_pack)

	_shader_init = _free_rid(_shader_init)
	_shader_step = _free_rid(_shader_step)
	_shader_ifft = _free_rid(_shader_ifft)
	_shader_pack = _free_rid(_shader_pack)

	_tex_h0 = _free_rid(_tex_h0)
	_tex_spec_h_dx = _free_rid(_tex_spec_h_dx)
	_tex_spec_dz = _free_rid(_tex_spec_dz)
	_tex_tmp_h_dx = _free_rid(_tex_tmp_h_dx)
	_tex_tmp_dz = _free_rid(_tex_tmp_dz)
	_tex_displacement = _free_rid(_tex_displacement)
	_tex_normal = _free_rid(_tex_normal)
