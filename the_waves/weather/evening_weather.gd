extends CanvasLayer

const SHADER := preload("res://the_waves/shaders/evening_rain.gdshader")
const DROPLETS := preload("res://the_waves/water/impact_droplets.gd")

# Prominent waterfront towers where the incoming wall slams into the skyline.
const PLUME_TOWERS := [
	Vector3(-190.0, -890.0, 108.0),
	Vector3(-133.0, -891.0, 171.0),
	Vector3(-111.0, -850.0, 86.0),
	Vector3(63.0, -866.0, 52.0),
	Vector3(88.0, -890.0, 119.0),
	Vector3(153.0, -885.0, 184.0),
	Vector3(211.0, -890.0, 96.0),
]

var world: Node3D
var veil: ColorRect
var material: ShaderMaterial
var exposure: float
var reduced_motion := false
var storm_darkening: float = 0.0
var lightning_flash: float = 0.0
var lightning_dir := Vector3(0.0, 0.16, -1.0)
var last_paused := false

const LIGHTNING_CELL_SECONDS := 9.5
const SEVERE_LIGHTNING_CELL_SECONDS := 4.2

var base_light_energy: float = 0.31
var base_light_color: Color = Color("#d1d9ea")
var base_ambient_energy: float = 0.43
var base_fog_color: Color = Color("#778593")
var base_fog_density: float = 0.41

var sun_dir := Vector3(-0.934, 0.037, -0.355)
var moon_dir := Vector3(0.55, 0.45, -0.70)
var daylight_factor: float = 0.18
var twilight_factor: float = 0.95
var weather_storm: float = 0.0
var cloud_phase: float = 0.0
var last_cloud_phase: float = -1.0
var last_synced_rain: float = -1.0
var _syncing_weather: bool = false

var spray_root: Node3D
var wave_mist_bank: MultiMeshInstance3D
var tower_plumes: Array[MultiMeshInstance3D] = []
var tower_positions: Array[Vector2] = []
var last_quality: int = -1


func configure(city: Node3D) -> void:
	world = city
	layer = -1
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = SHADER
	veil.material = material
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var light: DirectionalLight3D = world.get_node_or_null("CloudFilteredLight")
	if light != null:
		base_light_energy = light.light_energy
		base_light_color = light.light_color
	var environment: Environment = world.world_environment.environment
	if environment != null:
		base_ambient_energy = environment.ambient_light_energy
		base_fog_color = environment.fog_light_color
		base_fog_density = environment.fog_density
		if environment.sky != null:
			environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
			environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
		_configure_cinema_grading(environment)

	_build_wave_spray()
	world.ocean_state.settings_changed.connect(sync_weather)
	world.ocean_state.time_changed.connect(sync_storm)
	world.ocean_state.event_changed.connect(sync_storm)
	_apply_weather_mode_state()
	sync_weather()
	sync_storm()


func set_time_of_day(hours: float) -> void:
	if world == null:
		return
	world.ocean_state.time_of_day = fposmod(hours, 24.0)
	_update_solar_state()
	sync_storm()


func set_weather_mode(mode: int) -> void:
	if world == null:
		return
	world.ocean_state.weather_mode = clampi(mode, OceanState.WeatherMode.CLEAR, OceanState.WeatherMode.SEVERE)
	_apply_weather_mode_state()
	world.ocean_state.settings_changed.emit()
	sync_storm()


func set_sky_clarity(clarity: float) -> void:
	if world == null:
		return
	world.ocean_state.sky_clarity = clampf(clarity, 0.0, 1.0)
	_apply_weather_mode_state()
	world.ocean_state.settings_changed.emit()
	sync_storm()


func set_wind_strength(wind: float) -> void:
	if world == null:
		return
	world.ocean_state.wind_strength = clampf(wind, 0.0, 1.0)
	_apply_weather_mode_state()
	world.ocean_state.settings_changed.emit()
	sync_storm()


func set_rain_intensity(amount: float) -> void:
	if world == null:
		return
	world.ocean_state.rain_intensity = clampf(amount, 0.0, 1.0)
	_apply_weather_mode_state()
	world.ocean_state.settings_changed.emit()
	sync_storm()


func apply_rain(amount: float) -> void:
	set_rain_intensity(amount)


