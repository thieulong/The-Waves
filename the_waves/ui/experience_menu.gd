extends CanvasLayer

enum Screen { GAME, TITLE, PAUSE, SETTINGS, LOCATIONS, GUIDE, ABOUT }

const SETTINGS_PATH := "user://settings.cfg"
const HERO := preload("res://the_waves/ui/previews/title-coast.jpg")
const PREVIEWS := [
	preload("res://the_waves/ui/previews/apartment.jpg"),
	preload("res://the_waves/ui/previews/rooftop.jpg"),
	preload("res://the_waves/ui/previews/ship.jpg"),
]
const LOCATIONS := ["The Apartment", "The Rooftop", "The Ship"]
const DETAILS := ["Watch through three walls of glass from a studio on level 11.",
	"Stand above the old neighbourhood on a rain-worn concrete deck.",
	"Watch the bend from beneath the pavilion of a moored wooden tall ship."]
const RESOLUTIONS := [Vector2i.ZERO, Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_LIMITS := [0, 30, 45, 60, 90, 120]
const EVENT_DELAY := [0.0, 15.0, 30.0, 60.0]
const RENDER_SCALES := [0.0, 0.60, 0.75, 0.85, 1.0, 1.15, 1.25]
const DEFAULTS := {"quality": 2, "resolution": 0, "fullscreen": false, "volume": 0.80,
	"environment_volume": 0.84, "effects_volume": 0.86, "siren_enabled": true,
	"time_of_day": 18.25, "weather_mode": 1, "sky_clarity": 0.65, "wind_strength": 0.45,
	"sensitivity": 0.0025, "rain": 0.38, "reduced_motion": false, "fov": 70.0,
	"vsync": true, "fps_limit": 0, "render_scale": 0, "reflections": true, "event_delay": 0, "guide_seen": false}

var options: Dictionary = DEFAULTS.duplicate()
var settings_path := SETTINGS_PATH
var screen: int = Screen.GAME
var settings_parent: int = Screen.TITLE
var guide_parent: int = Screen.TITLE
var world: Node3D
var root: Control
var shade: ColorRect
var content: MarginContainer
var ui_theme: Theme
var hero: TextureRect
var transition: ColorRect
var transition_animation: Tween
var hint: PanelContainer
var paused_before_menu: bool = false
var cinematic: bool = false


func _ready() -> void:
	world = get_parent()
	if world.is_node_ready():
		initialize()
	else:
		world.ready.connect(initialize, CONNECT_ONE_SHOT)


func initialize() -> void:
	ui_theme = build_theme()
	root = Control.new()
	root.name = "MenuSurface"
	root.theme = ui_theme
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero = TextureRect.new()
	hero.texture = HERO
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hero)
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = ColorRect.new()
	shade.color = Color("#0b141cde")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content = MarginContainer.new()
	root.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		content.add_theme_constant_override("margin_" + side, 65)
	for side: String in ["top", "bottom"]:
		content.add_theme_constant_override("margin_" + side, 44)
	create_first_hint()
	transition = ColorRect.new()
	transition.color = Color("#071219")
	transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(transition)
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transition.hide()
	load_options()
	apply_options(not OS.get_cmdline_args().has("--resolution") and not OS.get_cmdline_args().has("--fullscreen"))
	var args: PackedStringArray = OS.get_cmdline_user_args()
	show_screen(Screen.GAME if args.has("--ship") or args.has("--rooftop") or args.has("--apartment") else Screen.TITLE)
	fade_in(0.36)


func _process(_delta: float) -> void:
	if root == null or screen != Screen.GAME or options.event_delay == 0:
		return
	var state: OceanState = world.ocean_state
	if not state.paused and not state.tsunami.active and state.sim_time >= EVENT_DELAY[options.event_delay]:
		state.trigger_tsunami()


