extends CanvasLayer

enum Screen { GAME, TITLE, PAUSE, SETTINGS }

const SETTINGS_PATH := "user://settings.cfg"
const PREVIEWS := [
	preload("res://dreams/the_waves/ui/previews/apartment.jpg"),
	preload("res://dreams/the_waves/ui/previews/rooftop.jpg"),
	preload("res://dreams/the_waves/ui/previews/ship.jpg"),
]
const LOCATIONS := ["The Apartment", "The Rooftop", "The Ship"]
const DETAILS := ["Level 11 · Residential district", "Weathered deck · Above the city", "Timber pavilion · Western river"]
const RESOLUTIONS := [Vector2i.ZERO, Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const DEFAULTS := {"quality": 1, "resolution": 0, "fullscreen": false, "volume": 0.80,
	"environment_volume": 0.84, "effects_volume": 0.86,
	"sensitivity": 0.0025, "rain": 0.38, "reduced_motion": false}

var options: Dictionary = DEFAULTS.duplicate()
var settings_path := SETTINGS_PATH
var screen: int = Screen.GAME
var settings_parent: int = Screen.TITLE
var world: Node3D
var root: Control
var shade: ColorRect
var content: MarginContainer
var ui_theme: Theme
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
	load_options()
	apply_options(not OS.get_cmdline_args().has("--resolution") and not OS.get_cmdline_args().has("--fullscreen"))
	var args: PackedStringArray = OS.get_cmdline_user_args()
	show_screen(Screen.GAME if args.has("--ship") or args.has("--rooftop") or args.has("--apartment") else Screen.TITLE)


func _input(event: InputEvent) -> void:
	if root == null:
		return
	if event.is_action_pressed("cinematic_view") and screen == Screen.GAME:
		cinematic = not cinematic
		world.cinematic_view = cinematic
		if cinematic:
			world.panel.hide()
			world.toggle_hud(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		match screen:
			Screen.SETTINGS: show_screen(settings_parent)
			Screen.PAUSE: resume()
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
	world.controls_blocked = root.visible
	world.observer.set_physics_process(not root.visible)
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


func resume() -> void:
	world.ocean_state.paused = paused_before_menu
	world.sync_event_ui()
	show_screen(Screen.GAME)


func open_settings(parent: int) -> void:
	settings_parent = parent
	show_screen(Screen.SETTINGS)


func return_to_title() -> void:
	world.toggle_hud(false)
	world.set_view(0)
	world.reset_lab()
	show_screen(Screen.TITLE)


func build_title() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 62)
	content.add_child(row)
	var left := column()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.80
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	left.add_child(label("Dream-Simulator", 18, Color("#a4bbc7")))
	var title: Label = label("The Waves", 66, Color("#f5eee0"))
	var serif := SystemFont.new()
	serif.font_names = ["Georgia", "Times New Roman"]
	title.add_theme_font_override("font", serif)
	left.add_child(title)
	left.add_child(label("Three places on the same coast.", 19, Color("#c4cdd0")))
	var options_row := HBoxContainer.new()
	options_row.add_theme_constant_override("separation", 12)
	left.add_child(options_row)
	options_row.add_child(button("Settings", open_settings.bind(Screen.TITLE)))
	options_row.add_child(button("Quit", world.quit_session))
	var locations := column()
	locations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locations.size_flags_stretch_ratio = 1.20
	locations.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(locations)
	for index: int in range(LOCATIONS.size()):
		var card: Button = location_card(index)
		locations.add_child(card)
		if index == 0:
			card.grab_focus()


func build_pause() -> void:
	var panel: VBoxContainer = centred_column(510)
	panel.add_child(label("Paused", 45, Color("#f5eee0")))
	var resume_button: Button = button("Resume", resume)
	panel.add_child(resume_button)
	for index: int in range(LOCATIONS.size()):
		panel.add_child(button(LOCATIONS[index] + ("  ·  Current" if world.current_view == index else ""),
			start_location.bind(index)))
	panel.add_child(button("Settings", open_settings.bind(Screen.PAUSE)))
	panel.add_child(button("Main menu", return_to_title))
	resume_button.grab_focus()


func build_settings() -> void:
	var panel: VBoxContainer = centred_column(620)
	panel.add_child(label("Settings", 43, Color("#f5eee0")))
	select_option(panel, "Graphics quality", "quality", ["Low", "Medium", "High", "Ultra"])
	select_option(panel, "Window resolution", "resolution", ["Keep current size", "1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440"])
	switch_option(panel, "Fullscreen", "fullscreen")
	slider_option(panel, "Master volume", "volume", 0.0, 1.0, 0.01)
	slider_option(panel, "Environment volume", "environment_volume", 0.0, 1.0, 0.01)
	slider_option(panel, "Water and effects", "effects_volume", 0.0, 1.0, 0.01)
	slider_option(panel, "Mouse sensitivity", "sensitivity", 0.0005, 0.008, 0.0001)
	slider_option(panel, "Rain intensity", "rain", 0.0, 1.0, 0.01)
	switch_option(panel, "Reduced rain motion", "reduced_motion")
	var back := button("Back", show_screen.bind(settings_parent))
	panel.add_child(back)
	back.grab_focus()


func location_card(index: int) -> Button:
	var card := button("", start_location.bind(index))
	card.custom_minimum_size.y = 108.0
	card.tooltip_text = LOCATIONS[index]
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 20)
	margin.add_child(row)
	var thumb := TextureRect.new()
	thumb.texture = PREVIEWS[index]
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.custom_minimum_size = Vector2(164, 82)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	var copy := column()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 4)
	row.add_child(copy)
	copy.add_child(label(LOCATIONS[index], 25, Color("#f0ebdd")))
	copy.add_child(label(DETAILS[index], 15, Color("#adc0c9")))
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