func _update_solar_state() -> void:
	var state: OceanState = world.ocean_state
	var hours: float = fposmod(state.time_of_day, 24.0)
	var hour_angle: float = (hours - 12.25) / 12.0 * PI
	sun_dir = Vector3(-sin(hour_angle), cos(hour_angle) * 0.82 + 0.04, -cos(hour_angle) * 0.55 - 0.38).normalized()
	var moon_angle: float = (hours - 0.25) / 12.0 * PI
	moon_dir = Vector3(-sin(moon_angle), cos(moon_angle) * 0.62 + 0.08, -cos(moon_angle) * 0.48 - 0.45).normalized()
	daylight_factor = clampf(smoothstep(-0.14, 0.52, sun_dir.y), 0.0, 1.0)
	twilight_factor = clampf(exp(-pow((sun_dir.y - 0.05) / 0.16, 2.0)), 0.0, 1.0)
	state.daylight_factor = daylight_factor


func _apply_weather_mode_state() -> void:
	if world == null:
		return
	var state: OceanState = world.ocean_state
	var mode: int = state.weather_mode
	var wind_s: float = clampf(state.wind_strength, 0.0, 1.0)
	var rain_s: float = clampf(state.rain_intensity, 0.0, 1.0)
	var clarity_s: float = clampf(state.sky_clarity, 0.0, 1.0)

	match mode:
		OceanState.WeatherMode.CLEAR:
			state.cloud = lerpf(0.24, 0.14, clarity_s)
			state.rain = 0.0
			state.wind = lerpf(0.14, 0.52, wind_s)
			weather_storm = 0.0
		OceanState.WeatherMode.RAINY:
			state.cloud = clampf(lerpf(0.78, 0.96, rain_s), 0.72, 0.98)
			state.rain = rain_s
			state.wind = lerpf(0.32, 0.92, wind_s)
			weather_storm = 0.10 * rain_s
		OceanState.WeatherMode.WINDY:
			state.cloud = lerpf(0.42, 0.64, wind_s)
			state.rain = 0.0
			state.wind = lerpf(0.68, 1.0, wind_s)
			weather_storm = 0.08 * wind_s
		OceanState.WeatherMode.SEVERE:
			state.cloud = clampf(0.95 + 0.05 * wind_s, 0.95, 1.0)
			state.rain = clampf(maxf(rain_s, 0.78) + 0.18 * wind_s, 0.78, 1.0)
			state.wind = lerpf(0.84, 1.0, wind_s)
			weather_storm = clampf(0.65 + 0.35 * wind_s, 0.65, 1.0)
	last_synced_rain = state.rain
	state.default_cloud = state.cloud
	state.default_wind = state.wind
	if world.ocean != null:
		world.ocean.sync_state()


func _build_wave_spray() -> void:
	spray_root = Node3D.new()
	spray_root.name = "StormSprayEffects"
	world.add_child(spray_root)

	wave_mist_bank = DROPLETS.new()
	wave_mist_bank.name = "WaveFrontMistBank"
	spray_root.add_child(wave_mist_bank)
	wave_mist_bank.initialize_mist_bank(Vector2(720.0, 28.0), 48.0, 34.0, 17.0, 1.0)

	for index: int in range(PLUME_TOWERS.size()):
		var tower: Vector3 = PLUME_TOWERS[index]
		var plume := DROPLETS.new()
		plume.name = "TowerImpactPlume_%d" % index
		spray_root.add_child(plume)
		# Place on the seaward face of each coastal tower so tall plumes erupt visibly up the skyline.
		plume.position = Vector3(tower.x, CoastalLayout.GROUND_Y + 14.0, tower.y - 10.0)
		var plume_height: float = clampf(tower.z * 0.55, 38.0, 74.0)
		plume.initialize_plume(Vector2(28.0, 14.0), 28.0, plume_height, 140.0 + index * 53.0, 1.0)
		tower_plumes.append(plume)
		tower_positions.append(Vector2(tower.x, tower.y))


func sync_weather() -> void:
	if world == null or _syncing_weather:
		return
	_syncing_weather = true
	var state: OceanState = world.ocean_state
	# Preserve direct apartment_scene.set_rain(...) calls from tests or legacy callers.
	if last_synced_rain >= 0.0 and not is_equal_approx(state.rain, last_synced_rain):
		state.rain_intensity = clampf(state.rain, 0.0, 1.0)
		last_synced_rain = state.rain
	var amount: float = state.rain
	world.coast.rain = amount
	world.coast.update_city_surfaces(state.sim_time)
	material.set_shader_parameter("rain", amount)
	world.rooftop.deck_material.set_shader_parameter("rain", amount)
	world.ship.geometry.deck_finish.set_shader_parameter("rain", amount)
	_sync_glass_rain()
	_syncing_weather = false


