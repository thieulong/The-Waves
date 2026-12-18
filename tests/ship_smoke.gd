extends "res://tests/rooftop_smoke.gd"


func run() -> void:
	var world: Node3D = STUDIO_SCENE.instantiate()
	root.add_child(world)
	await create_timer(0.35).timeout
	var state: OceanState = world.ocean_state
	var vessel: Node3D = world.ship
	var site: Vector2 = CoastalLayout.SHIP_CENTER
	var bank: Vector2 = CoastalLayout.river_section(site.y)
	var hull_clear: bool = true
	for local_z: float in [-28.0, -17.0, 0.0, 17.0, 28.0]:
		var beam: float = 4.3 if absf(local_z) > 20.0 else 7.7
		for local_x: float in [-beam, beam]:
			var edge: Vector2 = site + Vector2(local_x, local_z).rotated(-CoastalLayout.SHIP_YAW)
			hull_clear = hull_clear and edge.x > CoastalLayout.river_bank(edge.y, -1.0)
			hull_clear = hull_clear and edge.x < CoastalLayout.river_bank(edge.y, 1.0)
	for local_z: float in [-13.8, 14.1]:
		var guide: Vector2 = site + Vector2(-10.4, local_z).rotated(-CoastalLayout.SHIP_YAW)
		hull_clear = hull_clear and guide.x > CoastalLayout.river_bank(guide.y, -1.0)
	var time_crest: float = state.tsunami.signed_distance(site, 0.0) / state.tsunami.speed
	var observer: CharacterBody3D = world.observer
	state.reset()
	world.set_view(2)
	await physics_frame
	await physics_frame
	check(vessel.global_position.x == site.x and vessel.global_position.z == site.y
		and hull_clear and site.x < bank.x - bank.y * 0.35 and CoastalLayout.MOORING_SIDE == -1.0
		and site.y - CoastalLayout.COAST_Z > 250.0, "hull and mirrored guides fit the opposite-bank berth")
	var before_bend: Vector2 = Vector2(CoastalLayout.river_section(-760.0).x, -760.0)
	var after_bend: Vector2 = Vector2(CoastalLayout.river_section(-540.0).x, -540.0)
	check(state.tsunami.local_direction(before_bend, 0.0).angle_to(
		state.tsunami.local_direction(after_bend, 0.0)) > 0.24,
		"shared approach heading turns through the stronger channel bend")
	check((-observer.global_basis.z).dot(Vector3.FORWARD) > 0.94
		and absf(vessel.to_local(observer.camera.global_position).y - 1.65) < 0.15 and observer.is_on_floor(),
		"ship spawns facing the river mouth with standing eye and deck collision")
	check(world.soundscape.aboard and vessel.wash == 0.0, "ordinary ship uses its own quiet audio profile and deck starts dry")
	world.set_rain(0.57)
	await process_frame
	var sheltered: bool = world.weather.exposure < 0.4
	world.set_view(0)
	await process_frame
	var interior: bool = world.weather.exposure == 0.0
	world.set_view(1)
	await process_frame
	check(sheltered and interior and world.weather.exposure == 1.0 and state.rain == 0.57,
		"weather is shared while closed glass and the ship shelter reduce direct rain")
	world.set_view(2)
	seek_roof(state, 0.0)
	var ordinary: Transform3D = vessel.global_transform
	seek_roof(state, 4.0)
	check(absf(vessel.global_position.y - ordinary.origin.y) < 1.0
		and not vessel.global_transform.is_equal_approx(ordinary), "ordinary waves create gentle sampled flotation")
	state.reset()
	state.trigger_tsunami()
	var arriving_flow: Vector2 = state.horizontal_flow_at(site, time_crest - 0.65)
	var receding_flow: Vector2 = state.horizontal_flow_at(site, time_crest + 131.0)
	check(arriving_flow.length() > 3.0 and receding_flow.length() > 0.4
		and arriving_flow.normalized().dot(receding_flow.normalized()) < -0.9,
		"channel transport reverses during recession without changing the event height")
	var highest: float = -100.0
	var limits: bool = true
	var max_pitch: float = 0.0
	var max_roll: float = 0.0
	var max_impact := Vector2.ZERO
	var max_wash: float = 0.0
	var wash_time: float = 0.0
	var max_open_deck_gap: float = -100.0
	var masking_time: float = 0.0
	var visible_burst: bool = false
	for step: int in range(1241):
		var time: float = step * 0.25
		seek_roof(state, time)
		var current: Vector3 = vessel.global_position
		highest = maxf(highest, current.y)
		max_pitch = maxf(max_pitch, absf(vessel.pitch))
		max_roll = maxf(max_roll, absf(vessel.roll))
		limits = limits and current.is_finite() and current.x == site.x and current.z == site.y 			and current.y > vessel.local_water + 2.70
		max_impact = max_impact.max(vessel.impact)
		visible_burst = visible_burst or vessel.geometry.spray[0].visible or vessel.geometry.spray[1].visible
		if vessel.wash > max_wash:
			max_wash = vessel.wash
			wash_time = time
		var foredeck: Vector3 = vessel.to_global(Vector3(2.8, 0, -17.8))
		var gap: float = state.elevation_at(Vector2(foredeck.x, foredeck.z), time) - foredeck.y
		if gap > max_open_deck_gap:
			max_open_deck_gap = gap
			masking_time = time
	print("Ship crest at %.2f s; maximum deck %.2f m; pitch %.2f°, roll %.2f°; both side impacts %s; wash %.2f at %.2f s" %
		[time_crest, highest, rad_to_deg(max_pitch), rad_to_deg(max_roll), max_impact, max_wash, wash_time])
	print("Unrestricted foredeck overlap: %.2f m at %.2f s" % [max_open_deck_gap, masking_time])
	check(time_crest > 52.0 and time_crest < 74.0 and highest > 39.0 and limits and max_pitch > 0.035
		and max_pitch < vessel.MAX_PITCH + 0.001 and max_roll > 0.001 and max_roll < vessel.MAX_ROLL + 0.001,
		"full default event floats the vessel high and keeps the mooring, pitch and roll bounded")
	check(minf(max_impact.x, max_impact.y) > 0.71 and max_wash > 0.48,
		"both sides produce crest impact and the deck wash response activates")
	check(vessel.wash == 0.0 and vessel.wet < 0.04 and vessel.global_position.y < 5.2,
		"late recession restores ordinary draft and clears local wash")
	check(visible_burst and not vessel.geometry.spray[0].visible and not vessel.geometry.spray[1].visible,
		"volumetric ship bursts activate at impact and clear after recession")
	seek_roof(state, time_crest + 26.0)
	check(absf(vessel.local_water - ApartmentLayout.SURGE) < 0.55 and vessel.global_position.y > 37.9,
		"ship keeps its freeboard throughout the sustained surge")
	var held: Transform3D = vessel.global_transform
	world.set_view(0)
	world.set_view(1)
	check(vessel.global_transform.is_equal_approx(held) and is_equal_approx(state.sim_time, time_crest + 26.0)
		and vessel.state == state and state.paused, "apartment and rooftop switching preserve the active mooring state")
	seek_roof(state, time_crest + 40.0)
	var later: Transform3D = vessel.global_transform
	world.set_view(2)
	check(vessel.global_transform.is_equal_approx(later) and not held.is_equal_approx(later)
		and is_equal_approx(state.sim_time, time_crest + 40.0), "the ship keeps moving while the observer is elsewhere")
	seek_roof(state, time_crest + 26.0)
	check(vessel.global_transform.is_equal_approx(held), "explicit seeking reproduces the same sampled vessel pose")
	await create_timer(0.12).timeout
	check(vessel.global_transform.is_equal_approx(held), "pause freezes the vessel exactly")
	world.reset_lab()
	check(world.current_view == 2 and not state.tsunami.active and state.sim_time == 0.0
		and vessel.global_transform.is_equal_approx(ordinary), "reset restores the same berth and deterministic starting pose")
	if DisplayServer.get_name() != "headless":
		await test_moving_observer(world, time_crest)
		await test_ship_surface(world, masking_time)
	world.soundscape.stop_all()
	await create_timer(0.14).timeout
	if failures == 0:
		print("PASS: ship smoke test")
	quit(1 if failures > 0 else 0)