func select_option(parent: VBoxContainer, title: String, key: String, items: Array) -> void:
	var row := setting_row(parent, title)
	var picker := OptionButton.new()
	picker.custom_minimum_size.x = 230.0
	for item: String in items:
		picker.add_item(item)
	picker.select(options[key])
	picker.item_selected.connect(change_setting.bind(key))
	row.add_child(picker)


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
	readout.custom_minimum_size.x = 55.0
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)
	picker.value_changed.connect(func(value: float) -> void:
		readout.text = setting_text(key, value)
		change_setting(value, key))


func setting_text(key: String, value: float) -> String:
	return "%.4f" % value if key == "sensitivity" else "%d%%" % roundi(value * 100.0)


func switch_option(parent: VBoxContainer, title: String, key: String) -> void:
	var row := setting_row(parent, title)
	var picker := CheckButton.new()
	picker.button_pressed = options[key]
	picker.toggled.connect(change_setting.bind(key))
	row.add_child(picker)


func change_setting(value: Variant, key: String) -> void:
	options[key] = value
	apply_options(key == "fullscreen" or key == "resolution")
	save_options()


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
	options.sensitivity = clampf(options.sensitivity, 0.0005, 0.008)


func save_options() -> void:
	var config := ConfigFile.new()
	for key: String in options:
		config.set_value("experience", key, options[key])
	var result: Error = config.save(settings_path)
	if result != OK:
		push_warning("Could not save The Waves settings: %s" % error_string(result))


func apply_options(apply_display: bool) -> void:
	world.preferred_quality = options.quality
	world.set_quality(options.quality)
	world.set_rain(options.rain)
	world.observer.mouse_sensitivity = options.sensitivity
	world.weather.reduced_motion = options.reduced_motion
	set_bus_level(&"Master", options.volume)
	set_bus_level(&"Environment", options.environment_volume)
	set_bus_level(&"Water Effects", options.effects_volume)
	if apply_display and DisplayServer.get_name() != "headless":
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