func _sync_glass_rain() -> void:
	var amount: float = world.ocean_state.rain
	var escalated: float = clampf(amount * (1.0 + storm_darkening * 0.45), 0.0, 1.0) if amount > 0.0 else 0.0
	for glass: MeshInstance3D in world.glass.panes:
		glass.material_override.set_shader_parameter("rain", escalated)


func _compute_storm_darkening() -> float:
	var state: OceanState = world.ocean_state
	var event: TsunamiEvent = state.tsunami
	var tsunami_dark: float = 0.0
	if event.active and state.sim_time >= event.start_time:
		var age: float = state.sim_time - event.start_time
		var birth: float = smoothstep(0.0, TsunamiEvent.BIRTH_SECONDS, age)
		var dist_to_city: float = event.signed_distance(Vector2.ZERO, state.sim_time)
		var approach: float = smoothstep(1750.0, 40.0, dist_to_city)
		var recede_start: float = -(event.shape_parameters().w + event.speed * event.surge_duration)
		var recede_end: float = recede_start - event.speed * event.recession_duration
		var recession: float = smoothstep(recede_end, recede_start, dist_to_city)
		tsunami_dark = clampf(birth * approach * recession, 0.0, 1.0)
	var severe_base: float = 0.0
	if state.weather_mode == OceanState.WeatherMode.SEVERE:
		severe_base = 0.46 + 0.16 * clampf(state.wind_strength, 0.0, 1.0)
	return clampf(maxf(tsunami_dark, severe_base + tsunami_dark * 0.42), 0.0, 1.0)


func _configure_cinema_grading(environment: Environment) -> void:
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	# Restrained HDR bloom: only emissive lamps, headlights, lanterns, sun disc, and lightning (>1.10) glow.
	environment.glow_enabled = world.quality >= 1
	environment.glow_normalized = false
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 1.10
	environment.glow_hdr_scale = 2.0
	environment.glow_hdr_luminance_cap = 12.0
	environment.glow_intensity = 0.40
	environment.glow_strength = 0.80
	environment.glow_bloom = 0.0
	environment.set_glow_level(0, 0.0)
	environment.set_glow_level(1, 0.42)
	environment.set_glow_level(2, 0.68)
	environment.set_glow_level(3, 0.36)
	environment.set_glow_level(4, 0.14)
	environment.set_glow_level(5, 0.0)
	environment.set_glow_level(6, 0.0)


func _lightning_hash(cell: float, salt: float) -> float:
	return fposmod(sin(cell * 127.1 + salt * 311.7) * 43758.5453123, 1.0)


func _evaluate_lightning_cell(sim_time: float, cell_seconds: float, threshold: float,
		seaward: Vector2, scale: float, salt_offset: float) -> Vector4:
	var fallback := Vector4(0.0, seaward.x, 0.16, seaward.y)
	var cell: float = floor(sim_time / cell_seconds)
	var chance: float = _lightning_hash(cell, 1.37 + salt_offset)
	if chance < threshold:
		return fallback
	var start_offset: float = 0.55 + _lightning_hash(cell, 2.91 + salt_offset) * maxf(cell_seconds - 2.0, 1.0)
	var dt: float = fposmod(sim_time, cell_seconds) - start_offset
	if dt < 0.0 or dt > 1.35:
		return fallback

	var pulse: float = 0.0
	if reduced_motion:
		# Softened, damped single cloud swell without sharp flicker.
		pulse = smoothstep(0.0, 0.18, dt) * exp(-maxf(dt - 0.12, 0.0) * 3.1) * 0.38
	else:
		# Sharp sheet + bolt-glow discharge with a brief secondary restrike.
		var main_flash: float = smoothstep(0.0, 0.028, dt) * exp(-dt * 7.2)
		var restrike: float = smoothstep(0.14, 0.175, dt) * exp(-maxf(dt - 0.14, 0.0) * 10.2) * 0.62
		pulse = clampf(main_flash + restrike, 0.0, 1.0)

	var azimuth_offset: float = (_lightning_hash(cell, 5.13 + salt_offset) - 0.5) * 1.35
	var dir_xz: Vector2 = seaward.rotated(azimuth_offset)
	var elevation: float = 0.12 + _lightning_hash(cell, 7.73 + salt_offset) * 0.16
	var flash_dir := Vector3(dir_xz.x, elevation, dir_xz.y).normalized()
	var intensity: float = clampf(pulse * scale, 0.0, 1.0)
	return Vector4(intensity, flash_dir.x, flash_dir.y, flash_dir.z)


