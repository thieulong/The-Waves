extends Node

const WIND := preload("res://dreams/the_waves/assets/apartment_audio/window_wind.wav")
const RUSH := preload("res://dreams/the_waves/assets/apartment_audio/water_rush.wav")
const IMPACT := preload("res://dreams/the_waves/assets/apartment_audio/soft_impact.wav")

var state: OceanState
var glass: Node3D
var wind_player: AudioStreamPlayer
var rush_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var can_impact: bool = true
var audible: bool = false


func configure(ocean_state: OceanState, glass_interaction: Node3D) -> void:
	state = ocean_state
	glass = glass_interaction
	wind_player = make_player(WIND, -30.0, true)
	rush_player = make_player(RUSH, -60.0, true)
	impact_player = make_player(IMPACT, -21.0, false)
	audible = DisplayServer.get_name() != "headless"
	if audible:
		wind_player.play()
		rush_player.play()
	state.event_changed.connect(reset_impact)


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
	wind_player.volume_db = lerpf(-36.0, -25.0, state.wind)
	var proximity: float = 0.0
	if state.tsunami.active and not state.paused:
		var separation: float = state.tsunami.signed_distance(Vector2.ZERO, state.sim_time)
		proximity = (1.0 - smoothstep(0.0, 240.0, separation)) if separation > 0.0 else 0.0
		if can_impact and glass.impact_strength > 0.24:
			can_impact = false
			impact_player.volume_db = lerpf(-28.0, -18.0, glass.impact_strength)
			impact_player.play()
	var strength: float = maxf(proximity * 0.32, glass.exterior_coverage)
	var target: float = lerpf(-57.0, -22.0, strength) if not state.paused else -58.0
	rush_player.volume_db = lerpf(rush_player.volume_db, target, 1.0 - exp(-delta * 2.8))


func stop_all() -> void:
	for player: AudioStreamPlayer in [wind_player, rush_player, impact_player]:
		if is_instance_valid(player):
			player.stop()


func _exit_tree() -> void:
	stop_all()
