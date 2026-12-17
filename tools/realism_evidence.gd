extends "res://tools/unified_evidence.gd"

const RELEASE_EVIDENCE := "res://reports-local/m08/review"
const STREET := [Vector3(54, 57, -291), Vector3(11, 16, -461), 72.0]
const SHORE := [Vector3(28, 74, -802), Vector3(-86, 22, -958), 67.0]
const DEEP := [Vector3(75, 8, -995), Vector3(10, 3, -1340), 68.0]
const RIVER := [Vector3(46, 69, 31), Vector3(0, 28, -22), 69.0]
const BERTH := [Vector3(46, 32, 54), Vector3(0, 9.5, -8), 60.0]

var ship_follow: Callable
var active_preview: CanvasLayer
var chosen_cases: Array


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var review: bool = arguments.has("--review")
	var baseline: bool = arguments.has("--m07")
	var playtest: bool = arguments.has("--playtest")
	var output: String = ProjectSettings.globalize_path(RELEASE_EVIDENCE).path_join("m07" if baseline else "current")
	if not review and DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	if not playtest:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	lab = ENTRY.instantiate()
	active_preview = lab.get_node("ExperienceMenu")
	active_preview.settings_path = "user://realism-evidence-%d.cfg" % OS.get_process_id()
	root.add_child(lab)
	state = lab.ocean_state
	if playtest:
		active_preview.options.quality = 3
		active_preview.apply_options(false)
		return
	view_camera = lab.observer.camera
	view_camera.top_level = true
	crest_age = state.tsunami.signed_distance(CoastalLayout.SHIP_CENTER, 0.0) / state.tsunami.speed
	chosen_cases = scenarios()
	active_preview.start_location(0)
	if not review:
		lab.set_quality(2 if baseline else 3)
	print("Renderer %s / %s / %s. VSync mode %d." % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name(),
		DisplayServer.window_get_vsync_mode()])
	if review:
		await visual_review(arguments)
	elif arguments.has("--profile"):
		await profile_world(arguments.has("--short"))
	elif arguments.has("--endurance"):
		await endurance()
	else:
		await capture_matches(output, arguments.has("--revised-water"))
	var sound: Node = lab.get_node_or_null("Soundscape")
	if sound == null:
		sound = lab.get_node("ApartmentAudio")
	sound.stop_all()
	await create_timer(0.18).timeout
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)


func visual_review(arguments: PackedStringArray) -> void:
	var start: int = arguments.find("--review") + 1
	if arguments.size() < start + 3:
		push_error("Use tools/visual_review.sh to select a location, preset and output directory.")
		evidence_failed = true
		return
	var location: int = ["apartment", "rooftop", "ship"].find(arguments[start])
	var preset: String = arguments[start + 1]
	var tier: int = ["low", "medium", "high", "ultra"].find(preset)
	var output: String = arguments[start + 2]
	if location < 0 or tier < 0 or not DirAccess.dir_exists_absolute(output):
		push_error("Invalid visual review location, preset or output directory.")
		evidence_failed = true
		return
	active_preview.options.quality = tier
	active_preview.options.guide_seen = true
	active_preview.hint.hide()
	active_preview.apply_options(false)
	print("Review preset %s, 3D scale %.3f, window %s" % [
		preset, root.scaling_3d_scale, DisplayServer.window_get_size()])
	var cases: Array = review_cases(location)
	var movie: bool = arguments.has("--review-video")
	var profile: bool = not movie and not arguments.has("--review-stills-only")
	var viewport_rid: RID = root.get_viewport_rid()
	if profile:
		RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	await create_timer(0.5).timeout
	for shot: Array in cases:
		place_at(shot, not movie)
		print("Visual review %s %s %s at %.2f s%s" % [
			arguments[start], preset, shot[0], shot[3], " (1x clip)" if movie else " (paused still)"])
		if movie:
			await create_timer(4.0).timeout
		else:
			await save_frame(output.path_join(shot[0] + ".png"))
			if profile:
				place_at(shot, false)
				await sample_case(shot[0], preset, viewport_rid)


func review_cases(location: int) -> Array:
	match location:
		0:
			return [
				["01-ordinary", 0, ROOM, 0.0, false],
				["02-approach", 0, OCEAN, 53.0, false],
				["03-crest", 0, GLASS, 78.85, false],
				["04-surge", 0, GLASS, 112.0, false],
				["05-recession", 0, GLASS, 177.0, false],
			]
		1:
			return [
				["01-ordinary", 1, DECK, 0.0, false],
				["02-approach", 1, ROOF, 53.0, false],
				["03-crest", 1, LIP, 83.25, false],
				["04-surge", 1, WASH, 112.0, false],
				["05-recession", 1, WASH, 177.0, false],
			]
		_:
			return [
				["01-ordinary", 2, PAVILION, 0.0, false],
				["02-approach", 2, BOW, 19.0, false],
				["03-crest", 2, SIDE, crest_age - 1.6, false],
				["04-surge", 2, PAVILION, crest_age + 24.0, false],
				["05-recession", 2, SIDE, crest_age + 126.0, false],
			]


