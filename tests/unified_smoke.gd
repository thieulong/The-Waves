extends "res://tests/ship_smoke.gd"

const THE_WAVES := preload("res://the_waves/scenes/the_waves.tscn")


func run() -> void:
	var world: Node3D = THE_WAVES.instantiate()
	var menu: CanvasLayer = world.get_node("ExperienceMenu")
	var fixture := "user://m07-settings-%d.cfg" % OS.get_process_id()
	menu.settings_path = fixture
	root.add_child(world)
	await process_frame
	var state: OceanState = world.ocean_state
	var all_controls: Array[Node] = menu.get_node("MenuSurface").find_children("*", "Button", true, false)
	check(menu.screen == menu.Screen.TITLE and all_controls.size() == 5 and state.paused
		and world.controls_blocked and not world.hud_visible,
		"title menu offers perspective selection, settings, controls, about and exit while holding the new world")
	(all_controls[0] as Button).pressed.emit()
	check(menu.screen == menu.Screen.LOCATIONS, "primary title action opens the three-perspective page")
	var location_controls: Array[Node] = menu.get_node("MenuSurface").find_children("*", "Button", true, false)
	(location_controls[0] as Button).pressed.emit()
	await physics_frame
	check(world.current_view == 0 and menu.screen == menu.Screen.GAME and not state.tsunami.active,
		"a real title card starts the apartment in ordinary conditions")
	check(menu.hint.visible, "the first session presents its optional controls")
	menu.dismiss_first_hint()
	check(menu.options.guide_seen and not menu.hint.visible, "dismissing the guide stores its preference")
	state.reset_event()
	state.trigger_tsunami()
	seek_roof(state, 59.25)
	var vessel_pose: Transform3D = world.ship.global_transform
	menu.paused_before_menu = false
	menu.show_screen(menu.Screen.PAUSE)
	menu.start_location(2)
	check(world.ocean_state == state and state.tsunami.active and state.sim_time == 59.25
		and world.current_view == 2 and world.ship.global_transform.is_equal_approx(vessel_pose),
		"pause selector boards the moving ship without rebuilding its session")
	seek_roof(state, 59.25)
	world.set_view(1)
	check(world.rooftop.local_height == state.elevation_at(CoastalLayout.ROOFTOP_RESERVATION, state.sim_time),
		"rooftop stays synchronized with the same routed event")
	menu.show_screen(menu.Screen.PAUSE)
	menu.open_settings(menu.Screen.PAUSE)
	menu.change_setting(3, "quality")
	menu.change_setting(13.0, "time_of_day")
	menu.change_setting(2, "weather_mode")
	menu.change_setting(0.90, "sky_clarity")
	menu.change_setting(0.85, "wind_strength")
	menu.change_setting(0.65, "rain")
	menu.change_setting(false, "siren_enabled")
	menu.change_setting(0.0045, "sensitivity")
	menu.change_setting(true, "reduced_motion")
	menu.change_setting(0.42, "volume")
	menu.change_setting(3, "render_scale")
	menu.change_setting(80.0, "fov")
	menu.change_setting(1, "event_delay")
	check(is_equal_approx(world.time_of_day, 13.0) and world.weather_mode == 2
		and is_equal_approx(world.sky_clarity, 0.90) and is_equal_approx(world.wind_strength, 0.85)
		and not world.siren_enabled and not world.soundscape.siren_enabled,
		"time of day, weather mode, clarity, wind strength and siren toggle apply cleanly")
	check(menu.format_time_of_day(6.0) == "06:00 · Dawn"
		and menu.format_time_of_day(13.0) == "13:00 · Noon"
		and menu.format_time_of_day(17.25) == "17:15 · Golden Hour"
		and menu.format_time_of_day(18.25) == "18:15 · Dusk"
		and menu.format_time_of_day(22.0) == "22:00 · Night",
		"time of day slider readout formats clock and solar phase cleanly")
	menu.options = menu.DEFAULTS.duplicate()
	menu.load_options()
	check(menu.options.quality == 3 and is_equal_approx(menu.options.rain, 0.65)
		and is_equal_approx(menu.options.time_of_day, 13.0) and menu.options.weather_mode == 2
		and is_equal_approx(menu.options.sky_clarity, 0.90) and is_equal_approx(menu.options.wind_strength, 0.85)
		and not menu.options.siren_enabled
		and is_equal_approx(menu.options.sensitivity, 0.0045) and menu.options.reduced_motion
		and is_equal_approx(menu.options.volume, 0.42) and menu.options.render_scale == 3
		and menu.options.fov == 80.0 and menu.options.event_delay == 1 and menu.options.guide_seen,
		"ordinary settings, time/weather, siren toggle and guide dismissal persist in the project runtime path")
	menu.resume()
	seek_roof(state, 150.0)
	world.reset_lab()
	check(state.sim_time == 0.0 and not state.tsunami.active and world.current_view == 1
		and world.quality == 3 and root.use_taa and world.world_environment.environment.ssr_enabled
		and is_equal_approx(root.scaling_3d_scale, 0.85) and is_equal_approx(world.observer.camera.fov, 80.0)
		and is_equal_approx(state.rain_intensity, 0.65) and is_equal_approx(state.rain, 0.0)
		and world.coast.visible_vehicle_count == world.coast.vehicle_origins.size(),
		"reset restores water and traffic while keeping selected location and ordinary preferences")
	state.sim_time = 14.9
	menu._process(0.0)
	check(not state.tsunami.active, "optional timed observation waits until its configured delay")
	state.sim_time = 15.0
	menu._process(0.0)
	check(state.tsunami.active and state.tsunami.start_time == 15.0, "timed observation triggers the shared event")
	state.reset_event()
	var soundscape: Node3D = world.soundscape
	world.set_view(0)
	state.trigger_tsunami()
	var crest: float = state.tsunami.signed_distance(Vector2.ZERO, 0.0) / state.tsunami.speed
	seek_roof(state, crest - 10.0)
	state.paused = false
	soundscape._process(0.6)
	check(soundscape.approach > 0.35 and soundscape.environment_filter.cutoff_hz < 4500.0,
		"closed-room mix filters the environment and anticipates the sampled front")
	check(soundscape.siren_level == 0.0 and not soundscape.siren_player.playing
		and soundscape.siren_player.volume_db <= -79.0,
		"disabling the warning siren keeps it completely silent during tsunami approach")
	menu.change_setting(0, "weather_mode")
	soundscape._process(1.5)
	check(soundscape.rain_player.volume_db < -60.0 and soundscape.glass_player.volume_db < -60.0,
		"clear weather silences exterior and glass rain audio")
	menu.change_setting(1, "weather_mode")
	soundscape._process(1.5)
	check(soundscape.glass_player.volume_db > -35.0,
		"rainy weather restores glass rain audio scaled by rain intensity")
	seek_roof(state, crest + 25.0)
	state.paused = false
	soundscape._process(0.6)
	check(soundscape.local_rush > 0.12 and soundscape.approach == 0.0,
		"the hold replaces approach rumble with local rushing water")
	world.set_view(1)
	soundscape._process(1.1)
	check(soundscape.exposure > 0.95 and soundscape.environment_filter.cutoff_hz > 11500.0,
		"switching onto the roof opens the same soundscape filter")
	menu.return_to_title()
	menu.start_location(2)
	check(world.current_view == 2 and not state.tsunami.active and world.ship.global_position.y < 6.0,
		"returning to title and selecting a card opens a fresh observation")
	check(not menu.hint.visible, "the dismissed guide stays hidden in a second observation")
	menu.open_settings(menu.Screen.PAUSE)
	menu.restore_defaults()
	check(menu.options.event_delay == 0 and menu.options.guide_seen and world.observer.camera.fov == 70.0
		and is_equal_approx(menu.options.time_of_day, 18.25) and menu.options.weather_mode == 1
		and is_equal_approx(menu.options.sky_clarity, 0.65) and is_equal_approx(menu.options.wind_strength, 0.45)
		and menu.options.siren_enabled and world.siren_enabled and soundscape.siren_enabled
		and is_equal_approx(world.time_of_day, 18.25) and world.weather_mode == 1,
		"restore defaults returns manual observation, time/weather/siren defaults and preserves guide dismissal")
	check(menu.options.quality == 2 and menu.display_vsync_enabled() and Engine.max_fps == 0,
		"the default balances graphics and uses display pacing")
	if OS.has_feature("macos"):
		menu.change_setting(3, "fps_limit")
		check(menu.options.vsync and not menu.display_vsync_enabled() and Engine.max_fps == 60,
			"the macOS software cap takes priority while retaining the saved sync preference")
		menu.change_setting(0, "fps_limit")
		check(menu.display_vsync_enabled() and Engine.max_fps == 0,
			"unlimited restores display pacing without changing the sync preference")
	menu.resume()
	if DisplayServer.get_name() != "headless":
		await verify_keyboard(world, menu)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	world.soundscape.stop_all()
	await create_timer(0.21).timeout
	world.queue_free()
	await world.tree_exited
	await process_frame
	if failures == 0:
		print("PASS: unified smoke test")
	quit(1 if failures > 0 else 0)