func _input(event: InputEvent) -> void:
	if root == null:
		return
	if screen == Screen.GAME and hint.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		dismiss_first_hint()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1 and screen == Screen.GAME:
		paused_before_menu = world.ocean_state.paused
		open_guide(Screen.PAUSE)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cinematic_view") and screen == Screen.GAME:
		cinematic = not cinematic
		world.cinematic_view = cinematic
		if cinematic:
			world.panel.hide()
			world.toggle_hud(false)
			hint.hide()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		match screen:
			Screen.SETTINGS: show_screen(settings_parent)
			Screen.PAUSE: resume()
			Screen.GUIDE: show_screen(guide_parent)
			Screen.LOCATIONS, Screen.ABOUT: show_screen(Screen.TITLE)
			Screen.GAME:
				if world.panel.visible:
					world.panel.hide()
				elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					paused_before_menu = world.ocean_state.paused
					show_screen(Screen.PAUSE)


func show_screen(next: int) -> void:
	screen = next
	root.visible = screen != Screen.GAME
	hint.hide()
	hero.visible = screen in [Screen.TITLE, Screen.LOCATIONS, Screen.ABOUT] or (
		screen == Screen.SETTINGS and settings_parent == Screen.TITLE) or (
		screen == Screen.GUIDE and guide_parent == Screen.TITLE)
	shade.color = Color("#07121e72") if screen == Screen.TITLE else Color("#08131bed")
	world.controls_blocked = root.visible
	world.observer.set_physics_process(not root.visible)
	world.observer.set_process(not root.visible)
	world.observer.set_process_unhandled_input(not root.visible)
	if not root.visible:
		return
	world.ocean_state.paused = true
	world.panel.hide()
	world.sync_event_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child: Node in content.get_children():
		content.remove_child(child)
		child.queue_free()
	match screen:
		Screen.TITLE: build_title()
		Screen.PAUSE: build_pause()
		Screen.SETTINGS: build_settings()
		Screen.LOCATIONS: build_locations()
		Screen.GUIDE: build_guide()
		Screen.ABOUT: build_about()


func start_location(index: int) -> void:
	if screen == Screen.PAUSE:
		world.set_view(index)
		resume()
		return
	cinematic = false
	world.cinematic_view = false
	world.toggle_hud(false)
	world.set_view(index)
	world.reset_lab()
	world.ocean_state.paused = false
	world.sync_event_ui()
	show_screen(Screen.GAME)
	hint.visible = not options.guide_seen
	fade_in(0.45)


func resume() -> void:
	world.ocean_state.paused = paused_before_menu
	world.sync_event_ui()
	show_screen(Screen.GAME)


func open_settings(parent: int) -> void:
	settings_parent = parent
	show_screen(Screen.SETTINGS)


func open_guide(parent: int) -> void:
	guide_parent = parent
	show_screen(Screen.GUIDE)


func fade_in(duration: float) -> void:
	if transition_animation != null and transition_animation.is_running():
		transition_animation.kill()
	transition.show()
	transition.modulate.a = 1.0
	transition_animation = create_tween()
	transition_animation.tween_property(transition, "modulate:a", 0.0, duration)
	transition_animation.tween_callback(transition.hide)


func create_first_hint() -> void:
	hint = PanelContainer.new()
	hint.theme = ui_theme
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("#091720ed")
	inset.border_color = Color("#6e8c96")
	inset.set_border_width_all(1)
	inset.set_corner_radius_all(6)
	inset.content_margin_left = 16
	inset.content_margin_right = 16
	inset.content_margin_top = 13
	inset.content_margin_bottom = 13
	hint.add_theme_stylebox_override("panel", inset)
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 34
	hint.offset_bottom = -30
	hint.offset_top = -142
	var instructions := column()
	instructions.add_theme_constant_override("separation", 6)
	hint.add_child(instructions)
	instructions.add_child(label("Click to look around. WASD moves.", 19, Color("#f1eee7")))
	instructions.add_child(label("T starts the wave. V changes perspective. F1 shows all controls.", 15, Color("#b5c7ce")))
	var dismiss := button("Dismiss  ·  Enter", dismiss_first_hint)
	dismiss.custom_minimum_size.y = 32
	instructions.add_child(dismiss)
	hint.hide()


func dismiss_first_hint() -> void:
	hint.hide()
	options.guide_seen = true
	save_options()


func return_to_title() -> void:
	world.toggle_hud(false)
	world.set_view(0)
	world.reset_lab()
	show_screen(Screen.TITLE)


