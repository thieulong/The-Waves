extends Node

const WIND := preload("res://dreams/the_waves/assets/apartment_audio/window_wind.wav")
const RUSH := preload("res://dreams/the_waves/assets/apartment_audio/water_rush.wav")
const ROAD := preload("res://dreams/the_waves/assets/apartment_audio/road_murmur.wav")
const IMPACT := preload("res://dreams/the_waves/assets/apartment_audio/soft_impact.wav")

var state: OceanState
var glass: Node3D
var coast: Node3D
var rooftop: Node3D
var exposed: bool = false
var wind_player: AudioStreamPlayer
var rush_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var road_player: AudioStreamPlayer
var can_impact: bool = true
var audible: bool = false


func configure(ocean_state: OceanState, glass_interaction: Node3D, city_blockout: Node3D) -> void:
	state = ocean_state
	glass = glass_interaction
	coast = city_blockout
	wind_player = make_player(WIND, -30.0, true)
	rush_player = make_player(RUSH, -60.0, true)
	impact_player = make_player(IMPACT, -21.0, false)
	road_player = make_player(ROAD, -41.0, true)
	audible = DisplayServer.get_name() != "headless"
	if audible:
		wind_player.play()
		rush_player.play()
		road_player.play()
	state.event_changed.connect(reset_impact)


func set_rooftop_profile(on_roof: bool, roof: Node3D) -> void:
	if exposed != on_roof:
		impact_player.stop()
	exposed = on_roof
	rooftop = roof


func make_player(stream: AudioStreamWAV, level: float, loop: bool) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	var clip: AudioStreamWAV = stream.duplicate()
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = clip.data.size() / 2
	audio.stream = clip
	audio.volume_db = level
	add_child(audio)
	return audio


func reset_impact() -> void:
	if not state.tsunami.active:
		can_impact = true
		impact_player.stop()


func _process(delta: float) -> void:
	if not audible or state == null:
		return
	var wind_target: float = lerpf(-27.0, -13.0, state.wind) if exposed else lerpf(-36.0, -25.0, state.wind)
	wind_player.volume_db = lerpf(wind_player.volume_db, wind_target, 1.0 - exp(-delta * 6.0))
	var strength: float = maxf(rooftop.overflow, rooftop.contact) if exposed else glass.exterior_coverage
	var contact: float = rooftop.contact if exposed else glass.impact_strength
	var proximity: float = 0.0
	if state.tsunami.active and not state.paused:
		var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION if exposed else Vector2.ZERO
		var separation: float = state.tsunami.signed_distance(site, state.sim_time)
		proximity = (1.0 - smoothstep(0.0, 240.0, separation)) if separation > 0.0 else 0.0
		if can_impact and contact > 0.24:
			can_impact = false
			impact_player.volume_db = lerpf(-25.0, -13.0, contact) if exposed else lerpf(-28.0, -18.0, contact)
			impact_player.play()
	strength = maxf(strength, proximity * (0.52 if exposed else 0.32))
	var target: float = lerpf(-42.0, -15.0, strength) if exposed else lerpf(-57.0, -22.0, strength)
	if state.paused:
		target = -58.0
	rush_player.volume_db = lerpf(rush_player.volume_db, target, 1.0 - exp(-delta * 2.8))
	var population: float = float(coast.visible_vehicle_count) / maxf(1.0, coast.vehicle_origins.size())
	var road_target: float = -80.0 if state.paused else lerpf(-80.0, -45.0 if exposed else -39.0, population)
	road_player.volume_db = lerpf(road_player.volume_db, road_target, 1.0 - exp(-delta * 2.0))


func stop_all() -> void:
	for player: AudioStreamPlayer in [wind_player, rush_player, impact_player, road_player]:
		if is_instance_valid(player):
			player.stop()


func _exit_tree() -> void:
	stop_all()
