extends SceneTree

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	if scene == null:
		printerr("FAIL: default scene failed to load")
		quit(1)
		return
	var lab: Node3D = scene.instantiate()
	root.add_child(lab)
	var state: OceanState = lab.get_node("OceanState")
	var observer: CharacterBody3D = lab.get_node("Observer")
	var ocean: MeshInstance3D = lab.get_node("Ocean")
	var material: ShaderMaterial = ocean.material_override
	await create_timer(0.38).timeout
	check(observer.is_on_floor(), "near observer is on the safe deck")
	check(state.sim_time > 0.1, "controlled simulation clock advances")

	var sample := Vector2(7.7, -21.0)
	var start: float = state.elevation_at(sample, 3.4)
	check(is_equal_approx(start, state.elevation_at(sample, 3.4)), "fixed position and time give deterministic elevation")
	check(absf(start - state.elevation_at(sample, 4.1)) > 0.01, "elevation changes over time")
	var max_height := 0.0
	var finite := true
	for index: int in range(300):
		var position_xz := Vector2(index * 1.7 - 180.0, sin(index * 0.41) * 130.0)
		var elevation: float = state.elevation_at(position_xz, index * 0.37)
		var normal: Vector3 = state.normal_at(position_xz, index * 0.37)
		max_height = maxf(max_height, absf(elevation))
		finite = finite and is_finite(elevation) and normal.is_finite() and is_equal_approx(normal.length(), 1.0)
	check(finite and max_height > 0.4 and max_height < 1.0, "sampled waves are finite, bounded, and have unit normals")

	var delta := Vector2(0.01, 0.0)
	var numerical_slope := (state.elevation_at(sample + delta, 3.4) - state.elevation_at(sample - delta, 3.4)) / 0.02
	var evaluated: Vector3 = state.surface_at(sample, 3.4)
	check(absf(evaluated.y - numerical_slope) < 0.0002, "analytic orientation agrees with finite difference")
	check(is_equal_approx(state.displacement_at(sample, 3.4).y, start - state.sea_level),
		"displacement and world-space elevation agree")
	var surface_arrays: Array = ocean.mesh.surface_get_arrays(0)
	check(surface_arrays[Mesh.ARRAY_VERTEX].size() == 1 + ocean.SECTORS * ocean.RINGS
		and surface_arrays[Mesh.ARRAY_INDEX].size() == ocean.SECTORS * (6 * ocean.RINGS - 3), "indexed ocean mesh topology is present")

	press_key(KEY_P)
	var paused_time: float = state.sim_time
	await create_timer(0.16).timeout
	check(state.paused and state.sim_time == paused_time, "pause freezes both scene and shader clocks")
	check(is_equal_approx(material.get_shader_parameter("sim_time"), paused_time), "paused GPU uniform agrees with state")
	press_key(KEY_V)
	await create_timer(0.30).timeout
	check(observer.position.y > 18.0 and observer.is_on_floor() and state.sim_time == paused_time,
		"view switch arrives safely at the higher deck and preserves time")

	press_key(KEY_TAB)
	await process_frame
	check(lab.panel.visible, "Tab shows the development panel")
	var sliders: Array[HSlider] = [lab.get_node("%Wind"), lab.get_node("%Swell"),
		lab.get_node("%Clarity"), lab.get_node("%Cloud")]
	var uniforms: Array[StringName] = [&"wind", &"swell", &"clarity", &"cloud_coverage"]
	for index: int in range(sliders.size()):
		sliders[index].value = 0.22 + index * 0.05
		check(is_equal_approx(material.get_shader_parameter(uniforms[index]), sliders[index].value),
			"%s control updates the shader" % uniforms[index])
	check(is_equal_approx(lab.atmosphere.get_shader_parameter("cloud_coverage"), sliders[3].value),
		"cloud cover also updates the visible sky")

	for tier: int in range(3):
		lab.quality_select.item_selected.emit(tier)
		check(material.get_shader_parameter("quality") == tier
			and is_equal_approx(root.scaling_3d_scale, 0.7 if tier == 0 else 1.0),
			"quality tier %d applies its rendering settings" % tier)
	press_key(KEY_TAB)
	await process_frame
	check(not lab.panel.visible, "Tab hides the development panel")
	press_key(KEY_P)
	await create_timer(0.12).timeout
	check(not state.paused and state.sim_time > paused_time, "resume restarts the same clock")
	press_key(KEY_R)
	await process_frame
	check(state.sim_time < 0.04 and not state.paused and state.wind == state.DEFAULT_WIND
		and state.swell == state.DEFAULT_SWELL and state.clarity == state.DEFAULT_CLARITY
		and state.cloud == state.DEFAULT_CLOUD and observer.position.y < 4.0 and lab.quality == 1,
		"R resets the clock, view, quality and settings")

	if DisplayServer.get_name() != "headless":
		await test_gpu(state, material)
		print("Graphics: %s / %s / %s" % [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(),
			RenderingServer.get_video_adapter_name(),
		])
	if failures == 0:
		print("PASS: ocean smoke test")
	quit(1 if failures > 0 else 0)


func test_gpu(state: OceanState, production_material: ShaderMaterial) -> void:
	var probe := ShaderMaterial.new()
	probe.shader = load("res://tests/ocean_wave_probe.gdshader")
	for param: StringName in [&"directions", &"wave_numbers", &"frequencies", &"amplitudes",
			&"steepness", &"phases", &"sea_level", &"swell", &"detail_fade_start", &"detail_fade_end"]:
		probe.set_shader_parameter(param, production_material.get_shader_parameter(param))

	var viewport := SubViewport.new()
	viewport.size = Vector2i(8, 2)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.size = Vector2(8, 2)
	rect.material = probe
	viewport.add_child(rect)
	var max_height_error: float = 0.0
	var max_gradient_error: float = 0.0
	for seconds: float in [1.5, 9.0, 31.0]:
		probe.set_shader_parameter("sim_time", seconds)
		await RenderingServer.frame_post_draw
		var image: Image = viewport.get_texture().get_image()
		for index: int in range(8):
			var sample := Vector2((index - 3.0) * 6.1, (index - 5.0) * 4.7)
			var reference: Vector3 = state.surface_at(sample * (1.0 if index < 4 else 12.0), seconds)
			var encoded: Color = image.get_pixel(index, 0)
			max_height_error = maxf(max_height_error, absf((encoded.r - 0.5) / 0.16 - reference.x))
			max_gradient_error = maxf(max_gradient_error, absf((encoded.g - 0.5) / 0.65 - reference.y))
			max_gradient_error = maxf(max_gradient_error, absf((encoded.b - 0.5) / 0.65 - reference.z))
	viewport.queue_free()
	print("GPU 8-bit probe max absolute error: elevation %.5f m, gradients %.5f" % [
		max_height_error, max_gradient_error])
	check(max_height_error < 0.016 and max_gradient_error < 0.004,
		"GPU wave evaluator agrees with CPU across 24 position/time pairs within readback precision")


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