func build_title() -> void:
	var layout := HBoxContainer.new()
	content.add_child(layout)
	var left := column()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.custom_minimum_size.x = 488.0
	layout.add_child(left)
	var title: Label = label("The Waves", 86, Color("#f8f3e7"))
	var serif := SystemFont.new()
	serif.font_names = ["Georgia", "Times New Roman"]
	title.add_theme_font_override("font", serif)
	left.add_child(title)
	left.add_child(label("Three perspectives on a coastal surge.", 20, Color("#d4e2e5")))
	var actions := column()
	actions.alignment = BoxContainer.ALIGNMENT_BEGIN
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions.custom_minimum_size.x = 260
	left.add_child(actions)
	var enter := button("Enter", show_screen.bind(Screen.LOCATIONS))
	enter.custom_minimum_size.y = 51
	actions.add_child(enter)
	actions.add_child(button("Settings", open_settings.bind(Screen.TITLE)))
	actions.add_child(button("How to Play", open_guide.bind(Screen.TITLE)))
	actions.add_child(button("About", show_screen.bind(Screen.ABOUT)))
	actions.add_child(button("Quit", world.quit_session))
	enter.grab_focus()


func build_locations() -> void:
	var panel := column()
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(panel)
	panel.add_child(label("Choose a perspective", 48, Color("#f5eee0")))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 19)
	panel.add_child(cards)
	for index: int in range(LOCATIONS.size()):
		var card: Button = location_card(index)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(card)
		if index == 0:
			card.grab_focus()
	var back := button("Back", show_screen.bind(Screen.TITLE))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_child(back)


func build_guide() -> void:
	var panel := centred_column(640)
	panel.add_child(label("How to Play", 46, Color("#f5eee0")))
	for instruction: Array in [
		["WASD", "Walk"],
		["Mouse or arrow keys", "Look around after clicking inside the scene"],
		["T", "Start the wave"],
		["V", "Switch perspectives and keep the current event"],
		["P  /  R", "Pause or resume  /  restart the current scene"],
		["C  /  H", "Cinematic view  /  development HUD"],
		["Tab", "Advanced simulation controls"],
		["Escape", "Release the pointer or open pause"],
	]:
		var row := HBoxContainer.new()
		var key := label(instruction[0], 17, Color("#a7c3cf"))
		key.custom_minimum_size.x = 198
		row.add_child(key)
		row.add_child(label(instruction[1], 17, Color("#e0ebef")))
		panel.add_child(row)
	var back := button("Back", show_screen.bind(guide_parent))
	panel.add_child(back)
	back.grab_focus()