func test_moving_observer(world: Node3D, time_crest: float) -> void:
	var vessel: Node3D = world.ship
	var observer: CharacterBody3D = world.observer
	var state: OceanState = world.ocean_state
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var anchor: Vector3 = vessel.to_local(observer.global_position)
	Input.action_press("move_forward")
	await create_timer(0.58).timeout
	Input.action_release("move_forward")
	var moved: Vector3 = vessel.to_local(observer.global_position)
	check(moved.z < anchor.z - 1.5 and absf(moved.y - anchor.y) < 0.12,
		"WASD walks on the floating deck without altering the natural standing height")
	state.reset_event()
	state.trigger_tsunami()
	seek_roof(state, time_crest - 5.0)
	state.playback_speed = 8.0
	state.paused = false
	var furthest: float = 0.0
	var min_eye: float = 10.0
	var height_before: float = observer.global_position.y
	while state.sim_time < time_crest + 3.3:
		await physics_frame
		var on_deck: Vector3 = vessel.to_local(observer.global_position)
		min_eye = minf(min_eye, vessel.to_local(observer.camera.global_position).y)
		furthest = maxf(furthest, Vector2(on_deck.x - moved.x, on_deck.z - moved.z).length())
	print("Moving observer lift %.3f m, minimum local eye %.3f m, deck-relative drift %.3f m" % [
		observer.global_position.y - height_before, min_eye, furthest])
	check(observer.global_position.y > height_before + 22.0 and min_eye > 1.39 and furthest < 0.48,
		"accelerated crest carries the unpowered observer once without sliding or submerging")
	state.paused = true
	observer.global_position = vessel.to_global(Vector3(1.35, 0.91, -3.25))
	observer.rotation.y = CoastalLayout.SHIP_YAW
	Input.action_press("move_right")
	await create_timer(1.85).timeout
	Input.action_release("move_right")
	var stopped: Vector3 = vessel.to_local(observer.global_position)
	check(stopped.x > 3.2 and stopped.x < 7.43 and observer.is_on_floor(),
		"deck rail and columns keep the moving observer safely aboard")
	# Verify multi-level tall ship walkability: enterable stern cabin, raised quarterdeck stairs, and forecastle stairs.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	observer.global_position = vessel.to_global(Vector3(0.0, 0.94, 14.2))
	observer.rotation.y = CoastalLayout.SHIP_YAW
	Input.action_press("move_back")
	await create_timer(1.25).timeout
	Input.action_release("move_back")
	var in_cabin: Vector3 = vessel.to_local(observer.global_position)
	check(in_cabin.z > 17.5 and absf(in_cabin.y - 0.94) < 0.14 and observer.is_on_floor(),
		"observer walks cleanly through open doorway into the sheltered stern cabin")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	observer.global_position = vessel.to_global(Vector3(4.25, 0.94, 10.2))
	observer.rotation.y = CoastalLayout.SHIP_YAW
	Input.action_press("move_back")
	await create_timer(2.1).timeout
	Input.action_release("move_back")
	var on_quarterdeck: Vector3 = vessel.to_local(observer.global_position)
	print("Tall ship walkability: cabin=%s quarterdeck=%s" % [in_cabin, on_quarterdeck])
	check(on_quarterdeck.z > 15.8 and on_quarterdeck.y > 3.25 and observer.is_on_floor(),
		"observer climbs the stern stairs onto the raised quarterdeck")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	observer.global_position = vessel.to_global(Vector3(3.15, 0.94, -17.6))
	observer.rotation.y = CoastalLayout.SHIP_YAW
	Input.action_press("move_forward")
	await create_timer(1.6).timeout
	Input.action_release("move_forward")
	var on_forecastle: Vector3 = vessel.to_local(observer.global_position)
	print("Tall ship forecastle=%s on_floor=%s" % [on_forecastle, observer.is_on_floor()])
	check(on_forecastle.z < -21.2 and on_forecastle.y > 2.25 and observer.is_on_floor(),
		"observer climbs the bow stairs onto the raised forecastle")
	var same_time: float = state.sim_time
	for location: int in [0, 1, 2]:
		press_key(KEY_V)
		await process_frame
		check(world.current_view == location and state.sim_time == same_time, "V selects location %d without advancing the paused event" % location)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.reset_lab()


