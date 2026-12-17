extends "res://tools/realism_evidence.gd"

const RELEASE_OUTPUT := "res://reports-local/m09"


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var output: String = ProjectSettings.globalize_path(RELEASE_OUTPUT)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	lab = ENTRY.instantiate()
	active_preview = lab.get_node("ExperienceMenu")
	active_preview.settings_path = "user://release-evidence-%d.cfg" % OS.get_process_id()
	root.add_child(lab)
	state = lab.ocean_state
	view_camera = lab.observer.camera
	view_camera.top_level = true
	crest_age = state.tsunami.signed_distance(CoastalLayout.SHIP_CENTER, 0.0) / state.tsunami.speed
	active_preview.options.quality = 3
	active_preview.apply_options(false)
	if OS.get_cmdline_user_args().has("--walkthrough"):
		await walkthrough()
	else:
		await capture_interface(output)
	lab.soundscape.stop_all()
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)


func capture_interface(output: String) -> void:
	await create_timer(0.74).timeout
	await save_frame(output.path_join("title.png"))
	active_preview.show_screen(active_preview.Screen.LOCATIONS)
	await save_frame(output.path_join("perspective-selection.png"))
	active_preview.open_settings(active_preview.Screen.TITLE)
	await save_frame(output.path_join("settings-display.png"))
	var scroll: ScrollContainer = active_preview.content.find_children("*", "ScrollContainer", true, false)[0]
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await save_frame(output.path_join("settings-observation.png"))
	active_preview.open_guide(active_preview.Screen.TITLE)
	await save_frame(output.path_join("controls.png"))
	active_preview.show_screen(active_preview.Screen.ABOUT)
	await save_frame(output.path_join("about.png"))
	active_preview.show_screen(active_preview.Screen.LOCATIONS)
	active_preview.start_location(0)
	pose(ROOM)
	await create_timer(0.55).timeout
	await save_frame(output.path_join("first-session.png"))
	active_preview.show_screen(active_preview.Screen.PAUSE)
	await save_frame(output.path_join("pause.png"))


func walkthrough() -> void:
	active_preview.options.guide_seen = true
	await create_timer(2.7).timeout
	active_preview.show_screen(active_preview.Screen.LOCATIONS)
	await create_timer(2.4).timeout
	active_preview.start_location(2)
	ship_follow = func() -> void: ship_pose(PAVILION)
	state.time_changed.connect(ship_follow)
	await create_timer(4.3).timeout
	state.trigger_tsunami()
	await play_until(crest_age - 6.0, 8.0)
	state.time_changed.disconnect(ship_follow)
	ship_follow = func() -> void: ship_pose(SIDE)
	state.time_changed.connect(ship_follow)
	await play_until(crest_age + 6.0, 1.0)
	await play_until(75.75, 8.0)
	state.time_changed.disconnect(ship_follow)
	lab.set_view(0)
	pose(GLASS)
	await play_until(81.7, 1.0)
	select_pose(1, LIP)
	await play_until(88.5, 1.0)
	await play_until(113.0, 8.0)
	lab.set_view(0)
	pose(GLASS)
	await play_until(118.0, 1.0)
	select_pose(1, WASH)
	await play_until(170.0, 8.0)
	await play_until(176.0, 1.0)
	print("Release walkthrough recorded with one uninterrupted event and the live audio mixer.")


func play_until(time: float, speed: float) -> void:
	print("Walkthrough chapter frame %d, simulation %.2f–%.2f s, %d×" %
		[Engine.get_process_frames(), state.sim_time, time, int(speed)])
	state.playback_speed = speed
	while state.sim_time < time:
		await process_frame