func build_about() -> void:
	var panel := centred_column(605)
	panel.add_child(label("About The Waves", 44, Color("#f5eee0")))
	var description := label("Watch an enormous wave approach a fictional coastal city from three protected first-person perspectives: The Apartment, The Rooftop, and The Ship.", 20, Color("#d2e0e4"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(description)
	panel.add_child(label("Made for Apple Silicon  ·  Version %s" % ProjectSettings.get_setting("application/config/version", "1.0.0"), 16, Color("#a7c3cf")))
	var credit := label("Surface materials by ambientCG. Field recordings from Freesound. Asset credits accompany the project.", 16, Color("#a7c3cf"))
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(credit)
	var back := button("Back", show_screen.bind(Screen.TITLE))
	panel.add_child(back)
	back.grab_focus()


func build_pause() -> void:
	var panel: VBoxContainer = centred_column(510)
	panel.add_child(label("Paused", 45, Color("#f5eee0")))
	var resume_button: Button = button("Resume", resume)
	panel.add_child(resume_button)
	for index: int in range(LOCATIONS.size()):
		panel.add_child(button(LOCATIONS[index] + ("  ·  Current" if world.current_view == index else ""),
			start_location.bind(index)))
	panel.add_child(button("Restart this session", restart_current))
	panel.add_child(button("Settings", open_settings.bind(Screen.PAUSE)))
	panel.add_child(button("How to Play", open_guide.bind(Screen.PAUSE)))
	panel.add_child(button("Main menu", return_to_title))
	resume_button.grab_focus()


func restart_current() -> void:
	world.reset_lab()
	paused_before_menu = false
	resume()
	fade_in(0.36)


func build_settings() -> void:
	var layout: VBoxContainer = centred_column(687)
	layout.add_child(label("Settings", 43, Color("#f5eee0")))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 480
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var panel := column()
	panel.add_theme_constant_override("separation", 8)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	panel.add_child(label("Time and weather", 21, Color("#b4cfd6")))
	slider_option(panel, "Time of day", "time_of_day", 0.0, 24.0, 0.25)
	var first: OptionButton = select_option(panel, "Weather", "weather_mode", ["Clear", "Rainy", "Windy", "Severe"])
	slider_option(panel, "Sky clarity", "sky_clarity", 0.0, 1.0, 0.01)
	slider_option(panel, "Rain intensity", "rain", 0.0, 1.0, 0.01)
	slider_option(panel, "Wind strength", "wind_strength", 0.0, 1.0, 0.01)
	panel.add_child(label("Sound", 21, Color("#b4cfd6")))
	slider_option(panel, "Master volume", "volume", 0.0, 1.0, 0.01)
	slider_option(panel, "Environment volume", "environment_volume", 0.0, 1.0, 0.01)
	slider_option(panel, "Water and effects", "effects_volume", 0.0, 1.0, 0.01)
	switch_option(panel, "Warning siren", "siren_enabled")
	panel.add_child(label("Display and graphics", 21, Color("#b4cfd6")))
	select_option(panel, "Graphics quality", "quality", ["Low", "Medium", "High", "Ultra"])
	select_option(panel, "Window resolution", "resolution", ["Current size", "1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440"])
	switch_option(panel, "Fullscreen", "fullscreen")
	switch_option(panel, "V-Sync", "vsync")
	select_option(panel, "FPS limit", "fps_limit", ["Unlimited", "30 FPS", "45 FPS", "60 FPS", "90 FPS", "120 FPS"])
	if OS.has_feature("macos"):
		var pacing := label("Use Unlimited with V-Sync to follow the display. A fixed cap controls pacing by itself.", 14, Color("#b4cfd6"))
		pacing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(pacing)
	select_option(panel, "Rendering scale", "render_scale", ["Use quality preset", "60%", "75%", "85%", "100%", "115%", "125%"])
	switch_option(panel, "Ultra scene reflections", "reflections")
	panel.add_child(label("Observation", 21, Color("#b4cfd6")))
	slider_option(panel, "Mouse sensitivity", "sensitivity", 0.0005, 0.008, 0.0001)
	slider_option(panel, "Field of view", "fov", 55.0, 95.0, 1.0)
	switch_option(panel, "Reduce camera and rain motion", "reduced_motion")
	select_option(panel, "Start the wave", "event_delay", ["Manually with T", "After 15 seconds", "After 30 seconds", "After 60 seconds"])
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	layout.add_child(actions)
	var back := button("Back", show_screen.bind(settings_parent))
	actions.add_child(back)
	actions.add_child(button("Restore defaults", restore_defaults))
	first.grab_focus()


func location_card(index: int) -> Button:
	var card := button("", start_location.bind(index))
	card.custom_minimum_size = Vector2(252.0, 325.0)
	card.tooltip_text = LOCATIONS[index]
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var row := VBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 13)
	margin.add_child(row)
	var thumb := TextureRect.new()
	thumb.texture = PREVIEWS[index]
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.custom_minimum_size = Vector2(210, 197)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	var copy := column()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 4)
	row.add_child(copy)
	copy.add_child(label(LOCATIONS[index], 26, Color("#f0ebdd")))
	var summary := label(DETAILS[index], 16, Color("#adc0c9"))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(summary)
	return card


func centred_column(width: float) -> VBoxContainer:
	var middle := CenterContainer.new()
	content.add_child(middle)
	var panel := column()
	panel.custom_minimum_size.x = width
	middle.add_child(panel)
	return panel


func column() -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 13)
	return panel


