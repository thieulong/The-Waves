extends "res://tools/apartment_evidence.gd"

const OUTPUT_M05 := "res://reports-local/m05"
const ROOF := [Vector3(126.0, 35.48, 97.1), Vector3(109.6, 32.7, 26), 71.0]
const DECK := [Vector3(123.0, 35.51, 109.7), Vector3(130.0, 34.1, 99.5), 73.0]
const LIP := [Vector3(126.1, 35.54, 98.4), Vector3(120.0, 34.15, 82.0), 73.0]
const WASH := [Vector3(123.0, 35.53, 101.2), Vector3(131.3, 33.90, 96.4), 73.0]


func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Rooftop evidence requires a graphical renderer.")
		quit(1)
		return
	var output: String = ProjectSettings.globalize_path(OUTPUT_M05)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	lab = APARTMENT.instantiate()
	root.add_child(lab)
	state = lab.ocean_state
	view_camera = lab.observer.camera
	view_camera.top_level = true
	lab.set_quality(2)
	print("Renderer: %s / %s / %s" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.has("--benchmark"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await benchmark_rooftop()
	elif arguments.has("--clip"):
		await capture_rooftop_clip(output)
	else:
		await capture_rooftop_views(output)
	lab.apartment_audio.set_process(false)
	lab.apartment_audio.stop_all()
	await create_timer(0.15).timeout
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)


func select_pose(location: int, world_view: Array) -> void:
	if lab.current_view != location:
		lab.set_view(location)
	world_pose(world_view[0], world_view[1], world_view[2])


func capture_rooftop_views(output: String) -> void:
	await create_timer(1.0).timeout
	for shot: Array in [
		["01-ordinary-rooftop", DECK, 0.0],
		["02-rooftop-ocean-view", ROOF, 0.0],
		["03-distant-crest-from-roof", ROOF, 53.0],
		["04-inundation-front-from-roof", LIP, 78.0],
		["05-crest-rooftop-lookout", LIP, 84.10],
		["06-crest-overflow-and-foam", WASH, 83.75],
		["07-sustained-flooded-city", ROOF, 112.0],
		["08-roof-film-during-hold", WASH, 116.0],
		["09-receding-water-and-wet-roof", WASH, 171.0],
		["10-drained-rooftop", DECK, 300.0],
	]:
		select_pose(1, shot[1])
		seek(shot[2])
		await save_frame(output.path_join(shot[0] + ".png"))
	lab.toggle_hud(true)
	select_pose(1, ROOF)
	seek(113.0)
	await save_frame(output.path_join("11-rooftop-shared-clock.png"))
	lab.set_view(0)
	pose(GLASS)
	await save_frame(output.path_join("12-apartment-same-clock.png"))
	lab.set_view(1)
	lab.reset_lab()
	select_pose(1, ROOF)
	await save_frame(output.path_join("13-roof-reset.png"))
	lab.toggle_hud(false)
	select_pose(1, [Vector3(166, 62.0, 143.0), Vector3(123.0, 34.0, 102.0), 54.0])
	await save_frame(output.path_join("14-rooftop-site-and-taller-neighbours.png"))
	lab.set_view(0)
	pose(GLASS)
	seek(80.0)
	await save_frame(output.path_join("15-apartment-full-submersion.png"))


func benchmark_rooftop() -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	print("V-Sync mode: %s (0 = disabled)" % DisplayServer.window_get_vsync_mode())
	for phase: Array in [
		["apartment/room", 0, ROOM, 0.0],
		["apartment/highway", 0, RIGHT, 0.0],
		["apartment/ocean", 0, OCEAN, 0.0],
		["roof/ordinary", 1, ROOF, 0.0],
		["roof/distant-crest", 1, ROOF, 51.0],
		["roof/urban-flood", 1, LIP, 77.2],
		["roof/peak", 1, WASH, 82.37],
		["roof/hold", 1, ROOF, 109.0],
		["roof/recession", 1, WASH, 169.0],
	]:
		lab.set_view(phase[1])
		if phase[1] == 0:
			pose(phase[2])
		else:
			select_pose(1, phase[2])
		seek(phase[3], false)
		await sample_case("city", "high/" + phase[0], viewport_rid)
	seek(117.0, false)
	var transition_frame_ms: Array[float] = []
	for index: int in range(12):
		var location: int = index % 2
		var start: int = Time.get_ticks_usec()
		lab.set_view(location)
		if location == 0:
			pose(GLASS)
		else:
			select_pose(1, ROOF)
		await RenderingServer.frame_post_draw
		transition_frame_ms.append((Time.get_ticks_usec() - start) / 1000.0)
		await create_timer(0.22).timeout
	transition_frame_ms.sort()
	print("Perspective switch to drawn frame, 12 switches: p50=%.2f ms, max=%.2f ms at %.2f s" % [
		transition_frame_ms[5], transition_frame_ms.back(), state.sim_time])


func capture_rooftop_clip(output: String) -> void:
	var sequence: String = output.path_join("walkthrough-frames")
	if DirAccess.make_dir_recursive_absolute(sequence) != OK:
		evidence_failed = true
		return
	lab.toggle_hud(true)
	seek(0.0)
	await create_timer(0.8).timeout
	for index: int in range(960):
		var seconds: float = index / 30.0
		if seconds < 4.0:
			if seconds < 2.0:
				pose(FRONT)
			else:
				pose(OCEAN)
			state.sim_time = seconds
		elif seconds < 8.0:
			var blend: float = smoothstep(4.0, 7.7, seconds)
			var from: Vector3 = DECK[0]
			var to: Vector3 = ROOF[0]
			var target_from: Vector3 = DECK[1]
			var target_to: Vector3 = ROOF[1]
			select_pose(1, [from.lerp(to, blend), target_from.lerp(target_to, blend), 71.0])
			state.sim_time = seconds
		else:
			if not state.tsunami.active:
				state.sim_time = 0.0
				state.trigger_tsunami()
				state.paused = true
			if seconds < 15.0:
				select_pose(1, ROOF)
				state.sim_time = 4.0 + (seconds - 8.0) * 11.0
			elif seconds < 22.0:
				var angle: float = smoothstep(15.5, 16.95, seconds)
				var eye_from: Vector3 = LIP[0]
				var eye_to: Vector3 = WASH[0]
				var look_from: Vector3 = LIP[1]
				var look_to: Vector3 = WASH[1]
				select_pose(1, [eye_from.lerp(eye_to, angle), look_from.lerp(look_to, angle), 73.0])
				state.sim_time = 81.0 + seconds - 15.0
			elif seconds < 26.0:
				if seconds < 24.0:
					if lab.current_view != 0:
						lab.set_view(0)
					pose(GLASS)
				else:
					select_pose(1, ROOF)
				state.sim_time = 110.0 + seconds - 22.0
			elif seconds < 30.5:
				select_pose(1, WASH)
				state.sim_time = 114.0 + (seconds - 26.0) * 41.0
			else:
				if lab.current_view != 0:
					lab.set_view(0)
				pose(RIGHT)
				state.sim_time = 298.5 + (seconds - 30.5) * 8.0
		state.time_changed.emit()
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(sequence.path_join("%04d.png" % index)) != OK:
			evidence_failed = true
			return
	print("Captured 960 viewport frames.")
