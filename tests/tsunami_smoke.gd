extends SceneTree

const LAB := preload("res://laboratories/ocean/ocean_lab.tscn")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var lab: Node3D = LAB.instantiate()
	root.add_child(lab)
	var state: OceanState = lab.get_node("OceanState")
	var controls: VBoxContainer = lab.get_node("%TsunamiSettings")
	var event: TsunamiEvent = state.tsunami
	await process_frame
	verify_model(state)
	verify_settings(lab, controls)
	await verify_clock(lab, controls)
	if DisplayServer.get_name() != "headless":
		await verify_rendered_geometry(lab)
	state.reset()
	check(not event.active and event.crest_height == 24.0, "full reset restores the event settings")
	if failures == 0:
		print("PASS: tsunami smoke test")
	quit(1 if failures > 0 else 0)


func verify_model(state: OceanState) -> void:
	var event: TsunamiEvent = state.tsunami
	state.sim_time = 9.0
	check(event.sample(Vector2.ZERO, 100.0) == Vector4.ZERO, "ordinary water before activation")
	state.trigger_tsunami()
	check(event.active and event.start_time == 9.0, "trigger records current simulation time")
	var at_birth: Vector4 = event.sample(Vector2(0, -2000), 9.0)
	var after_birth: Vector4 = event.sample(Vector2(0, -2000), 9.001)
	check(at_birth == Vector4.ZERO and absf(after_birth.x) < 0.00003,
		"activation grows continuously from the ordinary ocean")
	var crest_time: float = event.start_time + event.start_distance / event.speed
	var reference := Vector2.ZERO
	var crest: Vector4 = event.sample(reference, crest_time)
	check(is_equal_approx(crest.x, 24.0), "reference crest adds the configured 24 m")
	check(is_equal_approx(event.sample(Vector2(0.0, -1875.0), 14.0).x, 24.0),
		"far mesh position has full tsunami height from first entry after fade-in")
	var signed_earlier: float = event.signed_distance(reference, crest_time - 6.0)
	var signed_later: float = event.signed_distance(reference, crest_time - 4.0)
	check(is_equal_approx(signed_earlier - signed_later, 50.0), "crest progresses 25 m/s in its signed travel direction")
	event.heading_degrees = 90.0
	check(is_equal_approx(event.sample(Vector2(-1875.0, 0.0), 14.0).x, 24.0)
		and is_zero_approx(event.sample(Vector2(0.0, -1875.0), 14.0).x), "heading rotates the crest into +X")
	event.heading_degrees = 0.0
	var surge_start: float = crest_time + event.shape_parameters().w / event.speed
	var recession_start: float = surge_start + event.surge_duration
	check(is_equal_approx(event.sample(reference, surge_start + 12.0).x, 17.0),
		"surge holds a separate 17 m plateau")
	check(is_equal_approx(event.sample(reference, recession_start + 45.0).x, 8.5)
		and is_zero_approx(event.sample(reference, recession_start + 90.0).x),
		"recession halves the surge at midpoint and returns to baseline")
	check(event.phase_at(reference, surge_start + 4.0) == "Sustained surge"
		and event.phase_at(reference, recession_start + 45.0) == "Recession"
		and event.phase_at(reference, recession_start + 100.0) == "Ordinary ocean restored",
		"reference phase represents actual profile segments")

	var valid: bool = true
	var continuous: bool = true
	var near_sample := Vector2(0.0, -1.51)
	var elevated_sample := Vector2(2.0, 15.49)
	for position_xz: Vector2 in [reference, near_sample, elevated_sample, Vector2(42, -1850)]:
		for index: int in range(243):
			var seconds: float = index + 0.37
			var sample: Vector4 = event.sample(position_xz, seconds)
			valid = valid and sample.is_finite() and sample.x >= 0.0 and sample.x <= 25.7501 \
				and Vector2(sample.y, sample.z).length() < 0.65
			continuous = continuous and absf(sample.x - event.sample(position_xz + Vector2(0.007, 0.01), seconds).x) < 0.015 \
				and absf(sample.x - event.sample(position_xz, seconds + 0.001).x) < 0.016
			valid = valid and sample.is_equal_approx(event.sample(position_xz, seconds))
	check(valid, "972 fixed-position samples are deterministic, finite and gradient bounded")
	check(continuous, "sampled elevation remains continuous in space and time around both decks and far crest")

	var leading: float = crest_time - 1.4
	var numerical: float = (state.elevation_at(near_sample, leading + 0.001)
		- state.elevation_at(near_sample, leading - 0.001)) / 0.002
	check(absf(numerical - state.vertical_velocity_at(near_sample, leading)) < 0.02,
		"shared vertical velocity agrees with a finite difference")
	var expected: float = state.elevation_at(reference, crest_time)
	state.reset_event()
	check(not event.active and state.sim_time == 0.0 and event.sample(reference, crest_time) == Vector4.ZERO,
		"reset returns the shared event to ordinary water")
	state.sim_time = 9.0
	state.trigger_tsunami()
	check(is_equal_approx(state.elevation_at(reference, crest_time), expected),
		"replaying with the same configuration reproduces shared absolute elevation")