func _compute_sheet_lightning(state: OceanState, event: TsunamiEvent) -> Vector4:
	var seaward: Vector2 = -event.direction()
	var fallback := Vector4(0.0, seaward.x, 0.16, seaward.y)
	if state.paused:
		return fallback

	var best := fallback
	# Frequent dramatic sheet + bolt-glow lightning in Severe weather mode at any hour.
	if state.weather_mode == OceanState.WeatherMode.SEVERE:
		var severe_bolt: Vector4 = _evaluate_lightning_cell(
			state.sim_time, SEVERE_LIGHTNING_CELL_SECONDS, 0.24,
			seaward, 0.85 + 0.15 * clampf(state.wind_strength, 0.0, 1.0), 19.3)
		if severe_bolt.x > best.x:
			best = severe_bolt

	# Tsunami-driven storm sheet lightning during wave approach and crest passing.
	if event.active:
		var age: float = state.sim_time - event.start_time
		if age > 0.0 and storm_darkening >= 0.08:
			var birth: float = smoothstep(0.0, TsunamiEvent.BIRTH_SECONDS, age)
			var dist_to_city: float = event.signed_distance(Vector2.ZERO, state.sim_time)
			var approach_win: float = smoothstep(1850.0, 1250.0, dist_to_city)
			var crest_cutoff: float = 1.0 - smoothstep(-50.0, -220.0, dist_to_city)
			var active_window: float = birth * approach_win * crest_cutoff
			if active_window > 0.001:
				var tsunami_bolt: Vector4 = _evaluate_lightning_cell(
					state.sim_time, LIGHTNING_CELL_SECONDS, 0.34,
					seaward, active_window * (0.65 + 0.35 * storm_darkening), 0.0)
				if tsunami_bolt.x > best.x:
					best = tsunami_bolt

	return best


func _set_shared_atmosphere_params(state: OceanState) -> void:
	var targets: Array[ShaderMaterial] = [world.atmosphere, world.ocean.water_material]
	if world.ocean.breaking_lip_material != null:
		targets.append(world.ocean.breaking_lip_material)
	for mat: ShaderMaterial in targets:
		if mat == null:
			continue
		mat.set_shader_parameter("time_driver", 1.0)
		mat.set_shader_parameter("sun_dir", sun_dir)
		mat.set_shader_parameter("moon_dir", moon_dir)
		mat.set_shader_parameter("daylight_factor", daylight_factor)
		mat.set_shader_parameter("twilight_factor", twilight_factor)
		mat.set_shader_parameter("sky_clarity", state.sky_clarity)
		mat.set_shader_parameter("weather_storm", weather_storm)
		mat.set_shader_parameter("cloud_coverage", state.cloud)
		mat.set_shader_parameter("storm_darkening", storm_darkening)
		mat.set_shader_parameter("lightning_flash", lightning_flash)
		mat.set_shader_parameter("lightning_dir", lightning_dir)


func _compute_solar_light_color(overcast: float) -> Color:
	var el: float = clampf(sun_dir.y, 0.0, 1.0)
	var low_col := Color("#ffa864")
	var golden_col := Color("#ffd9a8")
	var noon_col := Color("#fff7eb")
	var clear_sun: Color = low_col.lerp(golden_col, smoothstep(0.0, 0.24, el))
	clear_sun = clear_sun.lerp(noon_col, smoothstep(0.20, 0.56, el))
	var overcast_col: Color = Color("#c8d4e6").lerp(Color("#d8e0eb"), daylight_factor)
	return clear_sun.lerp(overcast_col, clampf(overcast * 0.82, 0.0, 0.88))


