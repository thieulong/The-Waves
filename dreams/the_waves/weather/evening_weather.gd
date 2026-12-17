extends CanvasLayer

const SHADER := preload("res://dreams/the_waves/shaders/evening_rain.gdshader")
const RAIN_LOOP := preload("res://dreams/the_waves/weather/light_rain.wav")

var world: Node3D
var material: ShaderMaterial
var rain_audio: AudioStreamPlayer
var exposure: float
var reduced_motion := false


func configure(city: Node3D) -> void:
	world = city
	layer = -1
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = SHADER
	veil.material = material
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rain_audio = AudioStreamPlayer.new()
	var loop: AudioStreamWAV = RAIN_LOOP.duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	rain_audio.stream = loop
	rain_audio.volume_db = -80.0
	add_child(rain_audio)
	if DisplayServer.get_name() != "headless":
		rain_audio.play()
	world.ocean_state.settings_changed.connect(sync_weather)
	sync_weather()


func sync_weather() -> void:
	var rain: float = world.ocean_state.rain
	world.coast.rain = rain
	world.coast.update_city_surfaces(world.ocean_state.sim_time)
	material.set_shader_parameter("rain", rain)
	world.rooftop.deck_material.set_shader_parameter("rain", rain)
	world.ship.geometry.deck_finish.set_shader_parameter("rain", rain)
	for glass: MeshInstance3D in world.glass.panes:
		glass.material_override.set_shader_parameter("rain", rain)


func _process(delta: float) -> void:
	if world == null:
		return
	exposure = 1.0
	if world.current_view == 0:
		exposure = 0.0
	elif world.current_view == 2:
		var on_deck: Vector3 = world.ship.to_local(world.observer.global_position)
		var edge: float = maxf(absf(on_deck.x) / 4.8, absf(on_deck.z - 1.7) / 10.5)
		exposure = lerpf(0.19, 1.0, smoothstep(0.72, 1.04, edge))
	material.set_shader_parameter("exposure", exposure * (0.27 if reduced_motion else 1.0))
	material.set_shader_parameter("sim_time", world.ocean_state.sim_time)
	material.set_shader_parameter("wind", world.ocean_state.wind)
	material.set_shader_parameter("quality", world.quality)
	var rain: float = world.ocean_state.rain
	var volume: float = -80.0 if rain <= 0.001 else lerpf(-44.0, -26.0, exposure) + linear_to_db(rain)
	rain_audio.volume_db = lerpf(rain_audio.volume_db, volume, 1.0 - exp(-delta * 5.0))
	rain_audio.pitch_scale = lerpf(0.70, 1.02, exposure)


func stop() -> void:
	rain_audio.stop()
