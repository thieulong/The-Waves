extends "res://tools/rooftop_evidence.gd"

const SHIP_EVIDENCE_OUTPUT := "res://reports-local/m08"
const BOW := [Vector3(0.40, 1.66, -5.1), Vector3(-20.0, 2.72, -64.0), 71.0]
const PAVILION := [Vector3(2.20, 1.68, 9.1), Vector3(-0.75, 2.85, -15.0), 75.0]
const SIDE := [Vector3(3.10, 1.68, -1.9), Vector3(12.2, -2.4, -10.1), 73.0]
const WASH_VIEW := [Vector3(-1.95, 1.67, 3.25), Vector3(-5.5, 0.10, -3.0), 68.0]
const BERTH_VIEW := [Vector3(46.0, 32.0, 54.0), Vector3(0.0, 9.5, -8.0), 60.0]
var crest_age: float


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var output: String = ProjectSettings.globalize_path(SHIP_EVIDENCE_OUTPUT)
	if arguments.has("--environment"):
		output = output.path_join("environment")
	elif arguments.has("--water"):
		output = output.path_join("water")
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	lab = APARTMENT.instantiate()
	root.add_child(lab)
	state = lab.ocean_state
	view_camera = lab.observer.camera
	view_camera.top_level = true
	lab.set_quality(2)
	crest_age = state.tsunami.signed_distance(CoastalLayout.SHIP_CENTER, 0.0) / state.tsunami.speed
	print("Renderer: %s / %s / %s" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	if arguments.has("--benchmark"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await benchmark_ship()
	elif arguments.has("--lighting"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await benchmark_lighting(output)
	elif arguments.has("--clip"):
		await capture_ship_walkthrough(output)
	elif arguments.has("--environment"):
		await capture_environment(output)
	elif arguments.has("--water"):
		lab.set_quality(3)
		await capture_water(output)
	else:
		await capture_ship_views(output)
	lab.weather.stop()
	lab.apartment_audio.set_process(false)
	lab.apartment_audio.stop_all()
	await create_timer(0.16).timeout
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)


func capture_water(output: String) -> void:
	await create_timer(1.0).timeout
	lab.set_view(1)
	seek(0.0)
	world_pose(Vector3(75, 8, -995), Vector3(10, 3, -1340), 68.0)
	await save_frame(output.path_join("deep-water.png"))
	seek(26.0)
	await save_frame(output.path_join("offshore-wave.png"))
	seek(43.2)
	world_pose(Vector3(28, 74, -802), Vector3(-86, 22, -958), 67.0)
	await save_frame(output.path_join("coastal-impact.png"))
	seek(66.0)
	world_pose(Vector3(54, 57, -291), Vector3(11, 16, -461), 72.0)
	await save_frame(output.path_join("urban-inundation.png"))
	seek(78.85)
	lab.set_view(0)
	pose(GLASS)
	await save_frame(output.path_join("glass-impact.png"))
	seek(112.0)
	await save_frame(output.path_join("glass-surge.png"))
	lab.set_view(1)
	select_pose(1, LIP)
	seek(83.5)
	await save_frame(output.path_join("roof-overflow.png"))
	select_pose(1, WASH)
	seek(161.0)
	await save_frame(output.path_join("roof-recession.png"))
	lab.set_view(2)
	seek(crest_age - 3.1)
	fixed_pose([Vector3(46, 69, 31), Vector3(0, 28, -22), 69.0])
	await save_frame(output.path_join("river-bend.png"))
	seek(crest_age - 1.6)
	ship_pose(SIDE)
	await save_frame(output.path_join("ship-lateral-impact.png"))
	seek(crest_age + 28.0)
	ship_pose(PAVILION)
	await save_frame(output.path_join("ship-surge.png"))


func benchmark_lighting(output: String) -> void:
	var folder: String = output.path_join("lighting")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		evidence_failed = true
		return
	var environment: Environment = lab.world_environment.environment
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	print("V-Sync mode: %s (0 = disabled)" % DisplayServer.window_get_vsync_mode())
	for feature: String in ["low", "medium", "high", "ultra", "without-ssil", "without-ssr", "without-taa", "volumetric"]:
		var tier: int = ["low", "medium", "high", "ultra"].find(feature)
		lab.set_quality(3 if tier < 0 else tier)
		environment.ssil_enabled = lab.quality == 3 and feature != "without-ssil"
		environment.ssr_enabled = lab.quality == 3 and feature != "without-ssr"
		root.use_taa = lab.quality == 3 and feature != "without-taa"
		environment.volumetric_fog_enabled = feature == "volumetric"
		environment.volumetric_fog_density = 0.008
		environment.volumetric_fog_length = 170.0
		lab.set_view(0)
		pose(ROOM)
		await sample_case("apartment/room", feature, viewport_rid)
		await save_frame(folder.path_join(feature + "-room.png"))
		lab.set_view(1)
		world_pose(Vector3(138.0, 34.5, 96.0), Vector3(129.0, 2.4, 55.0), 69.0)
		await sample_case("rooftop/wet-street", feature, viewport_rid)
		await save_frame(folder.path_join(feature + "-street.png"))


func capture_environment(output: String) -> void:
	await create_timer(1.0).timeout
	for shot: Array in [
		["apartment", ROOM], ["mattress-and-blanket", BED],
		["opposite-residences", FRONT], ["coastal-skyline", OCEAN], ["highway", RIGHT],
	]:
		pose(shot[1])
		await save_frame(output.path_join(shot[0] + ".png"))
	lab.set_view(1)
	select_pose(1, DECK)
	await save_frame(output.path_join("rooftop.png"))
	lab.set_view(2)
	fixed_pose(BERTH_VIEW)
	await save_frame(output.path_join("ship-exterior.png"))
	ship_pose(PAVILION)
	await save_frame(output.path_join("ship-pavilion.png"))


func ship_pose(view: Array) -> void:
	if lab.current_view != 2:
		lab.set_view(2)
	var ship: Node3D = lab.ship
	world_pose(ship.to_global(view[0]), ship.to_global(view[1]), view[2])


func fixed_pose(view: Array) -> void:
	var site: Vector2 = CoastalLayout.SHIP_CENTER
	var origin := Vector3(site.x, 0.0, site.y)
	world_pose(origin + view[0], origin + view[1], view[2])


func capture_ship_views(output: String) -> void:
	await create_timer(1.0).timeout
	lab.set_view(2)
	for shot: Array in [
		["01-wooden-ship-and-river", BERTH_VIEW, 0.0, false],
		["02-open-pavilion", PAVILION, 0.0, true],
		["03-bow-and-ocean", BOW, 0.0, true],
		["04-floating-guides-and-quay", [Vector3(-31.0, 15.3, -27.0), Vector3(-4.0, 5.8, 4.0), 63.0], 0.0, false],
		["05-ordinary-deck-roll", SIDE, 6.2, true],
		["06-distant-wave-from-bow", BOW, 22.0, true],
		["07-leading-rise", [Vector3(68.0, 62.0, 44.0), Vector3(0.0, 23.5, -12.0), 61.0], crest_age - 1.55, false],
		["08-crest-aboard", BOW, crest_age - 0.58, true],
		["09-side-impact-and-foam", SIDE, crest_age - 0.85, true],
		["10-deck-wash", WASH_VIEW, crest_age - 0.77, true],
		["11-sustained-floating-ship", [Vector3(56.0, 70.0, 45.0), Vector3(0.0, 42.0, -3.0), 67.0], crest_age + 28.0, false],
		["12-flooded-pavilion-outlook", PAVILION, crest_age + 27.0, true],
		["13-recession-at-berth", [Vector3(55.0, 52.0, 43.0), Vector3(0.0, 19.0, 0.0), 60.0], crest_age + 134.0, false],
		["14-ordinary-berth-after-recession", BERTH_VIEW, 307.0, false],
	]:
		var elapsed: float = shot[2]
		seek(elapsed)
		if shot[0] == "05-ordinary-deck-roll":
			state.reset_event()
			state.paused = true
			state.sim_time = elapsed
			state.time_changed.emit()
		if shot[3]:
			ship_pose(shot[1])
		else:
			fixed_pose(shot[1])
		await save_frame(output.path_join(shot[0] + ".png"))
	seek(116.0)
	lab.toggle_hud(true)
	lab.get_node("HUD/DevelopmentDisplay").hide()
	ship_pose(BOW)
	await save_frame(output.path_join("15-shared-clock-ship.png"))
	lab.set_view(0)
	pose(GLASS)
	await save_frame(output.path_join("16-shared-clock-apartment.png"))
	lab.set_view(1)
	select_pose(1, ROOF)
	await save_frame(output.path_join("17-shared-clock-rooftop.png"))
	lab.set_view(2)
	lab.reset_lab()
	ship_pose(BOW)
	await save_frame(output.path_join("18-ship-reset.png"))
	lab.toggle_hud(false)
	lab.set_view(0)
	pose(FRONT)
	await save_frame(output.path_join("19-apartment-front.png"))
	pose(RIGHT)
	await save_frame(output.path_join("20-apartment-highway.png"))
	pose(OCEAN)
	await save_frame(output.path_join("21-apartment-ocean.png"))
	lab.set_view(1)
	world_pose(Vector3(126.0, 35.51, 106.85), Vector3(128.5, 32.8, 107.4), 63.0)
	await save_frame(output.path_join("22-central-ladder.png"))
	view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view_camera.size = 280.0
	lab.weather.hide()
	lab.world_environment.environment.fog_enabled = false
	view_camera.global_position = Vector3(-12, 290, 30)
	view_camera.rotation_degrees = Vector3(-90, 0, 0)
	await save_frame(output.path_join("23-urban-plan.png"))
	view_camera.size = 610.0
	view_camera.global_position = Vector3(-345, 580, -655)
	await save_frame(output.path_join("24-curved-river-plan.png"))
	view_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	lab.weather.show()
	lab.world_environment.environment.fog_enabled = true
	lab.set_view(1)
	select_pose(1, DECK)
	await save_frame(output.path_join("25-rooftop-neighbours.png"))
	select_pose(1, ROOF)
	await save_frame(output.path_join("26-rooftop-approach-corridor.png"))
	lab.set_view(0)
	seek(58.0)
	pose(OCEAN)
	await save_frame(output.path_join("27-wave-between-coastal-towers.png"))


func benchmark_ship() -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	print("V-Sync mode: %s (0 = disabled)" % DisplayServer.window_get_vsync_mode())
	for course: Array in [
		["apartment/ordinary", 0, ROOM, 0.0],
		["roof/ordinary", 1, ROOF, 0.0],
		["ship/ordinary", 2, PAVILION, 0.0],
		["ship/distant", 2, BOW, 19.0],
		["ship/rise", 2, BOW, crest_age - 4.4],
		["ship/lateral-impact", 2, SIDE, crest_age - 2.46],
		["ship/sustained", 2, PAVILION, crest_age + 24.0],
		["ship/recession", 2, SIDE, crest_age + 154.0],
	]:
		lab.set_view(course[1])
		seek(course[3], false)
		if course[1] == 0:
			pose(course[2])
		elif course[1] == 1:
			select_pose(1, course[2])
		await ship_benchmark_case(course[0], course[2], viewport_rid)
	seek(111.0, false)
	var transitions: Array[float] = []
	for i: int in range(15):
		var start: int = Time.get_ticks_usec()
		lab.set_view(i % 3)
		match i % 3:
			0: pose(GLASS)
			1: select_pose(1, ROOF)
			2: ship_pose(BOW)
		await RenderingServer.frame_post_draw
		transitions.append((Time.get_ticks_usec() - start) / 1000.0)
		await create_timer(0.21).timeout
	transitions.sort()
	print("Perspective switch to drawn frame, 15 switches: p50=%.2f ms, max=%.2f ms" % [
		transitions[7], transitions.back()])


func ship_benchmark_case(label: String, view: Array, viewport_rid: RID) -> void:
	if lab.current_view == 2:
		ship_pose(view)
		var follow: Callable = func() -> void: ship_pose(view)
		state.time_changed.connect(follow)
		await sample_case("city", "high/" + label, viewport_rid)
		state.time_changed.disconnect(follow)
	else:
		await sample_case("city", "high/" + label, viewport_rid)


func capture_ship_walkthrough(output: String) -> void:
	var folder: String = output.path_join("walkthrough-frames")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		evidence_failed = true
		return
	seek(0.0)
	await create_timer(0.65).timeout
	lab.set_view(2)
	state.trigger_tsunami()
	var late_pose := [Vector3(58.0, 63.0, 44.0), Vector3(0.0, 28.0, -12.0), 61.0]
	for frame: int in range(960):
		var clip: float = frame / 30.0
		var age: float
		if clip < 6.0:
			age = clip
		elif clip < 13.0:
			age = lerpf(6.0, crest_age - 6.0, (clip - 6.0) / 7.0)
		elif clip < 22.0:
			age = crest_age - 6.0 + clip - 13.0
		elif clip < 27.0:
			age = 111.0 + clip - 22.0
		else:
			age = 116.0 + (clip - 27.0) * 38.2
		state.sim_time = age
		state.time_changed.emit()
		if clip < 2.4:
			fixed_pose(BERTH_VIEW)
		elif clip < 6.0:
			var weight: float = smoothstep(2.4, 5.85, clip)
			var from: Vector3 = PAVILION[0]
			var to: Vector3 = BOW[0]
			var direction_from: Vector3 = PAVILION[1]
			var direction_to: Vector3 = BOW[1]
			ship_pose([from.lerp(to, weight), direction_from.lerp(direction_to, weight), 72.0])
		elif clip < 13.0:
			ship_pose(BOW)
		elif clip < 15.5:
			fixed_pose(late_pose)
		elif clip < 17.0:
			ship_pose(SIDE)
		elif clip < 19.1:
			ship_pose(WASH_VIEW)
		elif clip < 22.0:
			ship_pose(BOW)
		elif clip < 24.0:
			if lab.current_view != 0:
				lab.set_view(0)
			pose(GLASS)
		elif clip < 25.5:
			select_pose(1, ROOF)
		elif clip < 27.0:
			ship_pose(PAVILION)
		else:
			var blend: float = smoothstep(27.0, 31.4, clip)
			var eye: Vector3 = late_pose[0]
			var eye_end: Vector3 = BERTH_VIEW[0]
			var target: Vector3 = late_pose[1]
			var target_end: Vector3 = BERTH_VIEW[1]
			fixed_pose([eye.lerp(eye_end, blend), target.lerp(target_end, blend), 61.0])
		if frame == 660:
			lab.toggle_hud(true)
			lab.get_node("HUD/DevelopmentDisplay").hide()
		elif frame == 810:
			lab.toggle_hud(false)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder.path_join("%04d.png" % frame)) != OK:
			evidence_failed = true
			return
	print("Captured 960 viewport frames.")