func sync_storm() -> void:
	if world == null:
		return
	var state: OceanState = world.ocean_state
	var event: TsunamiEvent = state.tsunami
	last_paused = state.paused
	_update_solar_state()
	storm_darkening = _compute_storm_darkening()
	var bolt: Vector4 = _compute_sheet_lightning(state, event)
	lightning_flash = bolt.x
	lightning_dir = Vector3(bolt.y, bolt.z, bolt.w)
	state.lightning_flash = lightning_flash

	_set_shared_atmosphere_params(state)
	material.set_shader_parameter("storm_intensity", storm_darkening)
	material.set_shader_parameter("daylight_factor", daylight_factor)
	material.set_shader_parameter("lightning_flash", lightning_flash)
	_sync_glass_rain()

	var overcast: float = clampf(state.cloud, 0.0, 1.0)
	var clarity_t: float = clampf(state.sky_clarity, 0.0, 1.0)
	var is_sun_up: bool = sun_dir.y > -0.02

	# Dynamically orient and color CloudFilteredLight along the sun/moon arc,
	# preserving proportional storm darkening at every hour of the day.
	var light: DirectionalLight3D = world.get_node_or_null("CloudFilteredLight")
	if light != null:
		var active_dir: Vector3 = sun_dir if is_sun_up else moon_dir
		var clamped_dir := Vector3(active_dir.x, maxf(active_dir.y, 0.06), active_dir.z).normalized()
		light.global_basis = Basis.looking_at(-clamped_dir, Vector3.UP)

		var clear_day_energy: float = lerpf(0.55, 1.48, smoothstep(0.08, 0.85, daylight_factor))
		var overcast_day_energy: float = lerpf(0.24, 0.64, smoothstep(0.08, 0.85, daylight_factor))
		var sun_energy: float = lerpf(clear_day_energy, overcast_day_energy, overcast)
		var moon_energy: float = lerpf(0.18, 0.09, overcast) * smoothstep(-0.02, 0.14, moon_dir.y)
		var base_energy: float = lerpf(moon_energy, sun_energy, smoothstep(-0.04, 0.12, sun_dir.y))
		var storm_scaled: float = base_energy * lerpf(1.0, 0.40, storm_darkening) * (1.0 - weather_storm * 0.22)
		light.light_energy = maxf(storm_scaled, 0.05) + lightning_flash * 0.58

		var active_color: Color = _compute_solar_light_color(overcast) if is_sun_up else Color("#89a6cf")
		var storm_light_color: Color = active_color.lerp(Color("#8c9fb5"), storm_darkening * 0.55)
		light.light_color = storm_light_color.lerp(Color("#cbe0ff"), lightning_flash * 0.72)
		light.shadow_opacity = lerpf(0.92, 0.52, clampf(overcast * 0.72 + storm_darkening * 0.28, 0.0, 1.0))

	var environment: Environment = world.world_environment.environment
	if environment != null:
		var night_ambient: float = lerpf(0.18, 0.12, overcast)
		var dusk_ambient: float = lerpf(0.36, 0.34, overcast)
		var day_ambient: float = lerpf(0.76, 0.52, overcast)
		var ambient: float = lerpf(night_ambient, day_ambient, smoothstep(0.04, 0.74, daylight_factor))
		ambient = lerpf(ambient, dusk_ambient, twilight_factor * 0.72)
		ambient *= lerpf(1.0, 0.48, storm_darkening) * (1.0 - weather_storm * 0.18)
		environment.ambient_light_energy = ambient + lightning_flash * 0.22

		var night_fog := Color("#16202e")
		var clear_dusk_fog := Color("#7d5e58")
		var overcast_dusk_fog := Color("#556372")
		var dusk_fog: Color = clear_dusk_fog.lerp(overcast_dusk_fog, smoothstep(0.25, 0.85, overcast))
		var clear_day_fog := Color("#8db2cf")
		var overcast_day_fog := Color("#6b7987")
		var day_fog: Color = clear_day_fog.lerp(overcast_day_fog, overcast)
		var active_fog: Color = night_fog.lerp(day_fog, smoothstep(0.04, 0.72, daylight_factor))
		active_fog = active_fog.lerp(dusk_fog, twilight_factor * 0.78)
		active_fog = active_fog.lerp(Color("#323f4d"), storm_darkening * 0.65)
		environment.fog_light_color = active_fog.lerp(Color("#7c97b8"), lightning_flash * 0.50)

		var clarity_density: float = lerpf(0.56, 0.09, clarity_t)
		var mode_density: float = lerpf(clarity_density, maxf(clarity_density, 0.42), smoothstep(0.45, 0.92, overcast))
		environment.fog_density = clampf(
			mode_density * lerpf(1.0, 1.32, storm_darkening) + weather_storm * 0.18, 0.04, 0.85)
		environment.fog_depth_end = lerpf(880.0, 2250.0, clarity_t * (1.0 - overcast * 0.45))
		environment.glow_enabled = world.quality >= 1

	if world.quality != last_quality:
		last_quality = world.quality
		if wave_mist_bank != null:
			wave_mist_bank.set_quality(last_quality)
		for plume: MultiMeshInstance3D in tower_plumes:
			plume.set_quality(last_quality)

	_update_wave_spray(state, event)


