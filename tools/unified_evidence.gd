extends "res://tools/ship_evidence.gd"

const ENTRY := preload("res://dreams/the_waves/scenes/the_waves.tscn")
const FINAL_OUTPUT := "res://reports-local/m07"


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var out: String = ProjectSettings.globalize_path(FINAL_OUTPUT)
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(1)
		return
	lab = ENTRY.instantiate()
	var ui: CanvasLayer = lab.get_node("ExperienceMenu")
	ui.settings_path = "user://m07-evidence-%d.cfg" % OS.get_process_id()
	root.add_child(lab)
	state = lab.ocean_state
	view_camera = lab.observer.camera
	view_camera.top_level = true
	crest_age = state.tsunami.signed_distance(CoastalLayout.SHIP_CENTER, 0.0) / state.tsunami.speed
	pose(OCEAN)
	await create_timer(0.75).timeout
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--benchmark"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		var start: int = Time.get_ticks_usec()
		ui.start_location(0)
		await RenderingServer.frame_post_draw
		print("Menu selection to first drawn world frame: %.2f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
		lab.set_quality(2)
		await benchmark_ship()
	elif args.has("--clip"):
		ui.start_location(2)
		lab.set_quality(2)
		await capture_ship_walkthrough(out)
	else:
		await save_frame(out.path_join("01-the-waves-menu.png"))
		ui.open_settings(ui.Screen.TITLE)
		await save_frame(out.path_join("02-settings.png"))
		ui.show_screen(ui.Screen.TITLE)
		ui.start_location(1)
		seek(100.0)
		select_pose(1, ROOF)
		ui.show_screen(ui.Screen.PAUSE)
		await save_frame(out.path_join("03-pause-and-selector.png"))
		ui.resume()
		lab.set_view(0)
		pose(GLASS)
		lab.toggle_hud(true)
		await save_frame(out.path_join("04-apartment-shared.png"))
		select_pose(1, ROOF)
		await save_frame(out.path_join("05-rooftop-shared.png"))
		ship_pose(PAVILION)
		await save_frame(out.path_join("06-ship-shared.png"))
	lab.apartment_audio.stop_all()
	await create_timer(0.19).timeout
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)
