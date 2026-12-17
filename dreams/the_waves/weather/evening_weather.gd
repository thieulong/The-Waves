extends CanvasLayer

const SHADER := preload("res://dreams/the_waves/shaders/evening_rain.gdshader")

var world: Node3D
var veil: ColorRect
var material: ShaderMaterial
var exposure: float
var reduced_motion := false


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
	world.ocean_state.settings_changed.connect(sync_weather)
	sync_weather()


func sync_weather() -> void:
	var amount: float = world.ocean_state.rain
	world.coast.rain = amount
	world.coast.update_city_surfaces(world.ocean_state.sim_time)
	material.set_shader_parameter("rain", amount)
	world.rooftop.deck_material.set_shader_parameter("rain", amount)
	world.ship.geometry.deck_finish.set_shader_parameter("rain", amount)
	for glass: MeshInstance3D in world.glass.panes:
		glass.material_override.set_shader_parameter("rain", amount)


func _process(_delta: float) -> void:
	if world == null:
		return
	exposure = 0.0 if world.current_view == 0 else 1.0
	if world.current_view == 2:
		var on_deck: Vector3 = world.ship.to_local(world.observer.global_position)
		var edge: float = maxf(absf(on_deck.x) / 4.8, absf(on_deck.z - 1.7) / 10.5)
		exposure = lerpf(0.19, 1.0, smoothstep(0.72, 1.04, edge))
	veil.visible = exposure > 0.0 and world.ocean_state.rain > 0.0
	if not veil.visible:
		return
	material.set_shader_parameter("exposure", exposure * (0.27 if reduced_motion else 1.0))
	material.set_shader_parameter("sim_time", world.ocean_state.sim_time)
	material.set_shader_parameter("wind", world.ocean_state.wind)
	material.set_shader_parameter("quality", world.quality)