func _update_wave_spray(state: OceanState, event: TsunamiEvent) -> void:
	if wave_mist_bank == null:
		return
	var age: float = state.sim_time - event.start_time
	if not event.active or age <= 0.0:
		wave_mist_bank.update_impact(state.sim_time, 0.0, storm_darkening)
		for plume: MultiMeshInstance3D in tower_plumes:
			plume.update_impact(state.sim_time, 0.0, storm_darkening)
		return

	var birth: float = smoothstep(0.0, TsunamiEvent.BIRTH_SECONDS, age)
	var forward: Vector2 = event.direction()
	var crest_along: float = event.speed * age - event.start_distance
	var heading_yaw: float = atan2(forward.x, forward.y)
	# Ride along the breaking upper leading face of the wave wall.
	var bank_xz: Vector2 = forward * (crest_along + 16.0)
	var bank_y: float = maxf(state.sea_level + event.crest_height * 0.68, 6.0)
	wave_mist_bank.position = Vector3(bank_xz.x, bank_y, bank_xz.y)
	wave_mist_bank.rotation = Vector3(0.0, heading_yaw, 0.0)
	var bank_fade: float = smoothstep(-1950.0, -1300.0, crest_along) \
		* (1.0 - smoothstep(260.0, 560.0, crest_along))
	wave_mist_bank.update_impact(state.sim_time, birth * bank_fade * 0.92, storm_darkening)

	for index: int in range(tower_plumes.size()):
		var tower_xz: Vector2 = tower_positions[index]
		var dist: float = event.signed_distance(tower_xz, state.sim_time)
		# Violent eruption as the leading rise slams into the tower, tapering through the shoulder.
		var impact_front: float = smoothstep(115.0, -10.0, dist) * (1.0 - smoothstep(-20.0, -380.0, dist))
		var plume_intensity: float = birth * impact_front
		tower_plumes[index].rotation = Vector3(0.0, heading_yaw, 0.0)
		tower_plumes[index].update_impact(state.sim_time, plume_intensity, storm_darkening)


func _process(delta: float) -> void:
	if world == null:
		return
	var state: OceanState = world.ocean_state
	if not state.paused:
		var wind_s: float = clampf(state.wind_strength, 0.0, 1.0)
		var speed_mult: float = 1.0
		if state.weather_mode == OceanState.WeatherMode.WINDY:
			speed_mult = 2.1 + wind_s * 2.2
		elif state.weather_mode == OceanState.WeatherMode.SEVERE:
			speed_mult = 2.4 + wind_s * 2.4
		else:
			speed_mult = 0.75 + wind_s * 0.95
		cloud_phase += delta * state.playback_speed * speed_mult
		world.atmosphere.set_shader_parameter("cloud_time", cloud_phase)
		world.ocean.water_material.set_shader_parameter("cloud_time", cloud_phase)
		if world.ocean.breaking_lip_material != null:
			world.ocean.breaking_lip_material.set_shader_parameter("cloud_time", cloud_phase)

	if world.quality != last_quality or state.paused != last_paused:
		sync_storm()
	exposure = 0.0 if world.current_view == 0 else 1.0
	if world.current_view == 2:
		var on_deck: Vector3 = world.ship.to_local(world.observer.global_position)
		var edge: float = maxf(absf(on_deck.x) / 4.8, absf(on_deck.z - 1.7) / 10.5)
		exposure = lerpf(0.19, 1.0, smoothstep(0.72, 1.04, edge))
	veil.visible = exposure > 0.0 and state.rain > 0.0
	if not veil.visible:
		return
	material.set_shader_parameter("exposure", exposure * (0.27 if reduced_motion else 1.0))
	material.set_shader_parameter("sim_time", state.sim_time)
	material.set_shader_parameter("wind", state.wind)
	material.set_shader_parameter("storm_intensity", storm_darkening)
	material.set_shader_parameter("daylight_factor", daylight_factor)
	material.set_shader_parameter("lightning_flash", lightning_flash)
	material.set_shader_parameter("quality", world.quality)
