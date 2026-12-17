extends Node3D

@onready var ocean_state: OceanState = $OceanState
@onready var ocean: MeshInstance3D = $Ocean
@onready var observer: CharacterBody3D = $Observer
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var atmosphere: ShaderMaterial = world_environment.environment.sky.sky_material
@onready var panel: PanelContainer = %Controls
@onready var pause_button: Button = %Pause
@onready var view_select: OptionButton = %View
@onready var quality_select: OptionButton = %Quality

var current_view: int = 0
var quality: int = 1
var last_cloud_time: float = -1.0
var status_elapsed: float = 0.0
var ocean_only: bool = false


func _ready() -> void:
	ocean_only = OS.get_cmdline_user_args().has("--ocean-only")
	if ocean_only:
		%TsunamiTab.get_parent().hide()
		panel.get_node("Rows/TitleRow/Title").text = "Ocean Laboratory"
	for label: String in ["Low", "Medium", "High", "Ultra"]:
		quality_select.add_item(label)
	for label: String in ["Near water", "Elevated · 18 m"]:
		view_select.add_item(label)

	%Wind.value_changed.connect(set_ocean_setting.bind(&"wind"))
	%Swell.value_changed.connect(set_ocean_setting.bind(&"swell"))
	%Clarity.value_changed.connect(set_ocean_setting.bind(&"clarity"))
	%Cloud.value_changed.connect(set_ocean_setting.bind(&"cloud"))
	quality_select.item_selected.connect(set_quality)
	view_select.item_selected.connect(set_view)
	pause_button.pressed.connect(toggle_pause)
	%Reset.pressed.connect(reset_lab)
	%Close.pressed.connect(toggle_panel)
	%TsunamiSettings.configure(ocean_state)
	%TsunamiSettings.pause.pressed.connect(toggle_pause)
	%OceanTab.pressed.connect(show_settings.bind(false))
	%TsunamiTab.pressed.connect(show_settings.bind(true))
	ocean_state.event_changed.connect(sync_event_ui)
	ocean_state.settings_changed.connect(sync_atmosphere)
	ocean_state.time_changed.connect(update_cloud_time)
	sync_controls()
	sync_atmosphere()
	set_view(0)
	set_quality(1)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ocean_panel"):
		toggle_panel()
	elif event.is_action_pressed("ocean_pause"):
		toggle_pause()
	elif event.is_action_pressed("ocean_next_view"):
		set_view(1 - current_view)
	elif not ocean_only and event.is_action_pressed("ocean_trigger"):
		ocean_state.trigger_tsunami()
	elif event.is_action_pressed("reset_lab"):
		reset_lab()
	elif panel.visible and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and not panel.get_global_rect().has_point(event.position):
		# Keep pointer capture suspended when interacting beside the development panel.
		pass
	else:
		return
	get_viewport().set_input_as_handled()


func set_ocean_setting(value: float, setting: StringName) -> void:
	ocean_state.set(setting, value)
	ocean_state.settings_changed.emit()
	sync_readouts()


func sync_atmosphere() -> void:
	atmosphere.set_shader_parameter("cloud_coverage", ocean_state.cloud)


func update_cloud_time() -> void:
	# A shared quantized clock keeps the reflective sky aligned with the visible sky
	# and avoids invalidating the sky radiance texture every physics tick.
	var cloud_time: float = floorf(ocean_state.sim_time * 8.0) / 8.0
	if cloud_time == last_cloud_time:
		return
	last_cloud_time = cloud_time
	atmosphere.set_shader_parameter("cloud_time", cloud_time)
	ocean.water_material.set_shader_parameter("cloud_time", cloud_time)


func set_view(index: int) -> void:
	current_view = index
	var marker: Marker3D = $NearSpawn if index == 0 else $ElevatedSpawn
	var pitch := deg_to_rad(-9.0 if index == 0 else -14.0)
	observer.set_spawn_pose(marker.global_transform, pitch)
	view_select.select(index)


func set_quality(index: int) -> void:
	quality = index
	apply_render_scale()
	get_viewport().use_taa = index == 3
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if index == 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	ocean.set_quality(index)
	quality_select.select(index)


func apply_render_scale() -> void:
	get_viewport().scaling_3d_scale = [0.70, 1.0, 1.0, 1.0][quality]


func toggle_pause() -> void:
	ocean_state.paused = not ocean_state.paused
	pause_button.text = "Resume water" if ocean_state.paused else "Pause water"
	sync_event_ui()


func toggle_panel() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func reset_lab() -> void:
	ocean_state.reset()
	sync_controls()
	set_quality(1)
	set_view(0)


func sync_controls() -> void:
	%Wind.set_value_no_signal(ocean_state.wind)
	%Swell.set_value_no_signal(ocean_state.swell)
	%Clarity.set_value_no_signal(ocean_state.clarity)
	%Cloud.set_value_no_signal(ocean_state.cloud)
	pause_button.text = "Pause water"
	sync_event_ui()
	sync_readouts()


func sync_readouts() -> void:
	%WindValue.text = "%d%%" % roundi(ocean_state.wind * 100.0)
	%SwellValue.text = "%.2f×" % ocean_state.swell
	%ClarityValue.text = "%d%%" % roundi(ocean_state.clarity * 100.0)
	%CloudValue.text = "%d%%" % roundi(ocean_state.cloud * 100.0)


func show_settings(show_tsunami: bool) -> void:
	%OceanSettings.visible = not show_tsunami
	%TsunamiSettings.visible = show_tsunami
	# A hidden VBox no longer contributes its minimum height.
	panel.reset_size()


func sync_event_ui() -> void:
	pause_button.text = "Resume water" if ocean_state.paused else "Pause water"
	%TsunamiSettings.sync()
	var paused_hint := "   •   Paused" if ocean_state.paused else ""
	var trigger_hint := "" if ocean_only else "     T  Trigger"
	%Shortcuts.text = "Lab viewpoints     Tab  Controls     V  View     P  Pause" + trigger_hint + paused_hint


func _process(delta: float) -> void:
	var eye: Vector3 = observer.camera.global_position
	var local_elevation: float = ocean_state.elevation_at(Vector2(eye.x, eye.z), ocean_state.sim_time)
	var depth: float = local_elevation - eye.y
	var environment: Environment = world_environment.environment
	var fog_strength: float = smoothstep(-0.07, 0.65, depth) if ocean_state.tsunami.active else 0.0
	environment.fog_enabled = fog_strength > 0.001
	if environment.fog_enabled:
		environment.fog_light_color = Color(0.163, 0.309, 0.355)
		environment.fog_density = 0.095 * fog_strength
		environment.fog_sky_affect = 1.0
	status_elapsed += delta
	if status_elapsed >= 0.15:
		status_elapsed = 0.0
		update_event_status(local_elevation, depth > 0.0)


func update_event_status(local_elevation: float, submerged: bool) -> void:
	var seconds: float = ocean_state.sim_time
	var event: TsunamiEvent = ocean_state.tsunami
	var phase: String = event.phase_at(Vector2.ZERO, seconds)
	var status: String = "%6.1f s   •   %s   •   Water here %+.1f m" % [seconds, phase, local_elevation]
	if event.active:
		var distance: float = event.signed_distance(Vector2.ZERO, seconds)
		if distance >= 0.0:
			status += "\nReference (0, 0)   Crest %.0f m away   ETA %.1f sim s" % [
				distance, distance / event.speed]
		else:
			status += "\nReference (0, 0)   Crest %.0f m past" % -distance
	if submerged and event.active:
		status += "\nSubmerged development viewpoint"
	%EventStatus.text = status
