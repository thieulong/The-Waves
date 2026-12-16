extends "res://tools/ocean_evidence.gd"

const APARTMENT := preload("res://dreams/the_waves/apartment/apartment.tscn")
const APARTMENT_OUTPUT := "res://reports-local/m04_1"
const ROOM_SHIFT := Vector3.UP * (ApartmentLayout.FLOOR - 18.0)
const HOLD_END := 80.0 + 195.0 * 0.47 / 25.0 + ApartmentLayout.SURGE_HOLD
# Observer eye coordinates and targets are world-space, in metres.
const ROOM := [Vector3(2.38, 19.66, -2.33), Vector3(-1.72, 18.93, 0.70), 78.0]
const BED := [Vector3(0.85, 19.61, -1.82), Vector3(-1.88, 18.40, 0.28), 71.0]
const FRONT := [Vector3(0.53, 19.61, -0.57), Vector3(43, 16.0, -5.8), 71.0]
const RIGHT := [Vector3(1.77, 19.60, 1.54), Vector3(20.4, -10.2, 44.0), 72.0]
const OCEAN := [Vector3(0.35, 19.61, -1.38), Vector3(-7, 16.0, -95.0), 71.0]
const GLASS := [Vector3(0.15, 19.54, -1.37), Vector3(-6.0, 18.74, -32.0), 72.0]

var view_camera: Camera3D


