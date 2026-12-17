extends SceneTree

const STUDIO_SCENE := preload("res://dreams/the_waves/apartment/apartment.tscn")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://dreams/the_waves/scenes/the_waves.tscn",
		"The Waves menu is the default project entry")
	var apartment: Node3D = STUDIO_SCENE.instantiate()
	root.add_child(apartment)
	await create_timer(0.38).timeout
	test_room(apartment)
	test_city_layout(apartment)
	test_shared_event(apartment)
	test_traffic(apartment)
	if DisplayServer.get_name() != "headless":
		await test_first_person(apartment)
		await test_dry_rendering(apartment)
	check(ResourceLoader.exists("res://laboratories/foundation/foundation.tscn")
		and ResourceLoader.exists("res://laboratories/ocean/ocean_lab.tscn"),
		"foundation and ocean/tsunami laboratory scenes are available")
	apartment.soundscape.stop_all()
	await create_timer(0.08).timeout
	if failures == 0:
		print("PASS: apartment smoke test")
	quit(1 if failures > 0 else 0)


func test_room(apartment: Node3D) -> void:
	var observer: CharacterBody3D = apartment.observer
	check(observer.is_on_floor() and observer.global_position.distance_to(ApartmentLayout.SPAWN) < 0.035,
		"observer spawns beside the bed on the level 11 carpet")
	check(is_equal_approx(observer.camera.global_position.y - ApartmentLayout.FLOOR, 1.60)
		or absf(observer.camera.global_position.y - ApartmentLayout.FLOOR - 1.60) < 0.012,
		"standing eye height is about 1.60 m above the carpet")
	var horizontal: Vector3 = -observer.global_basis.z
	check(horizontal.dot(Vector3.RIGHT) > 0.999, "spawn faces the residential view at +X")
	var space: PhysicsDirectSpaceState3D = apartment.get_world_3d().direct_space_state
	for index: int in range(ApartmentLayout.WALLS.size()):
		var wall: Vector3 = ApartmentLayout.WALLS[index]
		var from := Vector3(0.0, ApartmentLayout.FLOOR + 1.70, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(from, from + wall * 5.0)
		ray.exclude = [observer.get_rid()]
		var blocked: Dictionary = space.intersect_ray(ray)
		check(not blocked.is_empty() and absf(from.distance_to(blocked.position) - 3.0) < 0.065,
			"%s window has a full-height collider on the expected bearing" % ApartmentLayout.WINDOW_NAMES[index])
	check(apartment.studio.windows.size() == 3 and apartment.coast.vehicle_origins.size() == 30,
		"three glass walls and six populated traffic lanes")
	check(not apartment.hud_visible and not apartment.panel.visible,
		"apartment launches with the HUD and controls hidden")
	check(has_above_water_environment(apartment), "dry interior starts without underwater fog")
	var audio: Node = apartment.soundscape
	check(audio.wind_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and audio.rush_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"wind and muffled rush loops are loaded")
	if DisplayServer.get_name() != "headless":
		check(audio.wind_player.playing and audio.rush_player.playing, "graphical run starts the wind and rush loops")


func test_city_layout(apartment: Node3D) -> void:
	var coast: Node3D = apartment.coast
	var river_open: bool = true
	for z: float in [-901.0, -857.0, -665.0, -432.0]:
		var section: Vector2 = CoastalLayout.river_section(z)
		river_open = river_open and not covers(coast.land_footprints, Vector2(section.x, z))
		river_open = river_open and covers(coast.land_footprints, Vector2(section.x - section.y - 6.0, z))
	check(river_open and covers(coast.land_footprints, Vector2(-282.0, -380.0))
		and CoastalLayout.river_section(-645.0).x < -380.0,
		"curved river connects to the distant harbour with continuous banks and an inland head")
	var coastal_landmarks: int = 0
	var coastal_gap: bool = true
	for tower: Vector3 in CoastalLayout.COASTAL_TOWERS:
		coastal_gap = coastal_gap and (tower.x < -103.0 or tower.x > 53.0)
		if tower.z >= 150.0 and tower.z <= 200.0 and tower.y < -850.0:
			coastal_landmarks += 1
	check(coastal_gap and coastal_landmarks >= 2, "coastal skyline frames a low wave approach corridor")
	var city_dry: bool = true
	var state: OceanState = apartment.ocean_state
	# Bound each ordinary component at the top of the supported swell slider.
	var max_swell: float = state.amplitudes.dot(Vector4.ONE + 0.25 * state.steepness) * 1.8
	for x: int in range(-190, 200, 11):
		for z: int in range(-900, 175, 11):
			city_dry = city_dry and covers(coast.land_footprints, Vector2(x, z))
	check(city_dry and CoastalLayout.GROUND_Y > state.sea_level + max_swell
		and CoastalLayout.COAST_Z <= -800.0 and not covers(coast.land_footprints, Vector2(0, -920)),
		"continuous mainland keeps the apartment and nearby streets above ordinary water")
	var connected: bool = true
	for x: float in [-183.0, -113.0, -54.0, 79.0, 114.0, 159.0]:
		for z: int in range(-360, 460, 2):
			connected = connected and covers(coast.street_footprints, Vector2(x, z))
	for x: int in range(-240, 355, 2):
		for z: float in [-370.0, 470.0]:
			connected = connected and covers(coast.street_footprints, Vector2(x, z))
	var replaced: bool = true
	for x: float in CoastalLayout.RESIDENTIAL_GREENS:
		for z: int in range(-365, 464, 2):
			replaced = replaced and not covers(coast.street_footprints, Vector2(x, z))
	check(replaced, "park corridors replace only the two untrafficked parallel roads")
	var overlaps: bool = false
	for i: int in range(coast.street_footprints.size()):
		for j: int in range(i + 1, coast.street_footprints.size()):
			var first: Rect2 = coast.street_footprints[i]
			var second: Rect2 = coast.street_footprints[j]
			overlaps = overlaps or first.intersection(second).get_area() > 0.004
	check(connected and not overlaps and CoastalLayout.STREET_Y > CoastalLayout.GROUND_Y,
		"local streets form connected intersections without overlapping asphalt")
	state.reset()
	state.trigger_tsunami()
	var coast_arrival: float = inundation_time(state, CoastalLayout.COAST_Z + 8.0)
	var middle_arrival: float = inundation_time(state, -440.0)
	var apartment_arrival: float = inundation_time(state, 0.0)
	print("Street water arrival, coast / middle / apartment: %.1f / %.1f / %.1f s" % [
		coast_arrival, middle_arrival, apartment_arrival])
	check(coast_arrival >= 30.0 and coast_arrival + 15.0 < middle_arrival
		and middle_arrival + 15.0 < apartment_arrival,
		"shared water progressively covers coastal, middle and inland streets")
	state.reset()
	var signs: int = 0
	for child: Node in coast.get_children():
		if child is Label3D and not child.text.is_empty():
			signs += 1
	check(signs >= 12, "both commercial districts have authored shop signs")
	check(coast.canopy_material != null and coast.asphalt != null,
		"city foliage and asphalt materials are present")


func covers(footprints: Array[Rect2], point: Vector2) -> bool:
	for footprint: Rect2 in footprints:
		if footprint.grow(0.0005).has_point(point):
			return true
	return false


func inundation_time(state: OceanState, z: float) -> float:
	for step: int in range(180):
		var seconds: float = step * 0.5
		if state.elevation_at(Vector2(0.0, z), seconds) > CoastalLayout.STREET_Y:
			return seconds
	return -1.0


func has_above_water_environment(apartment: Node3D) -> bool:
	var environment: Environment = apartment.world_environment.environment
	return environment.fog_mode == Environment.FOG_MODE_DEPTH and environment.fog_sky_affect == 0.0


func test_shared_event(apartment: Node3D) -> void:
	var state: OceanState = apartment.ocean_state
	var glass: Node3D = apartment.glass
	var material: ShaderMaterial = apartment.ocean.material_override
	var origin := Vector2.ZERO
	var dry_bounds: Vector4 = material.get_shader_parameter("dry_room_bounds")
	check(material.get_shader_parameter("dry_room_enabled") and dry_bounds.is_equal_approx(Vector4(-3, -3, 3, 3)),
		"shared water mesh receives the exact room exclusion footprint")
	for offset: float in [0.12, 0.93, 2.85]:
		var elevation: float = ApartmentLayout.FLOOR + offset
		check(ApartmentLayout.excludes_water(Vector3(2.75, elevation, -2.75))
			and ApartmentLayout.excludes_water(Vector3(0.0, elevation, 0.0))
			and not ApartmentLayout.excludes_water(Vector3(0.0, elevation, -3.1)),
			"dry volume has a clear exterior boundary at y = %.2f m" % elevation)
	apartment.reset_lab()
	check(is_equal_approx(state.tsunami.surge_height, ApartmentLayout.SURGE),
		"apartment scenario restores its 33.93 m surge preset")
	# Semantic trigger checks are repeated graphically via real queued InputEvents.
	state.trigger_tsunami()
	state.paused = true
	state.sim_time = 7.0
	state.time_changed.emit()
	check(state.tsunami.active and glass.exterior_coverage == 0.0 and glass.impact_strength == 0.0,
		"distant event leaves the windows dry")
	var most_impact: float = 0.0
	for sample: int in range(20):
		state.sim_time = 78.40 + sample * 0.07
		state.time_changed.emit()
		most_impact = maxf(most_impact, glass.impact_strength)
	check(most_impact > 0.52, "rising surface drives near-glass impact")
	state.sim_time = 80.0
	state.time_changed.emit()
	var crest: float = state.elevation_at(origin, state.sim_time)
	check(crest > 39.0 and glass.exterior_coverage > 0.99
		and has_above_water_environment(apartment),
		"crest covers all glazing while the indoor camera stays dry")
	var sum_coverage: float = 0.0
	var low: float = 1.0
	var high: float = 0.0
	for sample: int in range(21):
		state.sim_time = 90.0 + sample * 0.75
		state.time_changed.emit()
		var coverage: float = glass.exterior_coverage
		sum_coverage += coverage
		low = minf(low, coverage)
		high = maxf(high, coverage)
	var mean_coverage: float = sum_coverage / 21.0
	print("Sustained mean glass coverage: %.1f%%, range %.1f–%.1f%%, peak impact %.3f" % [
		mean_coverage * 100, low * 100, high * 100, most_impact])
	check(mean_coverage > 0.24 and mean_coverage < 0.37 and high - low > 0.08,
		"sustained water averages roughly one-third coverage with natural swell variation")
	var shoulder_end: float = 80.0 + state.tsunami.shape_parameters().w / state.tsunami.speed
	check(is_equal_approx(state.tsunami.crest_height, ApartmentLayout.CREST)
		and is_equal_approx(state.tsunami.surge_duration, 65.0)
		and is_equal_approx(state.tsunami.recession_duration, 120.0)
		and absf(state.elevation_at(origin, shoulder_end + 62.0) - ApartmentLayout.SURGE) < 1.0,
		"40 m crest and the 65 s surge plateau use the shared event sampler")
	var found_residual: bool = false
	for step: int in range(244):
		state.sim_time = 105.0 + step * 0.25
		state.time_changed.emit()
		found_residual = found_residual or (glass.exterior_coverage < 0.065
			and glass.peak_wet_mark > ApartmentLayout.FLOOR + 0.045)
	check(found_residual, "receding water leaves a temporary residual wet mark")
	state.sim_time = 285.0
	state.time_changed.emit()
	check(glass.exterior_coverage == 0.0 and glass.impact_strength == 0.0
		and is_equal_approx(glass.peak_wet_mark, glass.DRY_MARK),
		"water activity and residue clear after recession")
	apartment.reset_lab()
	check(not state.tsunami.active and state.sim_time == 0.0 and state.playback_speed == 1.0,
		"reset restores clock, observer and event baseline")
	state.trigger_tsunami()
	state.sim_time = 80.0
	state.time_changed.emit()
	check(is_equal_approx(crest, state.elevation_at(origin, 80.0)),
		"repeated playback from reset reproduces the same crest")
	apartment.reset_lab()


func test_traffic(apartment: Node3D) -> void:
	var coast: Node3D = apartment.coast
	var state: OceanState = apartment.ocean_state
	var total: int = coast.vehicle_origins.size()
	var initial: Transform3D = coast.vehicle_bodies.get_instance_transform(1)
	var lane_vehicle: Vector4 = coast.vehicle_origins[1]
	coast.update_traffic(1.0)
	check(absf(coast.vehicle_z(lane_vehicle, 1.0) - coast.vehicle_z(lane_vehicle, 0.0)) > 3.0
		and absf(lane_vehicle.y - CoastalLayout.HIGHWAY_X) < 9.5,
		"traffic uses six lanes parallel to Z between the host and front towers")
	if DisplayServer.get_name() != "headless":
		var moved: Transform3D = coast.vehicle_bodies.get_instance_transform(1)
		check(absf(initial.origin.x - moved.origin.x) < 0.001 and absf(initial.origin.z - moved.origin.z) > 3.0,
			"GPU vehicle instances move along the rotated road")
	state.trigger_tsunami()
	var observed_transition: bool = false
	for step: int in range(132):
		coast.update_traffic(72.0 + step * 0.25)
		for index: int in range(total):
			if coast.vehicle_stops[index] >= 0.0 and coast.vehicle_removed[index] == 0:
				observed_transition = true
	check(observed_transition, "vehicles stop in inundation before full submersion removes them")
	coast.update_traffic(300.0)
	check(coast.flood_latched and coast.visible_vehicle_count == 0
		and coast.vehicle_bodies.visible_instance_count == 0,
		"cars remain absent after recession without respawning")
	state.reset_event()
	check(coast.visible_vehicle_count == total and coast.vehicle_bodies.get_instance_transform(1).is_equal_approx(initial),
		"reset restores the deterministic original vehicle population")
	state.trigger_tsunami()
	coast.update_traffic(300.0)
	check(coast.visible_vehicle_count == 0 and coast.wetness > 0.10,
		"skipping time recreates empty, visibly wet post-event roads")
	apartment.reset_lab()
	check(coast.wetness == 0.0, "reset also restores the dry road material")


func test_first_person(apartment: Node3D) -> void:
	var observer: CharacterBody3D = apartment.observer
	press_key(KEY_H)
	await process_frame
	check(apartment.hud_visible, "H reveals the development HUD")
	press_key(KEY_TAB)
	await process_frame
	check(apartment.panel.visible, "Tab opens the shared controls")
	press_key(KEY_TAB)
	press_key(KEY_H)
	press_key(KEY_T)
	await process_frame
	check(not apartment.panel.visible and not apartment.hud_visible and apartment.ocean_state.tsunami.active,
		"controls and HUD hide independently while T triggers the shared event")
	press_key(KEY_P)
	await process_frame
	check(apartment.ocean_state.paused, "P pauses the apartment event")

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(25.0, -12.0)
	var before: Basis = observer.basis
	Input.parse_input_event(motion)
	await process_frame
	check(not observer.basis.is_equal_approx(before), "captured relative mouse motion turns the apartment camera")
	observer.reset_observer()
	var start_x: float = observer.position.x
	Input.action_press(&"move_forward")
	await create_timer(1.45).timeout
	Input.action_release(&"move_forward")
	check(observer.position.x > start_x + 1.1 and observer.position.x < 2.68
		and observer.is_on_floor(), "forward walk stops at the residential window collider")
	press_key(KEY_ESCAPE)
	await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Escape releases the pointer")
	apartment.reset_lab()


func test_dry_rendering(apartment: Node3D) -> void:
	var environment: Environment = use_linear_probe(apartment)
	# Decode the diagnostic colour at native scale before any upscaler filters it.
	root.scaling_3d_scale = 1.0
	var state: OceanState = apartment.ocean_state
	var material: ShaderMaterial = apartment.ocean.material_override
	var observer: CharacterBody3D = apartment.observer
	var camera: Camera3D = observer.camera
	camera.top_level = true
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.42
	state.paused = true
	state.swell = 0.0
	material.set_shader_parameter("diagnostic_height", true)
	var floor_y: float = ApartmentLayout.FLOOR
	var cases := [Vector3(1.82, floor_y + 0.49, -1.16), Vector3(1.72, floor_y + 0.93, 1.24),
		Vector3(-1.43, floor_y + 2.72, -1.62)]
	for point: Vector3 in cases:
		state.sea_level = point.y
		state.settings_changed.emit()
		camera.global_position = Vector3(point.x, floor_y + 2.94, point.z)
		material.set_shader_parameter("dry_room_enabled", false)
		var water_pixel: Color = await center_pixel()
		material.set_shader_parameter("dry_room_enabled", true)
		var carpet_pixel: Color = await center_pixel()
		var encoded: int = roundi(water_pixel.r * 255.0) * 256 + roundi(water_pixel.g * 255.0)
		var readback: float = encoded * 64.0 / 65535.0 - 4.0
		check(absf(readback - point.y) < 0.016 and carpet_pixel.b > 0.075,
			"Metal renders carpet rather than water at XZ (%.2f, %.2f) and y=%.2f m" % [point.x, point.z, point.y])
	camera.global_position = Vector3(0.2, floor_y + 2.94, -3.48)
	var external: Color = await center_pixel()
	var external_height: float = (roundi(external.r * 255.0) * 256 + roundi(external.g * 255.0)) * 64.0 / 65535.0 - 4.0
	check(absf(external_height - (floor_y + 2.72)) < 0.016, "Metal still renders the same water immediately outside the pane")
	material.set_shader_parameter("diagnostic_height", false)
	apartment.world_environment.environment = environment
	state.sea_level = 0.0
	apartment.reset_lab()


func center_pixel() -> Color:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	return image.get_pixelv(image.get_size() / 2)


func use_linear_probe(apartment: Node3D) -> Environment:
	var display: Environment = apartment.world_environment.environment
	var probe: Environment = display.duplicate()
	# Packed diagnostic channels must reach the readback without a display curve.
	probe.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	probe.tonemap_exposure = 1.0
	apartment.world_environment.environment = probe
	return display


func press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		printerr("FAIL: " + description)