func label(value: String, size: int, tint: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func button(value: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = value
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size.y = 42.0
	item.pressed.connect(action)
	return item


func setting_row(parent: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 37.0
	parent.add_child(row)
	var name_label := label(title, 17, Color("#e0e8ec"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	return row


func select_option(parent: VBoxContainer, title: String, key: String, items: Array) -> OptionButton:
	var row := setting_row(parent, title)
	var picker := OptionButton.new()
	picker.custom_minimum_size.x = 230.0
	for item: String in items:
		picker.add_item(item)
	picker.select(options[key])
	picker.item_selected.connect(change_setting.bind(key))
	row.add_child(picker)
	return picker


func slider_option(parent: VBoxContainer, title: String, key: String, low: float, high: float, step: float) -> void:
	var row := setting_row(parent, title)
	var picker := HSlider.new()
	picker.custom_minimum_size.x = 180.0
	picker.min_value = low
	picker.max_value = high
	picker.step = step
	picker.value = options[key]
	picker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picker)
	var readout := label(setting_text(key, picker.value), 15, Color("#afc4cc"))
	readout.custom_minimum_size.x = 155.0 if key == "time_of_day" else 55.0
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)
	picker.value_changed.connect(func(value: float) -> void:
		readout.text = setting_text(key, value)
		change_setting(value, key))


func setting_text(key: String, value: float) -> String:
	if key == "time_of_day":
		return format_time_of_day(value)
	if key == "sensitivity":
		return "%.4f" % value
	if key == "fov":
		return "%d°" % roundi(value)
	return "%d%%" % roundi(value * 100.0)


func format_time_of_day(hours: float) -> String:
	var wrapped: float = fposmod(hours, 24.0)
	var total_minutes: int = roundi(wrapped * 60.0) % (24 * 60)
	var hh: int = total_minutes / 60
	var mm: int = total_minutes % 60
	var phase: String = "Night"
	if wrapped >= 5.0 and wrapped < 7.0:
		phase = "Dawn"
	elif wrapped >= 7.0 and wrapped < 11.0:
		phase = "Morning"
	elif wrapped >= 11.0 and wrapped < 14.5:
		phase = "Noon"
	elif wrapped >= 14.5 and wrapped < 16.5:
		phase = "Afternoon"
	elif wrapped >= 16.5 and wrapped < 18.0:
		phase = "Golden Hour"
	elif wrapped >= 18.0 and wrapped < 19.75:
		phase = "Dusk"
	return "%02d:%02d · %s" % [hh, mm, phase]


func switch_option(parent: VBoxContainer, title: String, key: String) -> void:
	var row := setting_row(parent, title)
	var picker := CheckButton.new()
	picker.button_pressed = options[key]
	picker.toggled.connect(change_setting.bind(key))
	row.add_child(picker)


func change_setting(value: Variant, key: String) -> void:
	options[key] = value
	match key:
		"quality", "render_scale", "reflections": apply_graphics()
		"fullscreen", "resolution": apply_window_mode()
		"vsync", "fps_limit": apply_frame_timing()
		"time_of_day": world.set_time_of_day(options.time_of_day)
		"weather_mode": world.set_weather_mode(options.weather_mode)
		"sky_clarity": world.set_sky_clarity(options.sky_clarity)
		"wind_strength": world.set_wind_strength(options.wind_strength)
		"rain": world.set_rain(options.rain)
		"siren_enabled": world.set_siren_enabled(options.siren_enabled)
		"sensitivity": world.observer.mouse_sensitivity = options.sensitivity
		"fov": world.observer.camera.fov = options.fov
		"reduced_motion": apply_reduced_motion()
		"volume": set_bus_level(&"Master", options.volume)
		"environment_volume": set_bus_level(&"Environment", options.environment_volume)
		"effects_volume": set_bus_level(&"Water Effects", options.effects_volume)
	save_options()


func restore_defaults() -> void:
	var guide_seen: bool = options.guide_seen
	options = DEFAULTS.duplicate()
	options.guide_seen = guide_seen
	apply_options(true)
	save_options()
	show_screen(Screen.SETTINGS)


func load_options() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		return
	for key: String in DEFAULTS:
		var saved: Variant = config.get_value("experience", key, DEFAULTS[key])
		if typeof(saved) == typeof(DEFAULTS[key]):
			options[key] = saved
	options.quality = clampi(options.quality, 0, 3)
	options.resolution = clampi(options.resolution, 0, RESOLUTIONS.size() - 1)
	options.volume = clampf(options.volume, 0.0, 1.0)
	options.environment_volume = clampf(options.environment_volume, 0.0, 1.0)
	options.effects_volume = clampf(options.effects_volume, 0.0, 1.0)
	options.rain = clampf(options.rain, 0.0, 1.0)
	options.time_of_day = clampf(options.time_of_day, 0.0, 24.0)
	options.weather_mode = clampi(options.weather_mode, 0, 3)
	options.sky_clarity = clampf(options.sky_clarity, 0.0, 1.0)
	options.wind_strength = clampf(options.wind_strength, 0.0, 1.0)
	options.sensitivity = clampf(options.sensitivity, 0.0005, 0.008)
	options.fov = clampf(options.fov, 55.0, 95.0)
	options.fps_limit = clampi(options.fps_limit, 0, FPS_LIMITS.size() - 1)
	options.render_scale = clampi(options.render_scale, 0, RENDER_SCALES.size() - 1)
	options.event_delay = clampi(options.event_delay, 0, EVENT_DELAY.size() - 1)


func save_options() -> void:
	var config := ConfigFile.new()
	for key: String in options:
		config.set_value("experience", key, options[key])
	var target: String = ProjectSettings.globalize_path(settings_path)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var pending: String = settings_path + ".pending"
	var result: Error = config.save(pending)
	if result == OK:
		result = DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), target)
	if result != OK:
		push_warning("Could not save The Waves settings: %s" % error_string(result))


func apply_options(apply_display: bool) -> void:
	apply_graphics()
	world.set_time_of_day(options.time_of_day)
	world.set_weather_mode(options.weather_mode)
	world.set_sky_clarity(options.sky_clarity)
	world.set_wind_strength(options.wind_strength)
	world.set_rain(options.rain)
	world.set_siren_enabled(options.siren_enabled)
	world.observer.mouse_sensitivity = options.sensitivity
	world.observer.camera.fov = options.fov
	apply_reduced_motion()
	apply_frame_timing()
	set_bus_level(&"Master", options.volume)
	set_bus_level(&"Environment", options.environment_volume)
	set_bus_level(&"Water Effects", options.effects_volume)
	if apply_display:
		apply_window_mode()


func apply_graphics() -> void:
	world.render_scale_override = RENDER_SCALES[options.render_scale]
	world.allow_reflections = options.reflections
	world.preferred_quality = options.quality
	world.set_quality(options.quality)


func apply_reduced_motion() -> void:
	world.observer.reduce_camera_motion = options.reduced_motion
	world.weather.reduced_motion = options.reduced_motion


func apply_frame_timing() -> void:
	Engine.max_fps = FPS_LIMITS[options.fps_limit]
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--disable-vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if display_vsync_enabled() else DisplayServer.VSYNC_DISABLED)