func test_ship_surface(world: Node3D, time: float) -> void:
	var environment: Environment = use_linear_probe(world)
	var vessel: Node3D = world.ship
	var state: OceanState = world.ocean_state
	var material: ShaderMaterial = world.ocean.material_override
	state.trigger_tsunami()
	seek_roof(state, time)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.55
	camera.rotation_degrees.x = -90.0
	camera.make_current()
	world.weather.hide()
	var at: Vector3 = vessel.to_global(Vector3(2.8, 0.04, -17.8))
	camera.position = at + Vector3.UP * 36.0
	material.set_shader_parameter("diagnostic_height", true)
	var actual: Color = await center_pixel()
	var parameters: Vector4 = material.get_shader_parameter("vessel_center")
	material.set_shader_parameter("vessel_center", Vector4.ZERO)
	var free: Color = await center_pixel()
	material.set_shader_parameter("vessel_center", parameters)
	print("Foredeck Metal probe: protected %s / unrestricted %s, deck y=%.2f m" % [actual, free, at.y])
	check(actual.b > 0.055 and free.b < 0.02 and decode_height(free) > at.y,
		"Metal shows the protected moving foredeck where unrestricted surface would cover it")
	camera.position = Vector3(CoastalLayout.SHIP_CENTER.x + 86.0, 80.0, vessel.global_position.z - 22.0)
	var distant: Color = await center_pixel()
	material.set_shader_parameter("vessel_center", Vector4.ZERO)
	var compare: Color = await center_pixel()
	check(distant.is_equal_approx(compare), "ship cap leaves the distant Metal surface identical")
	var z: float = CoastalLayout.SHIP_CENTER.y - 37.0
	var section: Vector2 = CoastalLayout.river_section(z)
	var sample := Vector2(section.x - 6.0, z)
	camera.position = Vector3(sample.x, 82.0, z)
	var height: float = decode_height(await center_pixel())
	var expected: float = state.elevation_at(sample, state.sim_time)
	print("Curved channel render/sampler: %.2f / %.2f m" % [height, expected])
	check(absf(height - expected) < 0.8, "refined river mesh follows the routed CPU elevation")
	material.set_shader_parameter("diagnostic_flow", true)
	var flow_pixel: Color = await center_pixel()
	var rendered_flow := (Vector2(flow_pixel.r, flow_pixel.g) - Vector2.ONE * 0.5) * 32.0
	var expected_flow: Vector2 = state.horizontal_flow_at(sample, state.sim_time)
	print("Curved channel transport render/sampler: %s / %s m/s" % [rendered_flow, expected_flow])
	check(rendered_flow.distance_to(expected_flow) < 0.55, "Metal matches the bounded CPU transport vector")
	material.set_shader_parameter("diagnostic_flow", false)
	material.set_shader_parameter("vessel_center", parameters)
	material.set_shader_parameter("diagnostic_height", false)
	world.world_environment.environment = environment
	camera.queue_free()
	world.reset_lab()
