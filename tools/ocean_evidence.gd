extends SceneTree

const LAB := preload("res://laboratories/ocean/ocean_lab.tscn")
const OUTPUT := "res://reports-local/m01"
const SAMPLE_SECONDS := 3.0

var lab: Node3D
var state: OceanState


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Capture and profiling need the graphical renderer.")
		quit(1)
		return
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	var output := OUTPUT
	if user_args.has("--before"):
		output = "res://reports-local/m01_1/before"
	elif user_args.has("--after"):
		output = "res://reports-local/m01_1/after"
	var output_dir: String = ProjectSettings.globalize_path(output)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		printerr("Could not create " + output_dir)
		quit(1)
		return
	var ignore_marker := FileAccess.open("res://reports-local/.gdignore", FileAccess.WRITE)
	if ignore_marker == null:
		printerr("Could not mark the evidence folder as excluded from Godot imports.")
		quit(1)
		return
	ignore_marker.close()
	lab = LAB.instantiate()
	root.add_child(lab)
	state = lab.get_node("OceanState")
	print("Renderer: %s / %s / %s" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	if user_args.has("--benchmark"):
		# Disable window stretch in the profiling harness so the read-back target
		# is the requested resolution, independent of the user-facing UI stretch.
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await benchmark()
	elif user_args.has("--clip"):
		await capture_clip(output_dir)
	else:
		await capture_views(output_dir)
	quit()


func capture_views(output_dir: String) -> void:
	await create_timer(2.0).timeout
	state.paused = true
	state.sim_time = 7.25
	state.time_changed.emit()
	await save_frame(output_dir.path_join("01-near-surface.png"))
	lab.set_view(1)
	await save_frame(output_dir.path_join("02-elevated.png"))
	lab.set_view(0)
	var observer: CharacterBody3D = lab.get_node("Observer")
	observer.position.z = -1.82
	observer.rotation.y = deg_to_rad(-24.0)
	observer.camera.rotation.x = deg_to_rad(-25.0)
	lab.set_ocean_setting(1.0, &"clarity")
	lab.set_quality(2)
	await save_frame(output_dir.path_join("03-refraction.png"))
	lab.set_view(0)
	lab.set_quality(1)
	lab.set_ocean_setting(OceanState.DEFAULT_CLARITY, &"clarity")
	lab.set_ocean_setting(0.08, &"wind")
	await save_frame(output_dir.path_join("04-low-wind.png"))
	lab.set_ocean_setting(0.93, &"wind")
	await save_frame(output_dir.path_join("05-high-wind.png"))
	lab.toggle_panel()
	await save_frame(output_dir.path_join("06-controls.png"))
	lab.toggle_panel()
	lab.set_view(1)
	observer.rotation.y = deg_to_rad(31.0)
	observer.camera.rotation.x = deg_to_rad(8.0)
	await save_frame(output_dir.path_join("07-sky.png"))


func save_frame(path: String) -> void:
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image.save_png(path) != OK:
		printerr("Could not save " + path)
		return
	print("Captured %s (%s)" % [path, image.get_size()])


func capture_clip(output_dir: String) -> void:
	var sequence := output_dir.path_join("clip-frames")
	if DirAccess.make_dir_recursive_absolute(sequence) != OK:
		printerr("Could not create " + sequence)
		return
	lab.get_node("HUD").hide()
	state.paused = true
	for index: int in range(150):
		state.sim_time = 4.0 + index / 30.0
		state.time_changed.emit()
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image.save_png(sequence.path_join("%04d.png" % index)) != OK:
			printerr("Could not save clip frame %d" % index)
			return
	print("Captured 150 real frames at a 30 FPS playback rate.")


func benchmark() -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	print("V-Sync mode: %s (0 = disabled)" % DisplayServer.window_get_vsync_mode())
	for view: int in range(2):
		lab.set_view(view)
		for tier: int in range(3):
			lab.set_quality(tier)
			await sample_case("near" if view == 0 else "elevated", ["low", "medium", "high"][tier], viewport_rid)
	lab.set_quality(2)
	lab.set_ocean_setting(0.95, &"wind")
	lab.set_ocean_setting(1.75, &"swell")
	for view: int in range(2):
		lab.set_view(view)
		await sample_case("near" if view == 0 else "elevated", "high_stress", viewport_rid)


func sample_case(view: String, tier: String, viewport_rid: RID) -> void:
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var framebuffer: Vector2i = root.get_texture().get_image().get_size()
	var previous: int = Time.get_ticks_usec()
	var start: int = previous
	var frame_times: Array[float] = []
	var gpu_times: Array[float] = []
	while Time.get_ticks_usec() - start < SAMPLE_SECONDS * 1000000.0:
		await process_frame
		var now: int = Time.get_ticks_usec()
		frame_times.append(float(now - previous) / 1000.0)
		gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		previous = now
	var fps: float = frame_times.size() * 1000000.0 / (previous - start)
	frame_times.sort()
	gpu_times.sort()
	var viewport_scale: float = root.scaling_3d_scale
	var resolution := Vector2i(Vector2(framebuffer) * viewport_scale)
	print("%s,%s,window=%s,framebuffer=%s,render=%s,fps=%.1f,p50_ms=%.2f,p95_ms=%.2f,gpu_p50_ms=%.2f" % [
		view, tier, DisplayServer.window_get_size(), framebuffer, resolution, fps,
		percentile(frame_times, 0.50), percentile(frame_times, 0.95), percentile(gpu_times, 0.50)])


func percentile(values: Array[float], quantile: float) -> float:
	return values[clampi(ceili(quantile * values.size()) - 1, 0, values.size() - 1)]