func scenarios() -> Array:
	return [
		["01-apartment", 0, ROOM, 0.0, false],
		["02-residences", 0, FRONT, 0.0, false],
		["03-skyline", 0, OCEAN, 53.0, false],
		["04-rooftop", 1, DECK, 0.0, false],
		["05-city-rain", 1, ROOF, 0.0, false],
		["06-ship-interior", 2, PAVILION, 0.0, false],
		["07-berth", 2, BERTH, 0.0, true],
		["08-deep-water", 1, DEEP, 0.0, false],
		["09-wave-approach", 1, DEEP, 27.0, false],
		["10-coastal-impact", 1, SHORE, 43.2, false],
		["11-city-inundation", 1, STREET, 66.0, false],
		["12-glass-impact", 0, GLASS, 78.85, false],
		["13-roof-overflow", 1, LIP, 83.25, false],
		["14-river-bend", 2, RIVER, crest_age - 3.1, true],
		["15-ship-impact", 2, SIDE, crest_age - 1.6, false],
		["16-surge", 0, GLASS, 112.0, false],
		["17-recession", 1, WASH, 177.0, false],
	]


func place_at(shot: Array, frozen: bool) -> void:
	if ship_follow.is_valid() and state.time_changed.is_connected(ship_follow):
		state.time_changed.disconnect(ship_follow)
	lab.set_view(shot[1])
	seek(shot[3], frozen)
	if shot[1] == 0:
		pose(shot[2])
	elif shot[1] == 1:
		select_pose(1, shot[2])
	elif shot[4]:
		var site: Vector2 = CoastalLayout.SHIP_CENTER
		var origin := Vector3(site.x, 0, site.y)
		world_pose(origin + shot[2][0], origin + shot[2][1], shot[2][2])
	else:
		ship_pose(shot[2])
		if not frozen:
			var camera_pose: Array = shot[2]
			ship_follow = func() -> void: ship_pose(camera_pose)
			state.time_changed.connect(ship_follow)


func capture_matches(output: String, water_only: bool) -> void:
	var shots: Array = chosen_cases if not water_only else chosen_cases.slice(7)
	for shot: Array in shots:
		place_at(shot, true)
		await create_timer(0.30).timeout
		await save_frame(output.path_join(shot[0] + ".png"))


func profile_world(short: bool) -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	for tier: int in [2, 3]:
		lab.set_quality(tier)
		for index: int in ([0, 4, 5, 10, 11, 12, 14, 16] if short else [0, 3, 5, 4, 8, 9, 10, 11, 12, 13, 14, 15, 16]):
			var shot: Array = chosen_cases[index].duplicate()
			if index in [11, 12, 14]:
				shot[3] -= 0.65
			place_at(shot, false)
			await sample_case(shot[0], "High" if tier == 2 else "Ultra", viewport_rid)


func endurance() -> void:
	var viewport_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	for tier: int in [2, 3]:
		lab.set_quality(tier)
		place_at(chosen_cases[5], false)
		state.trigger_tsunami()
		state.playback_speed = 4.0
		var frame_times: Array[float] = []
		var gpu_times: Array[float] = []
		var start: int = Time.get_ticks_usec()
		var prior: int = start
		while Time.get_ticks_usec() - start < 82000000:
			await process_frame
			var elapsed: float = (Time.get_ticks_usec() - start) / 1000000.0
			var view: int = 2 if elapsed < 17.9 else (0 if elapsed < 20.4 else 1)
			if elapsed > 42.0:
				view = 0 if elapsed < 53.0 else 2
			if view != lab.current_view:
				if ship_follow.is_valid() and state.time_changed.is_connected(ship_follow):
					state.time_changed.disconnect(ship_follow)
				lab.set_view(view)
				if view == 2:
					ship_follow = func() -> void: ship_pose(PAVILION)
					state.time_changed.connect(ship_follow)
				elif view == 0:
					pose(GLASS)
				else:
					select_pose(1, LIP)
			var now: int = Time.get_ticks_usec()
			frame_times.append((now - prior) / 1000.0)
			gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
			prior = now
		frame_times.sort()
		gpu_times.sort()
		print("Endurance tier %d, %.1f FPS, p50 %.2f ms, p95 %.2f ms, p99 %.2f ms, GPU p50 %.2f ms, final sim time %.2f s"
			% [tier, frame_times.size() * 1000000.0 / (prior - start), percentile(frame_times, 0.5),
				percentile(frame_times, 0.95), percentile(frame_times, 0.99), percentile(gpu_times, 0.5), state.sim_time])
