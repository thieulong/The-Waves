extends Node3D

signal pose_changed(carry: Transform3D)

const GEOMETRY := preload("res://the_waves/ship/ship_geometry.gd")
const CENTER := CoastalLayout.SHIP_CENTER
const FREEBOARD := 4.63
const SAMPLE_LENGTH := 18.0
const SAMPLE_BEAM := 5.6
const MAX_PITCH := 0.139626
const MAX_ROLL := 0.087266
const SAMPLE_OFFSETS := [Vector2(0, -SAMPLE_LENGTH), Vector2(0, SAMPLE_LENGTH),
	Vector2(-SAMPLE_BEAM, 0), Vector2(SAMPLE_BEAM, 0)]

var state: OceanState
var water: ShaderMaterial
var geometry: RefCounted
var local_water: float
var pitch: float
var roll: float
var impact := Vector2.ZERO
var wash: float
var wet: float
var lift_speed: float
var quality: int = 1
var last_sample: float = -1.0


func _ready() -> void:
	position = Vector3(CENTER.x, FREEBOARD, CENTER.y)
	geometry = GEOMETRY.new()
	geometry.build(self)


func configure(ocean_state: OceanState, ocean_material: ShaderMaterial) -> void:
	state = ocean_state
	water = ocean_material
	state.time_changed.connect(sync_motion)
	state.settings_changed.connect(invalidate_sample)
	state.event_changed.connect(invalidate_sample)
	sync_motion()


func invalidate_sample() -> void:
	last_sample = -1.0
	sync_motion()


func set_quality(tier: int) -> void:
	quality = tier
	for emitter: MultiMeshInstance3D in geometry.spray:
		emitter.set_quality(tier)


func spawn_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.03), to_global(Vector3(0.40, 0.97, -1.15)))


func deck_floor_at(local_pos: Vector3) -> float:
	# Twin quarterdeck stairways (x = +/-4.25, z = 10.6..15.8) ramp from y=0.0 up to y=2.45.
	if absf(absf(local_pos.x) - 4.25) <= 0.85 and local_pos.z >= 10.5 and local_pos.z <= GEOMETRY.QUARTERDECK_Z + 0.15:
		var t: float = clampf((local_pos.z - 10.6) / (GEOMETRY.QUARTERDECK_Z - 10.6), 0.0, 1.0)
		return t * GEOMETRY.QUARTERDECK_Y
	# Aft of quarterdeck break: elevated quarterdeck (y=2.45) vs enterable stern cabin below (y=0.0).
	if local_pos.z > GEOMETRY.QUARTERDECK_Z:
		return GEOMETRY.QUARTERDECK_Y if local_pos.y > 1.85 else 0.0
	# Twin forecastle stairways (x = +/-3.15, z = -18.0..-21.2) ramp from y=0.0 up to y=1.45.
	if absf(absf(local_pos.x) - 3.15) <= 0.85 and local_pos.z <= -17.9 and local_pos.z >= GEOMETRY.FORECASTLE_Z - 0.15:
		var t: float = clampf((-18.0 - local_pos.z) / (-18.0 - GEOMETRY.FORECASTLE_Z), 0.0, 1.0)
		return t * GEOMETRY.FORECASTLE_Y
	# Forward of forecastle break: raised forecastle deck (y=1.45).
	if local_pos.z < GEOMETRY.FORECASTLE_Z:
		return GEOMETRY.FORECASTLE_Y
	return 0.0


func damped_height(sample: Vector2, seconds: float) -> float:
	return state.elevation_at(sample, seconds) * 0.58 		+ state.elevation_at(sample, maxf(0.0, seconds - 0.19)) * 0.29 		+ state.elevation_at(sample, maxf(0.0, seconds - 0.42)) * 0.13


func sync_motion() -> void:
	var seconds: float = state.sim_time
	if last_sample == seconds:
		return
	last_sample = seconds
	var old_pose: Transform3D = global_transform
	var center_sample: Vector4 = state.surface_and_velocity_at(CENTER, seconds)
	local_water = center_sample.x
	lift_speed = center_sample.w
	var levels := Vector4.ZERO
	for i: int in range(SAMPLE_OFFSETS.size()):
		levels[i] = damped_height(CENTER + SAMPLE_OFFSETS[i].rotated(-CoastalLayout.SHIP_YAW), seconds)
	var mean: float = (levels.x + levels.y + (levels.z + levels.w) * 1.35) / 4.7
	pitch = clampf(atan2(levels.x - levels.y, 2.0 * SAMPLE_LENGTH), -MAX_PITCH, MAX_PITCH)
	roll = clampf(atan2(levels.w - levels.z, 2.0 * SAMPLE_BEAM), -MAX_ROLL, MAX_ROLL)
	var frame := Basis(Vector3.UP, CoastalLayout.SHIP_YAW) * Basis.from_euler(Vector3(pitch, 0.0, roll))
	# Only vertical travel is free. Maintain draft without horizontally towing the hull
	# into the quay, while providing a modest reserve as the narrow wave front arrives.
	var deck_y: float = maxf(mean + FREEBOARD, center_sample.x + 2.78)
	global_transform = Transform3D(frame, Vector3(CENTER.x, deck_y, CENTER.y))
	update_contact(seconds, deck_y, frame)
	if not old_pose.is_equal_approx(global_transform):
		pose_changed.emit(global_transform * old_pose.affine_inverse())


