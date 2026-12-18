extends "res://tests/apartment_smoke.gd"


func run() -> void:
	var world: Node3D = STUDIO_SCENE.instantiate()
	root.add_child(world)
	await create_timer(0.25).timeout
	var roof: Node3D = world.rooftop
	var state: OceanState = world.ocean_state
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	var lead_seconds: float = state.tsunami.signed_distance(site, 0.0) / state.tsunami.speed
	var camera: Camera3D = world.observer.camera
	var shared_tsunami: TsunamiEvent = state.tsunami
	world.set_view(1)
	await physics_frame
	await physics_frame
	check(world.observer.is_on_floor() and absf(camera.global_position.y - roof.DECK_Y - 1.60) < 0.025,
		"rooftop spawn stands naturally on the protected 33.89 m deck")
	check((-camera.global_basis.z).z < -0.94 and CoastalLayout.COAST_Z - site.y < -1000.0,
		"roof faces the distant coastline across the same city")
	check(world.soundscape.exposed and world.soundscape.rooftop == roof,
		"the exposed audio profile uses the selected roof interaction")
	check(roof.overflow == 0.0 and roof.wetness == 0.0 and not roof.film.visible,
		"ordinary rooftop starts dry")
	var gate: StaticBody3D = roof.get_node("LadderGuard")
	var space: PhysicsDirectSpaceState3D = gate.get_world_3d().direct_space_state
	var guard_ray := PhysicsRayQueryParameters3D.create(gate.global_position - Vector3.RIGHT * 1.3,
		gate.global_position + Vector3.RIGHT * 0.85)
	guard_ray.exclude = [world.observer.get_rid()]
	var hit: Dictionary = space.intersect_ray(guard_ray)
	check(hit.get("collider") == gate, "guard collision blocks access to the recessed ladder shaft")
	var camera_y: float = camera.global_position.y
	world.set_view(0)
	check(not world.soundscape.exposed, "returning indoors restores the apartment audio profile")
	state.reset()
	state.trigger_tsunami()
	var rising_seen: bool = false
	var wash_seen: bool = false
	for i: int in range(34):
		seek_roof(state, lead_seconds - 2.8 + i * 0.13)
		rising_seen = rising_seen or roof.contact > 0.55
		wash_seen = wash_seen or roof.overflow > 0.59
	check(rising_seen and wash_seen, "the shared rising crest produces impact foam and moving deck wash")
	seek_roof(state, lead_seconds)
	var unrestricted_peak: float = state.elevation_at(site, lead_seconds)
	world.set_view(1)
	roof._process(0.0)
	check(unrestricted_peak > camera_y + 3.0 and absf(roof.local_height - unrestricted_peak) < 0.01,
		"roof interaction samples the unrestricted shared crest above natural eye height")
	check(roof.submersion > 0.85 and roof.submersion_rect.visible,
		"brief crest passing above eye height triggers the rooftop underwater submersion overlay")
	world.soundscape._process(0.6)
	check(world.soundscape.submersion > 0.5 and world.soundscape.environment_filter.cutoff_hz < 2000.0,
		"rooftop underwater submersion smoothly muffles the audio low-pass filter")
	var coast: Node3D = world.coast
	coast.update_traffic(state.sim_time)
	var traffic: int = coast.visible_vehicle_count
	var vehicle_stops: PackedFloat32Array = coast.vehicle_stops.duplicate()
	world.set_view(0)
	world.set_view(1)
	check(world.ocean_state == state and state.tsunami == shared_tsunami and state.paused
		and is_equal_approx(state.sim_time, lead_seconds) and coast.visible_vehicle_count == traffic
		and coast.vehicle_stops == vehicle_stops,
		"switching during the crest preserves the event, clock, pause and traffic")
	var levels: float = 0.0
	for index: int in range(17):
		seek_roof(state, lead_seconds + 15.0 + index * 0.75)
		levels += roof.local_height
	var hold_level: float = levels / 17.0
	print("Roof shared crest %.2f m at %.2f s; sustained mean %.2f m" % [
		unrestricted_peak, lead_seconds, hold_level])
	check(absf(hold_level - roof.DECK_Y) < 0.35, "sustained water remains near the deck elevation")
	roof._process(0.0)
	world.soundscape._process(1.4)
	check(roof.submersion == 0.0 and world.soundscape.submersion < 0.05
		and world.soundscape.environment_filter.cutoff_hz > 10500.0,
		"post-crest emergence clears underwater submersion and restores open-air rooftop audio")
	seek_roof(state, lead_seconds + 87.0)
	check(roof.overflow < 0.05 and roof.wetness > 0.20 and not roof.film.visible,
		"moving overflow drains and leaves damp concrete during recession")
	seek_roof(state, 300.0)
	coast.update_traffic(300.0)
	world.set_view(0)
	world.set_view(1)
	check(coast.visible_vehicle_count == 0 and state.tsunami.active and roof.wetness == 0.0
		and is_equal_approx(state.sim_time, 300.0), "post-event switching keeps the highway empty and deck drained")
	world.reset_lab()
	check(world.current_view == 1 and state.sim_time == 0.0 and not state.tsunami.active
		and coast.visible_vehicle_count == coast.vehicle_origins.size() and roof.wetness == 0.0,
		"reset restores the city and keeps the selected rooftop spawn")
	if DisplayServer.get_name() != "headless":
		await test_roof_navigation(world)
		await test_roof_render(world, lead_seconds)
	world.soundscape.stop_all()
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: rooftop smoke test")
	quit(1 if failures > 0 else 0)


