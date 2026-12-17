extends Node
## Forward+ profiling via the production scene and the real observer/input path.
## Sections seek between phases only. Within every measured section the clock runs at 1×.

const WORLD := preload("res://dreams/the_waves/scenes/the_waves.tscn")
const SECTIONS := [
	["apartment-ordinary", 0, -1.0], ["roof-ordinary", 1, -1.0], ["ship-ordinary", 2, -1.0],
	["approach", 1, 32.0], ["coast-arrival", 1, 43.0], ["ship-impact", 2, 57.0],
	["glass-contact", 0, 79.0], ["roof-wash", 1, 83.0], ["surge", 0, 111.0],
	["recession", 2, 173.0],
]

@onready var root: Window = get_tree().root

var world: Node3D
var menu: CanvasLayer
var state: OceanState
var viewport: RID
var duration := 4.0
var capture_dir := ""


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		push_error("Gameplay profiling requires a graphical renderer.")
		get_tree().quit(2)
		return
	if args.has("--captures"):
		capture_dir = ProjectSettings.globalize_path("res://reports-local/m10/stills")
		DirAccess.make_dir_recursive_absolute(capture_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var startup := Time.get_ticks_usec()
	world = WORLD.instantiate()
	menu = world.get_node("ExperienceMenu")
	menu.settings_path = "user://m10-profile-%d.cfg" % OS.get_process_id()
	# Set the path before the scene is ready. The harness never saves to disk.
	root.add_child(world)
	state = world.ocean_state
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	print("Scene instantiation and ready %.2f ms. %d nodes. %s / %s / %s." % [
		(Time.get_ticks_usec() - startup) / 1000.0, get_tree().get_node_count(),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name()])
	await RenderingServer.frame_post_draw
	print("Initial presented frame %.2f ms." % ((Time.get_ticks_usec() - startup) / 1000.0))
	if args.has("--timing"):
		await timing_matrix()
	elif args.has("--effects"):
		await effects_matrix()
	elif args.has("--motion-video"):
		await motion_video()
	else:
		for tier: int in ([3] if args.has("--ultra-only") else ([2] if args.has("--high-only") else [2, 3])):
			menu.options.quality = tier
			menu.apply_options(false)
			for section: Array in SECTIONS:
				await place(section)
				await sample("%s-%s" % [tier, section[0]], duration, true)
			await place(["transitions", 2, 57.0])
			await sample("%s-transitions" % tier, 5.0, true, true)
			if args.has("--endurance"):
				await endurance()
	world.soundscape.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()


func place(section: Array) -> void:
	menu.start_location(section[1])
	if section[2] >= 0.0:
		state.trigger_tsunami()
		state.sim_time = section[2]
		state.time_changed.emit()
		world.set_view(section[1])
	if not capture_dir.is_empty():
		state.paused = true
		await get_tree().create_timer(0.65).timeout
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(capture_dir.path_join("%s-%s.png" % [world.quality, section[0]]))
		state.paused = false
	await get_tree().create_timer(0.65).timeout


func timing_matrix() -> void:
	menu.start_location(1)
	menu.options.quality = 2
	for mode: int in [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN]:
		root.mode = mode
		if mode == Window.MODE_WINDOWED:
			root.size = Vector2i(1920, 1080)
		for enabled: bool in [true, false]:
			for cap: int in [0, 1, 3]:
				world.set_view(1)
				menu.options.vsync = enabled
				menu.options.fps_limit = cap
				menu.apply_options(false)
				await get_tree().create_timer(0.45).timeout
				await sample("timing-%s-vsync-%s-cap-%d" % [mode, enabled, menu.FPS_LIMITS[cap]], 3.0, true)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	menu.options.vsync = true
	menu.options.fps_limit = 0
	menu.apply_options(false)
	await get_tree().create_timer(0.45).timeout
	await sample("timing-900p", 4.0, true)
	root.size = Vector2i(1920, 1080)
	menu.options.quality = 3
	menu.options.fps_limit = 1
	menu.apply_options(false)
	await place(["ultra-30", 1, 83.0])
	await sample("timing-ultra-30", 4.0, true)


func effects_matrix() -> void:
	menu.options.quality = 3
	menu.options.vsync = false
	menu.apply_options(false)
	duration = 2.75
	var environment: Environment = world.world_environment.environment
	var light: DirectionalLight3D = world.get_node("CloudFilteredLight")
	var full_ocean: Mesh = world.ocean.mesh
	var coarser_ocean: Mesh = world.ocean.build_radial_mesh(192, 310)
	for section: Array in [["glass", 0, 79.0], ["roof", 1, 83.0], ["ship", 2, 57.0]]:
		for effect: String in ["all", "ssao", "ssil", "ssr", "taa", "water-trace",
				"probe", "shadows", "shadow-distance", "rain", "spray", "glass", "scale", "mesh"]:
			await place(section)
			var measure := true
			match effect:
				"ssao": environment.ssao_enabled = false
				"ssil": environment.ssil_enabled = false
				"ssr": environment.ssr_enabled = false
				"taa": root.use_taa = false
				"water-trace": world.ocean.water_material.set_shader_parameter("scene_reflections", false)
				"probe":
					var probe: ReflectionProbe = world.studio.get_node_or_null("StudioReflection")
					if probe != null:
						probe.hide()
				"shadows": light.shadow_enabled = false
				"shadow-distance": light.directional_shadow_max_distance = 78.0
				"rain": world.set_rain(0.0)
				"spray":
					for emitter: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
						if emitter.get_script() != null and emitter.get_script().resource_path.ends_with("impact_droplets.gd"):
							emitter.multimesh.visible_instance_count = 0
				"glass":
					if section[1] == 0:
						world.glass.hide()
						for pane: MeshInstance3D in world.studio.windows:
							pane.hide()
					else:
						measure = false
				"scale": root.scaling_3d_scale = 0.85
				"mesh": world.ocean.mesh = coarser_ocean
			if measure:
				await get_tree().create_timer(0.35).timeout
				await sample("effect-%s-%s" % [section[0], effect], duration, true)
			light.shadow_enabled = true
			world.glass.show()
			for pane: MeshInstance3D in world.studio.windows:
				pane.show()
			world.ocean.mesh = full_ocean
			menu.apply_options(false)


func endurance() -> void:
	await place(["full", 2, -1.0])
	state.trigger_tsunami()
	await sample("endurance-1x", 184.0, true, false, true)


func motion_video() -> void:
	menu.options.quality = 2
	menu.apply_options(false)
	for section: Array in [["ship-impact", 2, 56.0], ["glass-contact", 0, 78.0], ["roof-wash", 1, 82.0]]:
		await place(section)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		print("Movie cut to %s at 1×." % section[0])
		for frame: int in range(180):
			await get_tree().process_frame
			if frame in [0, 60, 120]:
				Input.action_release("move_forward")
				Input.action_release("move_back")
				Input.action_press("move_back" if frame == 60 else "move_forward")
			var motion := InputEventMouseMotion.new()
			motion.screen_relative = Vector2(3.2 * cos(frame * 0.035), 0.48 * cos(frame * 0.05))
			Input.parse_input_event(motion)
		Input.action_release("move_forward")
		Input.action_release("move_back")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func sample(label: String, seconds: float, moving: bool, transitions := false, full := false) -> void:
	var size := root.get_texture().get_size()
	var cadence := DisplayServer.screen_get_refresh_rate(root.current_screen)
	var backing := DisplayServer.screen_get_scale(root.current_screen)
	var frame: Array[float] = []
	var render_cpu: Array[float] = []
	var render_gpu: Array[float] = []
	var process: Array[float] = []
	var physics: Array[float] = []
	var calls: Array[float] = []
	var primitives: Array[float] = []
	var camera_steps: Array[float] = []
	var first_pipelines := pipeline_count()
	var start := Time.get_ticks_usec()
	var last := start
	var previous_camera: Vector3 = world.observer.camera.global_position
	var start_position: Vector3 = world.observer.global_position
	var phase := -1
	var unfocused := 0
	var interrupted_frames := 0
	while Time.get_ticks_usec() - start < seconds * 1000000.0:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var elapsed := (now - start) / 1000000.0
		if not root.has_focus():
			unfocused += 1
		if now - last > 500000:
			interrupted_frames += 1
		var next_phase := int(elapsed / 1.25)
		if moving and next_phase != phase:
			Input.action_release("move_forward")
			Input.action_release("move_back")
			if not transitions or next_phase == 0 or next_phase >= 3:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				Input.action_press("move_forward" if next_phase % 2 == 0 else "move_back")
			if transitions:
				match next_phase:
					1: tap(KEY_V)
					2: menu.show_screen(menu.Screen.PAUSE)
					3:
						menu.resume()
						tap(KEY_R)
			phase = next_phase
		if full:
			var view := 2 if elapsed < 71.0 or elapsed > 153.0 else (0 if elapsed < 82.0 or elapsed > 99.0 else 1)
			if view != world.current_view:
				world.set_view(view)
		if moving:
			var mouse := InputEventMouseMotion.new()
			mouse.screen_relative = Vector2(sin(elapsed * 1.2) * 20.0, cos(elapsed * 0.9) * 8.0) * (now - last) / 1000000.0
			Input.parse_input_event(mouse)
		var eye: Vector3 = world.observer.camera.global_position
		camera_steps.append(eye.distance_to(previous_camera))
		previous_camera = eye
		frame.append((now - last) / 1000.0)
		render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		render_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		process.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		last = now
	Input.action_release("move_forward")
	Input.action_release("move_back")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var far: float = world.observer.global_position.distance_to(start_position)
	var actual := (last - start) / 1000000.0
	var result := {"case": label, "frames": frame.size(), "wall_s": snappedf(actual, 0.001),
		"sim_s": snappedf(state.sim_time, 0.001), "playback": state.playback_speed,
		"unfocused_frames": unfocused, "gaps_over_500ms": interrupted_frames,
		"fps": snappedf(frame.size() / actual, 0.01), "low1": low_one_percent(frame),
		"frame_ms": stats(frame), "render_cpu_ms": stats(render_cpu), "gpu_ms": stats(render_gpu),
		"process_ms": stats(process), "physics_ms": stats(physics), "draw_calls": stats(calls),
		"primitives": stats(primitives), "eye_step_m": stats(camera_steps), "net_moved_m": snappedf(far, 0.001),
		"framebuffer": str(size), "window": str(DisplayServer.window_get_size()), "backing": backing,
		"scale": root.scaling_3d_scale, "scale_mode": root.scaling_3d_mode,
		"refresh": cadence, "vsync": DisplayServer.window_get_vsync_mode(),
		"fps_cap": Engine.max_fps, "pipeline_delta": pipeline_count() - first_pipelines}
	print(JSON.stringify(result))


func tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)


func stats(samples: Array[float]) -> Array[float]:
	samples.sort()
	var result: Array[float] = []
	for percentile: float in [0.50, 0.95, 0.99]:
		result.append(snappedf(samples[clampi(ceili(samples.size() * percentile) - 1, 0, samples.size() - 1)], 0.001))
	return result


func low_one_percent(samples: Array[float]) -> float:
	var sorted := samples.duplicate()
	sorted.sort()
	var slow_count := maxi(1, ceili(sorted.size() * 0.01))
	var worst_ms := 0.0
	for index: int in range(sorted.size() - slow_count, sorted.size()):
		worst_ms += sorted[index]
	return snappedf(slow_count * 1000.0 / worst_ms, 0.01)


func pipeline_count() -> int:
	var count := 0
	for monitor: int in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
			Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		count += int(Performance.get_monitor(monitor))
	return count