func update_contact(seconds: float, deck_y: float, frame: Basis) -> void:
	var side_force := Vector2.ZERO
	wash = 0.0
	wet = 0.0
	if state.tsunami.active:
		for i: int in range(2):
			var side: float = -1.0 if i == 0 else 1.0
			var sample: Vector2 = CENTER + Vector2(side * 7.25, -6.0).rotated(-CoastalLayout.SHIP_YAW)
			var local: Vector4 = state.surface_and_velocity_at(sample, seconds)
			var hull_normal: Vector2 = Vector2.RIGHT.rotated(-CoastalLayout.SHIP_YAW)
			var flow: Vector2 = state.horizontal_flow_at(sample, seconds)
			var incidence: float = lerpf(absf(state.tsunami.local_direction(sample, seconds).dot(hull_normal)),
				absf(flow.normalized().dot(hull_normal)), 0.30)
			var rise: float = smoothstep(0.17, 5.1, local.w) * (0.85 + incidence * 0.32)
			var head: float = smoothstep(0.4, 13.0, local.x - state.sea_level)
			var near_hull: float = smoothstep(-6.0, -1.0, local.x - deck_y)
			side_force[i] = clampf(rise * 0.90 + head * near_hull * 0.27, 0.0, 1.0)
		wash = smoothstep(0.40, 0.88, maxf(side_force.x, side_force.y)) * 0.76
		var distance: float = state.tsunami.signed_distance(CENTER, seconds)
		var local_age: float = -distance / state.tsunami.speed
		var historical_crest: float = state.elevation_at(CENTER, seconds - local_age)
		var soaked: float = smoothstep(8.0, 26.0, historical_crest)
		wet = maxf(wash, soaked * smoothstep(-0.8, 6.0, local_age)
			* (1.0 - smoothstep(68.0, 155.0, local_age)) * 0.52)
	impact = side_force
	water.set_shader_parameter("vessel_center", Vector4(CENTER.x, deck_y, CENTER.y, 1.0))
	water.set_shader_parameter("vessel_yaw", CoastalLayout.SHIP_YAW)
	water.set_shader_parameter("vessel_plane", Vector2(-frame.y.x, -frame.y.z) / maxf(frame.y.y, 0.85))
	water.set_shader_parameter("vessel_impact", impact)
	var deck_flow: Vector2 = state.horizontal_flow_at(CENTER, seconds).rotated(CoastalLayout.SHIP_YAW)
	var rain_var: Variant = state.get("rain_intensity")
	var current_rain: float = float(rain_var) if rain_var != null else state.rain
	var combined_wet: float = maxf(wet, current_rain * 0.46)
	geometry.update_water(seconds, impact * (0.78 if quality == 0 else 1.0), wash,
		combined_wet, deck_flow)
	var wind_var: Variant = state.get("wind_strength")
	var raw_wind: float = float(wind_var) if wind_var != null else state.wind
	var mode_var: Variant = state.get("weather_mode")
	var weather_mode: int = int(mode_var) if mode_var != null else 1
	var mode_wind_mult: float
	var gust_amp: float
	var gust_freq: float
	match weather_mode:
		0: # Clear: gentle coastal breeze
			mode_wind_mult = 0.45
			gust_amp = 0.0
			gust_freq = 0.55
		2: # Windy: strong gusts
			mode_wind_mult = 1.65
			gust_amp = 0.34
			gust_freq = 1.20
		3: # Severe: violent storm
			mode_wind_mult = 2.30
			gust_amp = 0.72
			gust_freq = 1.95
		_: # Rainy (default): steady coastal wind
			mode_wind_mult = 1.0
			gust_amp = 0.08
			gust_freq = 0.85
	var weather_gust: float = (0.5 + 0.5 * sin(seconds * gust_freq + sin(seconds * 0.47))) * gust_amp
	var dynamic_wind: float = clampf(raw_wind * mode_wind_mult, 0.08, 2.4)
	var storm_gust: float = clampf(maxf(impact.x, impact.y) * 0.85
		+ smoothstep(260.0, -20.0, state.tsunami.signed_distance(CENTER, seconds)) * (0.65 if state.tsunami.active else 0.0)
		+ weather_gust, 0.0, 1.55)
	geometry.update_sails(seconds, dynamic_wind, storm_gust, combined_wet)
	geometry.update_lanterns(seconds, pitch, roll, lift_speed, impact + Vector2.ONE * (weather_gust * 0.45))