func verify_settings(lab: Node3D, controls: VBoxContainer) -> void:
	var state: OceanState = lab.ocean_state
	var event: TsunamiEvent = state.tsunami
	check(controls.trigger.disabled and not controls.fields["crest_height"].editable,
		"active events lock shape controls against discontinuities")
	controls.event_reset.pressed.emit()
	check(not controls.trigger.disabled and controls.fields["crest_height"].editable,
		"event reset unlocks configuration")
	controls.fields["crest_height"].value = 15.0
	check(event.crest_height == 15.0 and event.surge_height == 15.0,
		"crest and surge controls enforce a consistent profile")
	controls.fields["leading_fraction"].value = 67.0
	controls.fields["heading_degrees"].value = 38.0
	check(is_equal_approx(event.leading_fraction, 0.67) and event.heading_degrees == 38.0,
		"leading fraction and heading are active event parameters")
	controls.fields["crest_height"].value = 38.0
	controls.fields["surge_height"].value = 35.0
	lab.reset_lab()
	check(event.crest_height == 24.0 and event.surge_height == 17.0,
		"full reset restores default heights after a larger wave was configured")
	controls.trigger.pressed.emit()
	check(event.active, "Trigger button launches the event")
	lab.show_settings(true)
	lab.toggle_panel()
	check(lab.panel.visible and controls.visible, "event controls can be revealed")
	lab.toggle_panel()


func verify_clock(lab: Node3D, controls: VBoxContainer) -> void:
	var state: OceanState = lab.ocean_state
	controls.rate.item_selected.emit(3)
	check(state.playback_speed == 2.0, "2× playback preset updates the shared clock")
	var previous: float = state.sim_time
	for index: int in range(16):
		await physics_frame
	var expected_delta: float = 30.0 / Engine.physics_ticks_per_second
	check(absf(state.sim_time - previous - expected_delta) <= 0.034,
		"2× rate advances the clock by twice the fixed physics timestep")
	controls.pause.pressed.emit()
	var paused: float = state.sim_time
	lab.set_view(1)
	await create_timer(0.25).timeout
	check(state.paused and state.sim_time == paused and state.tsunami.active and lab.observer.is_on_floor(),
		"pause and fixed viewpoint switching preserve the active event and time")
	controls.pause.pressed.emit()
	await create_timer(0.15).timeout
	check(state.sim_time > paused, "resume continues the event")
	controls.event_reset.pressed.emit()
	check(not state.tsunami.active and state.playback_speed == 1.0 and state.sim_time < 0.04,
		"event reset restores baseline time and speed")


func verify_rendered_geometry(lab: Node3D) -> void:
	var state: OceanState = lab.ocean_state
	var material: ShaderMaterial = lab.ocean.material_override
	var camera := Camera3D.new()
	lab.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.75
	camera.make_current()
	lab.get_node("HUD").hide()
	state.reset_event()
	state.trigger_tsunami()
	state.paused = true
	material.set_shader_parameter("diagnostic_height", true)
	var max_near_error: float = 0.0
	var far_error: float = 0.0
	for entry: Vector3 in [Vector3(0.9, -15.0, 78.5), Vector3(6.0, 26.0, 80.0), Vector3(0.0, -1875.0, 5.0)]:
		var position_xz := Vector2(entry.x, entry.y)
		state.sim_time = entry.z
		state.time_changed.emit()
		camera.position = Vector3(position_xz.x, 75.0, position_xz.y)
		camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var pixel := image.get_pixelv(image.get_size() / 2)
		var encoded: int = roundi(pixel.r * 255.0) * 256 + roundi(pixel.g * 255.0)
		var rendered_height: float = float(encoded) / 65535.0 * 64.0 - 4.0
		var expected: float = state.elevation_at(position_xz, state.sim_time)
		var error: float = absf(rendered_height - expected)
		print("Rendered height %s at %.1f s: CPU %.4f m, GPU mesh %.4f m" % [
			position_xz, state.sim_time, expected, rendered_height])
		if position_xz.length() > 1000.0:
			far_error = error
		else:
			max_near_error = maxf(max_near_error, error)
	check(max_near_error < 0.08 and far_error < 0.55,
		"actual rendered, interpolated mesh elevation follows shared near and far samples")
	material.set_shader_parameter("diagnostic_height", false)
	camera.queue_free()


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		printerr("FAIL: " + description)
