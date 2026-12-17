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

var base_light_energy: float = 0.31
var base_light_color: Color = Color("#d1d9ea")
var base_ambient_energy: float = 0.43
var base_fog_color: Color = Color("#778593")
var base_fog_density: float = 0.41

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

	_build_wave_spray()
	world.ocean_state.settings_changed.connect(sync_weather)
	world.ocean_state.time_changed.connect(sync_storm)
	world.ocean_state.event_changed.connect(sync_storm)
	sync_weather()
	sync_storm()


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
	var amount: float = world.ocean_state.rain
	world.coast.rain = amount
	world.coast.update_city_surfaces(world.ocean_state.sim_time)
	material.set_shader_parameter("rain", amount)
	world.rooftop.deck_material.set_shader_parameter("rain", amount)
	world.ship.geometry.deck_finish.set_shader_parameter("rain", amount)
	_sync_glass_rain()


func _sync_glass_rain() -> void:
	var amount: float = world.ocean_state.rain
	var escalated: float = clampf(amount * (1.0 + storm_darkening * 0.45), 0.0, 1.0) if amount > 0.0 else 0.0
	for glass: MeshInstance3D in world.glass.panes:
		glass.material_override.set_shader_parameter("rain", escalated)


func _compute_storm_darkening() -> float:
	var state: OceanState = world.ocean_state
	var event: TsunamiEvent = state.tsunami
	if not event.active or state.sim_time < event.start_time:
		return 0.0
	var age: float = state.sim_time - event.start_time
	var birth: float = smoothstep(0.0, TsunamiEvent.BIRTH_SECONDS, age)
	var dist_to_city: float = event.signed_distance(Vector2.ZERO, state.sim_time)
	var approach: float = smoothstep(1750.0, 40.0, dist_to_city)
	var recede_start: float = -(event.shape_parameters().w + event.speed * event.surge_duration)
	var recede_end: float = recede_start - event.speed * event.recession_duration
	var recession: float = smoothstep(recede_end, recede_start, dist_to_city)
	return clampf(birth * approach * recession, 0.0, 1.0)


func sync_storm() -> void:
	if world == null:
		return
	var state: OceanState = world.ocean_state
	var event: TsunamiEvent = state.tsunami
	storm_darkening = _compute_storm_darkening()

	world.atmosphere.set_shader_parameter("storm_darkening", storm_darkening)
	world.ocean.water_material.set_shader_parameter("storm_darkening", storm_darkening)
	material.set_shader_parameter("storm_intensity", storm_darkening)
	_sync_glass_rain()

	# Progressive stormy dusk mood & ambient darkening as the wave wall approaches.
	var light: DirectionalLight3D = world.get_node_or_null("CloudFilteredLight")
	if light != null:
		light.light_energy = lerpf(base_light_energy * 0.78, base_light_energy * 0.38, storm_darkening)
		light.light_color = base_light_color.lerp(Color("#8c9fb5"), 0.35 + storm_darkening * 0.45)
	var environment: Environment = world.world_environment.environment
	if environment != null:
		environment.ambient_light_energy = lerpf(base_ambient_energy * 0.80, base_ambient_energy * 0.48, storm_darkening)
		var dusk_fog := Color("#556372")
		var storm_fog := Color("#364351")
		environment.fog_light_color = dusk_fog.lerp(storm_fog, storm_darkening)
		environment.fog_density = lerpf(base_fog_density * 1.06, base_fog_density * 1.24, storm_darkening)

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


func _process(_delta: float) -> void:
	if world == null:
		return
	if world.quality != last_quality:
		sync_storm()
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
	material.set_shader_parameter("storm_intensity", storm_darkening)
	material.set_shader_parameter("quality", world.quality)