func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Apartment evidence requires a graphical renderer.")
		quit(1)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var output_dir: String = ProjectSettings.globalize_path("res://reports-local/m03_1/after"
		if args.has("--refinement") else APARTMENT_OUTPUT)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		quit(1)
		return
	var ignore_marker := FileAccess.open("res://reports-local/.gdignore", FileAccess.WRITE)
	if ignore_marker == null:
		quit(1)
		return
	ignore_marker.close()
	lab = APARTMENT.instantiate()
	root.add_child(lab)
	state = lab.get_node("OceanState")
	view_camera = lab.observer.camera
	view_camera.top_level = true
	lab.set_quality(2)
	print("Renderer: %s / %s / %s" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	if args.has("--benchmark"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await benchmark_apartment()
	elif args.has("--clip"):
		await capture_walkthrough(output_dir)
	else:
		await capture_apartment(output_dir)
	lab.apartment_audio.stop_all()
	await create_timer(0.08).timeout
	quit(1 if evidence_failed else 0)


func pose(view: Array) -> void:
	view_camera.global_position = view[0] + ROOM_SHIFT
	view_camera.look_at(view[1] + ROOM_SHIFT, Vector3.UP)
	view_camera.fov = view[2]


func capture_apartment(output_dir: String) -> void:
	pose(ROOM)
	await create_timer(1.5).timeout
	for entry: Array in [
		["01-room", ROOM, 0.0],
		["02-bed-and-carpet", BED, 0.0],
		["03-front-window", FRONT, 0.0],
		["04-highway-window", RIGHT, 0.0],
		["05-ocean-window", OCEAN, 0.0],
		["06-distant-approach", OCEAN, 7.0],
		["07-close-approach", OCEAN, 77.0],
		["08-initial-glass-impact", GLASS, 78.9],
		["09-partial-submersion", GLASS, 79.06],
		["10-sustained-waterline", GLASS, 96.0],
		["11-recession-and-droplets", GLASS, HOLD_END + 14.0],
		["12-dry-interior-at-crest", ROOM, 80.0],
		["13-surge-front-and-highway", FRONT, 132.0],
		["14-empty-post-event-highway", RIGHT, 300.0],
		["15-flooded-city", RIGHT, 130.0],
		["16-tv-and-belongings", [Vector3(-1.42, 19.68, -1.55), Vector3(2.59, 18.74, 0.28), 74.0], 0.0],
		["17-late-hold", GLASS, 143.0],
	]:
		pose(entry[1])
		var age: float = entry[2]
		seek(age)
		if entry[0].begins_with("11-"):
			# Reconstruct the wetness history along the recession.
			seek(80.0)
			for seconds: int in range(81, ceili(age) + 1):
				state.sim_time = minf(seconds, age)
				state.time_changed.emit()
		await save_frame(output_dir.path_join(entry[0] + ".png"))
	pose([Vector3(-6.5, 27.1, -8.8), Vector3(0.3, 18.2, -0.7), 54.0])
	seek(78.9)
	await save_frame(output_dir.path_join("19-exterior-surface-foam.png"))
	seek(0.0)
	var environment: Environment = lab.world_environment.environment
	var saved_fog: bool = environment.fog_enabled
	environment.fog_enabled = false
	view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view_camera.size = 255.0
	view_camera.global_position = Vector3(-19, 310, 33)
	view_camera.rotation_degrees = Vector3(-90, 0, 0)
	await save_frame(output_dir.path_join("18-top-down-layout.png"))
	environment.fog_enabled = saved_fog
	if output_dir.ends_with("/m04_1"):
		view_camera.size = 1210.0
		view_camera.global_position = Vector3(-15, 680, -298.0)
		environment.fog_enabled = false
		await save_frame(output_dir.path_join("20-full-top-down.png"))
		environment.fog_enabled = saved_fog
		view_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		world_pose(Vector3(-28.5, 4.1, -27.0), Vector3(-14.0, 4.8, 19.0), 71.0)
		await save_frame(output_dir.path_join("21-park-and-housing.png"))
		world_pose(Vector3(-120.4, 6.5, 86.0), Vector3(-147.8, 4.1, 89.0), 72.0)
		await save_frame(output_dir.path_join("22-commercial-street.png"))
		world_pose(Vector3(-267.4, 66.0, -885.0), Vector3(-286.0, -1.0, -740.0), 66.0)
		await save_frame(output_dir.path_join("23-river-and-harbour.png"))
		world_pose(Vector3(0.0, 82.0, -793.0), Vector3(0.0, 0.0, -926.0), 65.0)
		await save_frame(output_dir.path_join("24-ordinary-coast.png"))
		seek(45.0)
		await save_frame(output_dir.path_join("25-coastal-arrival.png"))
		world_pose(Vector3(9.0, 91.0, -202.0), Vector3(-16.0, 3.0, -450.0), 67.0)
		seek(65.0)
		await save_frame(output_dir.path_join("26-progressive-urban-flooding.png"))
		world_pose(Vector3(-15.0, 40.0, 21.0), Vector3(6.0, 2.0, -20.0), 67.0)
		seek(0.0)
		await save_frame(output_dir.path_join("27-dry-land-under-studio.png"))
		var waterfront := [Vector3(-0.30, 19.64, -1.79), Vector3(-8.0, 19.01, -110.0), 59.0]
		pose(waterfront)
		await save_frame(output_dir.path_join("28-distant-coast-from-studio.png"))
		seek(35.0)
		await save_frame(output_dir.path_join("29-wave-beyond-city.png"))


func world_pose(eye: Vector3, target: Vector3, fov: float) -> void:
	pose([eye - ROOM_SHIFT, target - ROOM_SHIFT, fov])


func seek(seconds: float, freeze: bool = true) -> void:
	set_event_age(seconds, freeze)


func benchmark_apartment() -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	print("V-Sync mode: %s (0 = disabled)" % DisplayServer.window_get_vsync_mode())
	for entry: Array in [
		["room", ROOM, 0.0], ["front", FRONT, 0.0], ["highway", RIGHT, 0.0], ["ocean", OCEAN, 0.0],
		["distant-crest", OCEAN, 8.0], ["close-crest", OCEAN, 73.5],
		["peak-glass", GLASS, 78.2], ["surge", GLASS, 125.0],
		["recession", GLASS, HOLD_END + 13.0], ["post-event", RIGHT, 302.0],
	]:
		pose(entry[1])
		seek(entry[2], false)
		await sample_case("apartment", "high/" + entry[0], viewport_rid)


func capture_walkthrough(output_dir: String) -> void:
	var sequence: String = output_dir.path_join("walkthrough-frames")
	if DirAccess.make_dir_recursive_absolute(sequence) != OK:
		evidence_failed = true
		return
	var route := [
		[Vector3(0.22, 19.60, -1.26), Vector3(22, 18.0, -0.9)],
		[Vector3(1.51, 19.62, -1.25), Vector3(15, 11, 29)],
		[Vector3(1.67, 19.60, 1.59), Vector3(-1.7, 18.64, 0.38)],
		[Vector3(0.99, 19.61, 1.70), Vector3(-2.68, 19.35, 0.14)],
		[Vector3(0.35, 19.61, -1.38), Vector3(-7, 16.0, -95.0)],
	]
	seek(0.0)
	await create_timer(0.65).timeout
	for index: int in range(975):
		var real_seconds: float = index / 30.0
		if real_seconds < 6.0:
			var segment: float = real_seconds / 1.5
			var key: int = mini(floori(segment), route.size() - 2)
			var blend: float = smoothstep(0.0, 1.0, fposmod(segment, 1.0))
			var a: Vector3 = route[key][0]
			var b: Vector3 = route[key + 1][0]
			var look_a: Vector3 = route[key][1]
			var look_b: Vector3 = route[key + 1][1]
			var feet: Vector3 = a.lerp(b, blend)
			feet.y += sin(real_seconds * 11.0) * 0.020 * sin(blend * PI)
			var direction := (look_a - a).normalized().slerp((look_b - b).normalized(), blend)
			pose([feet, feet + direction * 5.0, 72.0])
			state.sim_time = real_seconds
		else:
			if not state.tsunami.active:
				seek(0.0)
				state.trigger_tsunami()
				state.paused = true
			if real_seconds < 13.0:
				pose(OCEAN)
				state.sim_time = 6.0 + (real_seconds - 6.0) * 10.0
			elif real_seconds < 19.0:
				var blend: float = smoothstep(13.0, 15.5, real_seconds)
				var eye: Vector3 = OCEAN[0].lerp(GLASS[0], blend)
				var target: Vector3 = OCEAN[1].lerp(GLASS[1], blend)
				pose([eye, target, 71.0])
				state.sim_time = 76.0 + real_seconds - 13.0
			elif real_seconds < 24.0:
				pose(GLASS)
				state.sim_time = 110.0 + real_seconds - 19.0
			else:
				var blend: float = smoothstep(24.0, 28.0, real_seconds)
				var eye: Vector3 = GLASS[0].lerp(RIGHT[0], blend)
				var target: Vector3 = GLASS[1].lerp(RIGHT[1], blend)
				pose([eye, target, 73.0])
				state.sim_time = 115.0 + (real_seconds - 24.0) * 22.0
		state.time_changed.emit()
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(sequence.path_join("%04d.png" % index)) != OK:
			evidence_failed = true
			return
	print("Captured 975 viewport frames.")