func display_vsync_enabled() -> bool:
	# Metal can wait for vblank after the software limiter has already slept,
	# effectively dividing refresh even when the GPU has enough headroom.
	return options.vsync and (not OS.has_feature("macos") or options.fps_limit == 0)


func apply_window_mode() -> void:
	if DisplayServer.get_name() != "headless":
		var window: Window = get_window()
		window.mode = Window.MODE_FULLSCREEN if options.fullscreen else Window.MODE_WINDOWED
		if not options.fullscreen and options.resolution > 0:
			window.size = RESOLUTIONS[options.resolution]


func set_bus_level(bus_name: StringName, volume: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, volume)))
	AudioServer.set_bus_mute(bus, volume == 0.0)


func build_theme() -> Theme:
	var theme := Theme.new()
	var sans := SystemFont.new()
	sans.font_names = ["Avenir Next", "Helvetica Neue", "Arial"]
	theme.default_font = sans
	theme.default_font_size = 17
	theme.set_color("font_color", "Button", Color("#e7eced"))
	theme.set_color("font_focus_color", "Button", Color("#f6f1e5"))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1b2932") if state == "normal" else Color("#31454e")
		style.border_color = Color("#56717e") if state != "focus" else Color("#b2cad0")
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		style.content_margin_left = 16.0
		style.content_margin_right = 16.0
		style.content_margin_top = 7.0
		style.content_margin_bottom = 7.0
		if state == "focus":
			style.draw_center = false
		theme.set_stylebox(state, "Button", style)
		theme.set_stylebox(state, "OptionButton", style)
	return theme
