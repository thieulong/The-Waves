extends SceneTree

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene: PackedScene = load(main_scene)
	if scene == null:
		printerr("FAIL: main scene did not load")
		quit(1)
		return

	var lab: Node3D = scene.instantiate()
	root.add_child(lab)
	var observer: CharacterBody3D = lab.get_node("Observer")
	var camera: Camera3D = observer.get_node("Camera3D")
	var hud: Label = lab.get_node("HUD/DevelopmentDisplay")
	var spawn: Transform3D = observer.global_transform
	var spawn_pitch: float = camera.rotation.x
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right",
			&"release_mouse", &"reset_lab"]:
		check(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(),
			"%s has an input binding" % action)

	await create_timer(0.35).timeout
	check(root.get_camera_3d() == camera, "observer camera is active")
	check(observer.is_on_floor() and absf(observer.position.y - 2.9) < 0.015,
		"gravity settles the observer onto the concrete deck")
	check(hud.text.contains("FPS"), "HUD updates")
	check(lab.get_node("Ocean").is_visible_in_tree(), "ocean mesh is enabled")

	if DisplayServer.get_name() != "headless":
		await test_live_controls(observer, camera, spawn, spawn_pitch)
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--screenshot="):
				await create_timer(0.3).timeout
				await RenderingServer.frame_post_draw
				var image: Image = root.get_texture().get_image()
				check(image.save_png(argument.trim_prefix("--screenshot=")) == OK,
					"rendered screenshot saved")
		print("Graphics: %s / %s / %s" % [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(),
			RenderingServer.get_video_adapter_name(),
		])
	else:
		observer.position.x += 1.0
		camera.rotation.x = 0.3
		press_key(KEY_R)
		await process_frame
		check_reset(observer, camera, spawn, spawn_pitch)

	if failures == 0:
		print("PASS: foundation smoke test")
	quit(1 if failures > 0 else 0)


func test_live_controls(observer: CharacterBody3D, camera: Camera3D,
		spawn: Transform3D, spawn_pitch: float) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = root.size / 2.0
	Input.parse_input_event(click)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "click captures the mouse")

	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(30.0, -20.0)
	Input.parse_input_event(motion)
	await process_frame
	check(not observer.basis.is_equal_approx(spawn.basis), "mouse look changes yaw")
	check(camera.rotation.x > spawn_pitch + 0.02, "mouse look changes pitch")

	var before: Vector3 = observer.position
	Input.action_press(&"move_forward")
	await create_timer(0.35).timeout
	check(observer.position.distance_to(before) > 0.5, "forward input moves the observer")
	await create_timer(3.2).timeout
	Input.action_release(&"move_forward")
	check(absf(observer.position.x) < 8.65 and absf(observer.position.z) < 6.65,
		"parapet collision keeps the observer inside the deck")
	check(observer.is_on_floor(), "observer stays on the deck at the boundary")

	press_key(KEY_R)
	await process_frame
	check_reset(observer, camera, spawn, spawn_pitch)
	press_key(KEY_ESCAPE)
	await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Escape releases the mouse")


func press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)


func check_reset(observer: CharacterBody3D, camera: Camera3D,
		spawn: Transform3D, spawn_pitch: float) -> void:
	check(observer.position.distance_to(spawn.origin) < 0.07, "R restores the spawn position")
	check(observer.basis.is_equal_approx(spawn.basis), "R restores the spawn yaw")
	check(is_equal_approx(camera.rotation.x, spawn_pitch), "R restores the spawn pitch")


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		printerr("FAIL: " + description)
