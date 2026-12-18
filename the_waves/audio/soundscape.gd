extends Node3D

const ASSETS := "res://the_waves/assets/soundscape/"
const WIND := preload(ASSETS + "exposed-wind.wav")
const RAIN := preload(ASSETS + "roof-rain.wav")
const GLASS_RAIN := preload(ASSETS + "window-rain.wav")
const ROAD := preload(ASSETS + "city-traffic.wav")
const SURF := preload(ASSETS + "breaking-surf.wav")
const RUNOFF := preload(ASSETS + "runoff.wav")
const RIGGING := preload(ASSETS + "rigging.wav")
const RUMBLE := preload(ASSETS + "wave-rumble.wav")
const SIREN := preload(ASSETS + "coastal-siren.wav")
const IMPACT := preload("res://the_waves/assets/apartment_audio/soft_impact.wav")
const CREAK := preload("res://the_waves/assets/ship_audio/timber_creak.wav")
const ENVIRONMENT_BUS := &"Environment"
const WATER_BUS := &"Water Effects"
const SILENCE := -80.0

var world: Node3D
var state: OceanState
var rooftop: Node3D
var vessel: Node3D
var aboard := false
var exposed := false
var location: int
var audible: bool
var wind_player: AudioStreamPlayer
var rain_player: AudioStreamPlayer
var glass_player: AudioStreamPlayer
var road_player: AudioStreamPlayer
var rigging_player: AudioStreamPlayer
var siren_player: AudioStreamPlayer
var thunder_player: AudioStreamPlayer
var surf_player: AudioStreamPlayer3D
var rush_player: AudioStreamPlayer3D
var rumble_player: AudioStreamPlayer3D
var runoff_player: AudioStreamPlayer3D
var hull_player: AudioStreamPlayer3D
var creak_player: AudioStreamPlayer3D
var impact_players: Array[AudioStreamPlayer3D] = []
var environment_filter: AudioEffectLowPassFilter
var effects_filter: AudioEffectLowPassFilter
var last_impact := PackedFloat64Array([-20.0, -20.0, -20.0, -20.0])
var last_creak: float = -20.0
var exposure: float
var approach: float
var local_rush: float
var local_runoff: float
var siren_level: float = 0.0
var siren_enabled: bool = true
var weather_mode: int = 1
var wind_strength: float = 0.45
var thunder_level: float = 0.0
var prev_lightning: float = 0.0
var thunder_cooldown: float = 0.0
var submersion: float = 0.0


func configure(city: Node3D) -> void:
	world = city
	state = world.ocean_state
	audible = DisplayServer.get_name() != "headless"
	wind_player = layer(WIND)
	rain_player = layer(RAIN)
	glass_player = layer(GLASS_RAIN)
	road_player = layer(ROAD)
	rigging_player = layer(RIGGING)
	siren_player = event_layer(SIREN)
	thunder_player = event_layer(RUMBLE)
	thunder_player.pitch_scale = 0.44
	surf_player = spatial_layer(SURF, 34.0)
	rush_player = spatial_layer(SURF, 24.0)
	rush_player.pitch_scale = 0.72
	rumble_player = spatial_layer(RUMBLE, 56.0)
	runoff_player = spatial_layer(RUNOFF, 12.0)
	hull_player = spatial_layer(RUNOFF, 13.0)
	hull_player.pitch_scale = 0.88
	creak_player = spatial_layer(CREAK, 11.0, false)
	for index: int in range(2):
		impact_players.append(spatial_layer(IMPACT, 18.0, false))
	environment_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index(ENVIRONMENT_BUS), 0)
	effects_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index(WATER_BUS), 0)
	state.event_changed.connect(reset_impact)


func set_location_profile(index: int, roof: Node3D, ship: Node3D) -> void:
	location = index
	exposed = index == 1
	aboard = index == 2
	rooftop = roof
	vessel = ship


func set_siren_enabled(enabled: bool) -> void:
	siren_enabled = enabled
	if not siren_enabled:
		siren_level = 0.0
		if is_instance_valid(siren_player):
			siren_player.stop()
			siren_player.volume_db = SILENCE


func set_weather_mode(mode: int) -> void:
	weather_mode = clampi(mode, 0, 3)


func set_wind_strength(strength: float) -> void:
	wind_strength = clampf(strength, 0.0, 1.0)


func loop_stream(source: AudioStreamWAV) -> AudioStreamWAV:
	var clip: AudioStreamWAV = source.duplicate()
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	return clip