func seek_roof(state: OceanState, seconds: float) -> void:
	state.paused = true
	state.sim_time = seconds
	state.time_changed.emit()


func test_roof_navigation(world: Node3D) -> void:
	var observer: CharacterBody3D = world.observer
	var camera: Camera3D = observer.camera
	var before: Vector3 = observer.global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.action_press("look_left")
	await create_timer(0.25).timeout
	Input.action_release("look_left")
	check((-camera.global_basis.z).x < -0.34, "arrow-key look turns the captured first-person view")
	world.set_view(1)
	Input.action_press("move_forward")
	await create_timer(2.9).timeout
	Input.action_release("move_forward")
	check(observer.global_position.z < before.z - 5.0 and observer.global_position.z > 95.2
		and observer.is_on_floor(), "walking reaches the ocean-facing parapet and stays on the deck")
	var time: float = world.ocean_state.sim_time
	press_key(KEY_V)
	await process_frame
	press_key(KEY_V)
	await process_frame
	check(world.current_view == 0 and world.ocean_state.sim_time >= time,
		"V selects the apartment during the same live simulation")
	press_key(KEY_V)
	await process_frame
	check(world.current_view == 1, "V returns the observer to the rooftop")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_roof_render(world: Node3D, crest_time: float) -> void:
	var environment: Environment = use_linear_probe(world)
	var camera: Camera3D = world.observer.camera
	var material: ShaderMaterial = world.ocean.material_override
	var previous: Transform3D = camera.global_transform
	world.ocean_state.reset_event()
	world.ocean_state.trigger_tsunami()
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	seek_roof(world.ocean_state, crest_time)
	world.rooftop.film.hide()
	camera.top_level = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.75
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.global_position = Vector3(site.x, 55.0, site.y)
	material.set_shader_parameter("diagnostic_height", true)
	var roof_shape: Vector4 = material.get_shader_parameter("roof_shape")
	check(roof_shape.w == 0.0, "rooftop dry-cap wave shield is disabled in production")
	var rendered_over_deck: Color = await center_pixel()
	material.set_shader_parameter("roof_shape", Vector4.ZERO)
	var unrestricted: Color = await center_pixel()
	print("Deck GPU sample: rendered %s (%.2f m), unrestricted %s (%.2f m)" % [
		rendered_over_deck, decode_height(rendered_over_deck), unrestricted, decode_height(unrestricted)])
	check(decode_height(rendered_over_deck) > 38.1 and absf(decode_height(rendered_over_deck) - decode_height(unrestricted)) < 0.15,
		"Metal renders the unrestricted tsunami crest washing naturally over the rooftop deck")
	camera.global_position = Vector3(site.x - 1.0, 55.0, site.y - 15.0)
	material.set_shader_parameter("roof_shape", roof_shape)
	var edge_rendered: float = decode_height(await center_pixel())
	material.set_shader_parameter("roof_shape", Vector4.ZERO)
	var edge_regular: float = decode_height(await center_pixel())
	print("Roof edge GPU sample: rendered %.2f m / unrestricted %.2f m" % [edge_rendered, edge_regular])
	check(absf(edge_rendered - edge_regular) < 0.15,
		"Metal reads continuous unrestricted water elevation immediately outside the roof parapet")
	camera.global_position = Vector3(site.x - 1.0, 55.0, site.y - 67.0)
	material.set_shader_parameter("roof_shape", roof_shape)
	var distant: Color = await center_pixel()
	material.set_shader_parameter("roof_shape", Vector4.ZERO)
	var far_regular: Color = await center_pixel()
	check(distant.is_equal_approx(far_regular),
		"the rooftop leaves the rendered wave outside its local footprint unchanged")
	material.set_shader_parameter("roof_shape", roof_shape)
	material.set_shader_parameter("diagnostic_height", false)
	world.world_environment.environment = environment
	camera.top_level = false
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.global_transform = previous
	world.reset_lab()


func decode_height(pixel: Color) -> float:
	var packed: int = roundi(pixel.r * 255.0) * 256 + roundi(pixel.g * 255.0)
	return float(packed) * 64.0 / 65535.0 - 4.0