func verify_keyboard(world: Node3D, menu: CanvasLayer) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(0.10).timeout
	press_key(KEY_ESCAPE)
	await create_timer(0.12).timeout
	check(menu.screen == menu.Screen.GAME and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"first Escape releases captured mouse without opening a competing panel")
	press_key(KEY_ESCAPE)
	await process_frame
	check(menu.screen == menu.Screen.PAUSE and world.ocean_state.paused,
		"second Escape opens the pause screen")
	press_key(KEY_ESCAPE)
	await process_frame
	check(menu.screen == menu.Screen.GAME and not world.ocean_state.paused, "Escape resumes from pause")
	world.toggle_hud(true)
	press_key(KEY_C)
	await process_frame
	check(menu.cinematic and not world.hud_visible and not world.panel.visible, "cinematic control hides gameplay HUD and controls")
	press_key(KEY_C)
	await process_frame
	press_key(KEY_H)
	await process_frame
	check(not menu.cinematic and world.hud_visible, "cinematic mode releases the normal HUD controls")
	world.set_view(0)
	var body: Node3D = world.observer
	var camera: Camera3D = body.camera
	check(body.previous_body_position.is_equal_approx(body.global_position)
		and body.physics_body_position.is_equal_approx(body.global_position)
		and is_equal_approx(camera.position.y, body.eye_level),
		"perspective teleport immediately snaps both render samples and eye height")