func layer(source: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = loop_stream(source)
	player.bus = ENVIRONMENT_BUS
	player.volume_db = SILENCE
	add_child(player)
	if audible:
		player.play()
	return player


func event_layer(source: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = loop_stream(source)
	player.bus = ENVIRONMENT_BUS
	player.volume_db = SILENCE
	add_child(player)
	return player


func spatial_layer(source: AudioStreamWAV, scale: float, loop: bool = true) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = loop_stream(source) if loop else source
	player.bus = WATER_BUS
	player.volume_db = SILENCE
	player.unit_size = scale
	player.max_distance = 155.0
	player.max_polyphony = 1
	player.panning_strength = 0.77
	add_child(player)
	if audible and loop:
		player.play(7.0 if source == SURF and is_instance_valid(surf_player) else 0.0)
	return player


func reset_impact() -> void:
	if state.tsunami.active:
		if _is_siren_allowed() and audible and not state.paused and not world.controls_blocked and is_instance_valid(siren_player):
			siren_player.volume_db = SILENCE
			siren_player.play(0.0)
		return
	last_impact.fill(-20.0)
	last_creak = -20.0
	siren_level = 0.0
	thunder_level = 0.0
	prev_lightning = 0.0
	thunder_cooldown = 0.0
	submersion = 0.0
	if is_instance_valid(siren_player):
		siren_player.stop()
		siren_player.volume_db = SILENCE
	if is_instance_valid(thunder_player):
		thunder_player.stop()
		thunder_player.volume_db = SILENCE
	for player: AudioStreamPlayer3D in impact_players:
		player.stop()
	creak_player.stop()


func _is_siren_allowed() -> bool:
	if not siren_enabled:
		return false
	if state != null and "siren_enabled" in state:
		return bool(state.get("siren_enabled"))
	return true


func _process(delta: float) -> void:
	if state == null or rooftop == null or vessel == null:
		return
	var weight: float = 1.0 - exp(-delta * 3.8)
	var open_air: float = 1.0 if exposed else (0.0 if not aboard else 0.26 + world.weather.exposure * 0.69)
	exposure = lerpf(exposure, open_air, weight)
	var menu_gain: float = -8.0 if world.controls_blocked else 0.0
	var active_mode: int = int(state.get("weather_mode")) if "weather_mode" in state else weather_mode
	var active_wind_strength: float = float(state.get("wind_strength")) if "wind_strength" in state else wind_strength
	var rain: float = state.rain
	var effective_rain: float = rain
	var effective_wind: float = state.wind
	var target_wind_pitch: float = 1.0
	match active_mode:
		0: # Clear: zero rain audio, gentle breeze
			effective_rain = 0.0
			effective_wind = lerpf(0.08, 0.24, active_wind_strength)
			target_wind_pitch = 0.92
		1: # Rainy: rain scaled by rain + wind scaled by wind_strength
			effective_rain = rain
			effective_wind = lerpf(0.22, 0.88, active_wind_strength)
			target_wind_pitch = lerpf(0.95, 1.06, active_wind_strength)
		2: # Windy: zero rain, strong howling wind scaled by wind_strength
			effective_rain = 0.0
			effective_wind = lerpf(0.55, 1.38, active_wind_strength)
			target_wind_pitch = lerpf(1.02, 1.22, active_wind_strength)
		3: # Severe: torrential rain + howling gale
			effective_rain = clampf(maxf(rain, 0.65) * 1.25, 0.0, 1.35)
			effective_wind = lerpf(0.85, 1.60, active_wind_strength)
			target_wind_pitch = lerpf(1.06, 1.26, active_wind_strength)
	var population: float = float(world.coast.visible_vehicle_count) / maxf(1.0, world.coast.vehicle_origins.size())
	var target_submersion: float = 0.0
	if exposed and state.tsunami.active and "submersion" in rooftop:
		target_submersion = clampf(float(rooftop.submersion), 0.0, 1.0)
	var sub_weight: float = 1.0 - exp(-delta * (10.5 if target_submersion > submersion else 4.5))
	submersion = lerpf(submersion, target_submersion, sub_weight)
	var sub_air_duck: float = -18.0 * submersion
	wind_player.pitch_scale = lerpf(wind_player.pitch_scale, target_wind_pitch, weight)
	fade(wind_player, lerpf(-25.0, -17.0, exposure) + linear_to_db(maxf(0.03, effective_wind)) + menu_gain + sub_air_duck, weight)
	fade(rain_player, gain(effective_rain * (0.19 if aboard else exposure), -21.5) + menu_gain + sub_air_duck, weight)
	fade(glass_player, gain(effective_rain * ((1.0 - exposure) if not aboard else 0.65), -16.0) + menu_gain, weight)
	fade(road_player, gain(population, (-43.0 if aboard else lerpf(-32.0, -26.0, exposure))) + menu_gain + sub_air_duck, weight)
	fade(rigging_player, (-29.0 + menu_gain) if aboard else SILENCE, weight)
	update_distant_thunder(delta, active_mode, weight, menu_gain, sub_air_duck)

	var eye: Vector3 = world.observer.camera.global_position
	var site := Vector2(eye.x, eye.z)
	var time: float = state.sim_time
	var flow: Vector2 = state.horizontal_flow_at(site, time)
	var heading: Vector2 = state.tsunami.direction()
	var distance: float = state.tsunami.signed_distance(site, time)
	var since: float = -distance / state.tsunami.speed
	var recession: float = state.tsunami.width / state.tsunami.speed + state.tsunami.surge_duration
	var event_gain: float = 1.0 if state.tsunami.active and not state.paused else 0.0
	var local_water: Vector4 = state.surface_and_velocity_at(site, time)
	var contact: float = world.glass.impact_strength
	var wet: float = world.glass.exterior_coverage
	var draining: float = clampf((world.glass.peak_wet_mark - ApartmentLayout.FLOOR) / ApartmentLayout.HEIGHT, 0.0, 1.0)
	if exposed:
		contact = rooftop.contact
		wet = rooftop.overflow
		draining = rooftop.wetness
	elif aboard:
		contact = maxf(vessel.impact.x, vessel.impact.y)
		wet = maxf(vessel.wash, smoothstep(0.5, 27.0, vessel.local_water))
		draining = vessel.wet

	approach = (1.0 - smoothstep(38.0, 470.0, distance)) * smoothstep(-4.0, 24.0, distance) * event_gain
	local_rush = event_gain * maxf(maxf(wet, contact), smoothstep(1.0, 10.0, flow.length()) * 0.63)
	local_runoff = event_gain * maxf(draining * smoothstep(2.0, 28.0, since) * (1.0 - wet * 0.68),
		smoothstep(recession - 5.0, recession + 21.0, since) * smoothstep(0.2, 8.0, local_water.x) * 0.55)
	var surf_offset: float = 13.0 + clampf(distance * 0.11, 0.0, 65.0)
	surf_player.global_position = eye - Vector3(heading.x, 0.12, heading.y) * (48.0 if not aboard else 29.0)
	rush_player.global_position = eye - Vector3(heading.x, 0.083, heading.y) * surf_offset
	rumble_player.global_position = rush_player.global_position - Vector3(heading.x, 0.0, heading.y) * 17.0
	var drainage_point: Vector3 = vessel.to_global(Vector3(6.0, 0, 4.0)) if aboard else (
		rooftop.global_position + Vector3(4.8, 0.0, -8.5) if exposed else Vector3(-1.0, ApartmentLayout.FLOOR, -3.05))
	runoff_player.global_position = drainage_point
	hull_player.global_position = vessel.to_global(Vector3(6.78, -2.9, -4.0))
	fade(surf_player, lerpf(-39.0, -24.0, exposure) + menu_gain + sub_air_duck * 0.65, weight)
	fade(rush_player, gain(maxf(maxf(approach * 0.60, local_rush), submersion * event_gain * 0.92), lerpf(-15.0, -5.5, exposure)), weight)
	var rumble_drive: float = maxf(maxf(approach, contact * event_gain * 0.71), submersion * event_gain * 1.0)
	var rumble_peak_db: float = lerpf(-14.5, -5.0, submersion)
	fade(rumble_player, gain(rumble_drive, rumble_peak_db), weight)
	rush_player.pitch_scale = lerpf(0.72, 0.46, submersion)
	rumble_player.pitch_scale = lerpf(1.0, 0.68, submersion)
	fade(runoff_player, gain(local_runoff, lerpf(-29.0, -21.0, exposure)), weight)
	fade(hull_player, lerpf(-32.0, -14.0, local_rush) + menu_gain if aboard else SILENCE, weight)
	update_coastal_siren(time, distance, event_gain, weight, menu_gain)
	var target_env_cutoff: float = lerpf(1400.0, 14000.0, exposure)
	target_env_cutoff = lerpf(target_env_cutoff, 260.0, submersion)
	environment_filter.cutoff_hz = lerpf(environment_filter.cutoff_hz, target_env_cutoff, maxf(weight, sub_weight))
	var event_cutoff: float = lerpf(810.0, 12000.0, exposure)
	event_cutoff = lerpf(320.0, event_cutoff, 1.0 - approach * 0.58)
	event_cutoff = lerpf(event_cutoff, 230.0, submersion)
	effects_filter.cutoff_hz = lerpf(effects_filter.cutoff_hz, event_cutoff, maxf(weight, sub_weight))
	if audible and event_gain > 0.0:
		play_impacts(time, contact, eye, heading)


func update_distant_thunder(delta: float, active_mode: int, weight: float, menu_gain: float, sub_air_duck: float) -> void:
	if not is_instance_valid(thunder_player):
		return
	thunder_cooldown = maxf(0.0, thunder_cooldown - delta)
	var lightning: float = 0.0
	if "lightning_flash" in state:
		lightning = float(state.get("lightning_flash"))
	elif world.weather != null and "lightning_flash" in world.weather:
		lightning = float(world.weather.lightning_flash)
	if active_mode == 3 and not state.paused and not world.controls_blocked:
		if lightning > 0.18 and prev_lightning <= 0.18 and thunder_cooldown <= 0.0:
			thunder_level = maxf(thunder_level, clampf(0.45 + lightning * 0.55, 0.0, 1.0))
			thunder_cooldown = 1.6
			if audible:
				thunder_player.pitch_scale = lerpf(0.38, 0.52, clampf(lightning, 0.0, 1.0))
				if not thunder_player.playing:
					thunder_player.play(0.0)
	prev_lightning = lightning
	thunder_level = maxf(0.0, thunder_level - delta * 0.28)
	if thunder_level > 0.01 and not state.paused and not world.controls_blocked:
		var target_db: float = gain(thunder_level, lerpf(-22.0, -11.5, exposure)) + menu_gain + sub_air_duck
		fade(thunder_player, target_db, weight)
	else:
		fade(thunder_player, SILENCE, weight)
		if thunder_player.playing and thunder_player.volume_db < -72.0:
			thunder_player.stop()


func update_coastal_siren(time: float, distance: float, event_gain: float, weight: float, menu_gain: float) -> void:
	if not is_instance_valid(siren_player):
		return
	if not _is_siren_allowed() or event_gain <= 0.0 or world.controls_blocked:
		siren_level = 0.0
		if siren_player.playing:
			siren_player.stop()
		siren_player.volume_db = SILENCE
		return
	var age: float = time - state.tsunami.start_time
	if age < 0.0:
		siren_level = 0.0
		if siren_player.playing:
			siren_player.stop()
		siren_player.volume_db = SILENCE
		return
	var onset: float = smoothstep(0.0, 2.5, age)
	var distance_fade: float = smoothstep(45.0, 420.0, distance)
	var roar_duck: float = 1.0 - clampf(approach * 0.65 + local_rush * 1.1, 0.0, 1.0)
	siren_level = event_gain * onset * distance_fade * roar_duck
	if siren_level > 0.002:
		if audible and not siren_player.playing:
			var cycle_len: float = maxf(0.1, siren_player.stream.get_length())
			siren_player.play(fmod(age, cycle_len))
		var target_db: float = gain(siren_level, lerpf(-23.5, -14.5, exposure)) + menu_gain
		fade(siren_player, target_db, weight)
	else:
		fade(siren_player, SILENCE, weight)
		if siren_player.playing and siren_player.volume_db < -72.0:
			siren_player.stop()


func play_impacts(time: float, contact: float, eye: Vector3, heading: Vector2) -> void:
	if aboard:
		for index: int in range(2):
			var side: float = -1.0 if index == 0 else 1.0
			var at: Vector3 = vessel.to_global(Vector3(side * 8.1, -1.3, -4.0))
			fire_impact(index, index + 2, vessel.impact[index], at, time, 0.71 + index * 0.07)
		if contact > 0.39 and time - last_creak > 4.0:
			last_creak = time
			creak_player.global_position = vessel.to_global(Vector3(-3.3, 1.3, 3.0))
			creak_player.volume_db = gain(contact, -17.0)
			creak_player.play()
	else:
		var origin: Vector3 = eye - Vector3(heading.x, 0.19, heading.y) * (10.0 if exposed else 4.0)
		fire_impact(0, location, contact, origin, time, 0.87 if exposed else 1.03)


func fire_impact(player_index: int, slot: int, strength: float, at: Vector3, time: float, pitch: float) -> void:
	if strength < 0.42 or time - last_impact[slot] < 5.5:
		return
	last_impact[slot] = time
	var player: AudioStreamPlayer3D = impact_players[player_index]
	player.global_position = at
	player.pitch_scale = pitch
	player.volume_db = gain(strength, -8.0)
	player.play()


func gain(amount: float, full: float) -> float:
	return full + linear_to_db(amount) if amount > 0.001 else SILENCE


func fade(player: Node, target: float, weight: float) -> void:
	player.volume_db = lerpf(player.volume_db, maxf(SILENCE, target), weight)


func stop_all() -> void:
	for player: Node in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()


func _exit_tree() -> void:
	stop_all()
