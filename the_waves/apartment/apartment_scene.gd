extends "res://laboratories/ocean/ocean_lab.gd"

enum Perspective { APARTMENT, ROOFTOP, SHIP }
const EVENING := preload("res://the_waves/weather/evening_weather.gd")
const LOCATION_NAMES := ["The Apartment", "The Rooftop", "The Ship"]

@onready var ship: Node3D = $Ship
@onready var rooftop: Node3D = $Rooftop
@onready var studio: Node3D = $Studio
@onready var coast: Node3D = $CoastalBlockout
@onready var glass: Node3D = $GlassInteraction
@onready var soundscape: Node = $Soundscape

var weather: CanvasLayer
var hud_visible: bool = false
var closing: bool = false
var controls_blocked := false
var cinematic_view := false
var preferred_quality := 1
var render_scale_override: float
var allow_reflections := true
var tremor_intensity: float = 0.0
var tremor_phase: float = 0.0
var time_of_day: float = 18.25
var weather_mode: int = 1
var sky_clarity: float = 0.65
var wind_strength: float = 0.45
var siren_enabled: bool = true


func _enter_tree() -> void:
	$Ocean.city_refinement = true


func _ready() -> void:
	# This inherited setup shares the world renderer and event controls with the lab.
	for name_to_remove: String in ["NearPlatform", "ElevatedPlatform", "SandBed",
			"LimestoneA", "SlateA", "LimestoneB", "SlateB"]:
		get_node(name_to_remove).queue_free()
	ocean.water_material.set_shader_parameter("dry_room_enabled", true)
	ocean.water_material.set_shader_parameter("dry_room_bounds", Vector4(
		-ApartmentLayout.HALF_WIDTH, -ApartmentLayout.HALF_WIDTH,
		ApartmentLayout.HALF_WIDTH, ApartmentLayout.HALF_WIDTH))
	ocean.water_material.set_shader_parameter("dry_room_heights",
		Vector2(ApartmentLayout.FLOOR - 0.08, ApartmentLayout.FLOOR + ApartmentLayout.HEIGHT + 0.08))
	ocean_state.set_event_preset(ApartmentLayout.event_preset())
	ocean_state.tsunami.river_profile = CoastalLayout.RIVER_PROFILE
	ocean.sync_event()
	ocean_state.default_cloud = 0.91
	ocean_state.default_wind = 0.68
	ocean_state.cloud = ocean_state.default_cloud
	ocean_state.wind = ocean_state.default_wind
	$CloudFilteredLight.light_energy = 0.31
	$CloudFilteredLight.light_color = Color("#d1d9ea")
	world_environment.environment.ambient_light_energy = 0.43
	var berth: Vector2 = CoastalLayout.SHIP_CENTER
	ocean_state.sheltered_swell = Vector4(berth.x, berth.y, 0.48, 0.0)
	ocean.sync_state()
	ocean.configure_city(coast)
	coast.configure_water(ocean_state)
	glass.configure(ocean_state, studio.windows)
	rooftop.configure(ocean_state, ocean.water_material)
	ship.configure(ocean_state, ocean.water_material)
	ship.pose_changed.connect(carry_ship_observer)
	soundscape.configure(self)
	var environment: Environment = world_environment.environment
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#778593")
	environment.fog_sky_affect = 0.0
	environment.fog_depth_begin = 140.0
	environment.fog_depth_end = 1060.0
	environment.fog_density = 0.41
	environment.fog_height = -3.0
	environment.fog_height_density = 0.014
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.17
	$CloudFilteredLight.directional_shadow_max_distance = 105.0
	get_tree().auto_accept_quit = false
	super._ready()
	view_select.clear()
	for label: String in LOCATION_NAMES:
		view_select.add_item(label)
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var initial := Perspective.APARTMENT
	if arguments.has("--ship"):
		initial = Perspective.SHIP
	elif arguments.has("--rooftop"):
		initial = Perspective.ROOFTOP
	set_view(initial)
	toggle_hud(false)
	atmosphere.set_shader_parameter("evening", 1.0)
	ocean.water_material.set_shader_parameter("evening", 1.0)
	weather = EVENING.new()
	add_child(weather)
	weather.configure(self)
	get_window().size_changed.connect(apply_render_scale)


func set_rain(level: float) -> void:
	var clamped: float = clampf(level, 0.0, 1.0)
	ocean_state.rain = clamped
	if "rain_intensity" in ocean_state:
		ocean_state.set("rain_intensity", clamped)
	if weather != null and weather.has_method("set_rain_intensity"):
		weather.call("set_rain_intensity", clamped)
	ocean_state.settings_changed.emit()


func set_time_of_day(hours: float) -> void:
	time_of_day = clampf(hours, 0.0, 24.0)
	if "time_of_day" in ocean_state:
		ocean_state.set("time_of_day", time_of_day)
	if weather != null and weather.has_method("set_time_of_day"):
		weather.call("set_time_of_day", time_of_day)


func set_weather_mode(mode: int) -> void:
	weather_mode = clampi(mode, 0, 3)
	if "weather_mode" in ocean_state:
		ocean_state.set("weather_mode", weather_mode)
	if weather != null and weather.has_method("set_weather_mode"):
		weather.call("set_weather_mode", weather_mode)
	if soundscape != null and soundscape.has_method("set_weather_mode"):
		soundscape.call("set_weather_mode", weather_mode)


func set_sky_clarity(clarity_level: float) -> void:
	sky_clarity = clampf(clarity_level, 0.0, 1.0)
	if "sky_clarity" in ocean_state:
		ocean_state.set("sky_clarity", sky_clarity)
	if weather != null and weather.has_method("set_sky_clarity"):
		weather.call("set_sky_clarity", sky_clarity)


func set_wind_strength(strength: float) -> void:
	wind_strength = clampf(strength, 0.0, 1.0)
	if "wind_strength" in ocean_state:
		ocean_state.set("wind_strength", wind_strength)
	if weather != null and weather.has_method("set_wind_strength"):
		weather.call("set_wind_strength", wind_strength)
	if soundscape != null and soundscape.has_method("set_wind_strength"):
		soundscape.call("set_wind_strength", wind_strength)


func set_siren_enabled(enabled: bool) -> void:
	siren_enabled = enabled
	if "siren_enabled" in ocean_state:
		ocean_state.set("siren_enabled", siren_enabled)
	if soundscape != null and soundscape.has_method("set_siren_enabled"):
		soundscape.call("set_siren_enabled", siren_enabled)


func _input(event: InputEvent) -> void:
	if controls_blocked:
		return
	if cinematic_view and (event.is_action_pressed("apartment_hud") or event.is_action_pressed("ocean_panel")):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("apartment_hud"):
		toggle_hud(not hud_visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ocean_next_view"):
		if not event.is_echo():
			set_view((current_view + 1) % LOCATION_NAMES.size())
		get_viewport().set_input_as_handled()
	else:
		super._input(event)


func set_view(index: int) -> void:
	current_view = index
	clear_camera_tremor()
	observer.set_collision_mask_value(2, index == Perspective.SHIP)
	observer.floating_deck = ship if index == Perspective.SHIP else null
	# Ship motion is applied exactly once by the vessel transform signal.
	observer.platform_floor_layers = 1
	if index == Perspective.SHIP:
		observer.set_spawn_pose(ship.spawn_pose(), deg_to_rad(-2.0))
	elif index == Perspective.ROOFTOP:
		observer.set_spawn_pose(rooftop.spawn_pose(), deg_to_rad(-7.0))
	else:
		var yaw := Basis(Vector3.UP, ApartmentLayout.LOOK_FRONT)
		observer.set_spawn_pose(Transform3D(yaw, ApartmentLayout.SPAWN), deg_to_rad(-4.0))
	soundscape.set_location_profile(index, rooftop, ship)
	view_select.select(index)
	get_node("HUD/Controls/Rows/TitleRow/Title").text = LOCATION_NAMES[index] + " controls"
	sync_event_ui()


func carry_ship_observer(carry: Transform3D) -> void:
	if current_view == Perspective.SHIP:
		observer.carry_with_platform(carry)


func reset_lab() -> void:
	ocean_state.reset()
	set_time_of_day(time_of_day)
	set_weather_mode(weather_mode)
	set_sky_clarity(sky_clarity)
	set_wind_strength(wind_strength)
	set_siren_enabled(siren_enabled)
	sync_controls()
	set_quality(preferred_quality)
	set_view(current_view)


func set_quality(index: int) -> void:
	super.set_quality(index)
	ocean.water_material.set_shader_parameter("scene_reflections", allow_reflections)
	glass.set_quality(index)
	rooftop.set_quality(index)
	ship.set_quality(index)
	var environment: Environment = world_environment.environment
	environment.ssao_enabled = index >= 2
	environment.ssao_radius = 1.8
	environment.ssao_intensity = 1.26 if index == 3 else 0.93
	environment.ssil_enabled = index == 3
	environment.ssil_radius = 2.6
	environment.ssil_intensity = 0.54
	environment.ssr_enabled = index == 3 and allow_reflections
	environment.ssr_max_steps = 40
	environment.ssr_depth_tolerance = 0.22
	$CloudFilteredLight.directional_shadow_max_distance = [48.0, 78.0, 117.0, 148.0][index]
	$CloudFilteredLight.directional_shadow_blend_splits = index >= 2
	var probe: ReflectionProbe = studio.get_node_or_null("StudioReflection")
	if index == 3 and probe == null and DisplayServer.get_name() != "headless":
		studio.add_room_reflection()
	elif probe != null:
		probe.visible = index == 3


func apply_render_scale() -> void:
	var window := get_window()
	var scale_factor: float = [0.70, 0.92, 1.0, 1.0][quality]
	if render_scale_override > 0.0:
		scale_factor = render_scale_override
	elif quality != 3:
		# Godot reports the drawable size in pixels on macOS. Keep the default
		# 3D work bounded on Retina fullscreen, leaving the interface native.
		var drawable_pixels: float = float(window.size.x) * window.size.y
		var budget: float = sqrt(2073600.0 / maxf(drawable_pixels, 1.0))
		scale_factor *= minf(1.0, budget)
	scale_factor = maxf(0.25, scale_factor)
	var device := RenderingServer.get_rendering_device()
	var spatial: bool = scale_factor < 1.0 and device != null \
		and device.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL)
	var mode := Viewport.SCALING_3D_MODE_METALFX_SPATIAL if spatial else Viewport.SCALING_3D_MODE_BILINEAR
	if window.scaling_3d_mode != mode:
		window.scaling_3d_mode = mode
	if not is_equal_approx(window.scaling_3d_scale, scale_factor):
		window.scaling_3d_scale = scale_factor


func toggle_hud(visible_hud: bool) -> void:
	hud_visible = visible_hud
	$HUD/DevelopmentDisplay.visible = hud_visible
	%Shortcuts.visible = hud_visible
	%EventStatus.visible = hud_visible


func sync_event_ui() -> void:
	super.sync_event_ui()
	var pause_hint := "   •   Paused" if ocean_state.paused else ""
	%Shortcuts.text = "Tab  Controls     V  Switch location     H  HUD     P  Pause     T  Trigger" + pause_hint


func _process(delta: float) -> void:
	# The apartment is always a dry observer, even above a high exterior surface sample.
	coast.update_traffic(ocean_state.sim_time)
	update_impact_tremor(delta)
	if not hud_visible:
		return
	status_elapsed += delta
	if status_elapsed >= 0.15:
		status_elapsed = 0.0
		var eye: Vector3 = observer.camera.global_position
		update_event_status(ocean_state.elevation_at(Vector2(eye.x, eye.z), ocean_state.sim_time), false)
		if current_view == Perspective.SHIP:
			%EventStatus.text += "\nThe Ship   •   Deck %.1f m   •   Hull wash %d%%" % [
				ship.global_position.y, roundi(maxf(ship.impact.x, ship.impact.y) * 100.0)]
		elif current_view == Perspective.ROOFTOP:
			%EventStatus.text += "\nThe Rooftop   •   Deck wash %d%%" % roundi(rooftop.overflow * 100.0)
		else:
			%EventStatus.text += "\nDry interior   •   Mean glass coverage %d%%" % roundi(glass.exterior_coverage * 100.0)


func clear_camera_tremor() -> void:
	tremor_intensity = 0.0
	if observer != null and observer.camera != null:
		observer.camera.h_offset = 0.0
		observer.camera.v_offset = 0.0
		if not observer.camera.top_level:
			observer.camera.rotation.z = 0.0


func update_impact_tremor(delta: float) -> void:
	if observer == null or observer.camera == null:
		return
	var camera: Camera3D = observer.camera
	var can_tremor: bool = not ocean_state.paused and not controls_blocked \
		and not observer.reduce_camera_motion and not camera.top_level \
		and ocean_state.tsunami.active and current_view == Perspective.APARTMENT
	if not can_tremor:
		clear_camera_tremor()
		return
	var target: float = clampf(glass.impact_strength * 0.85
		+ smoothstep(0.72, 0.99, glass.exterior_coverage) * 0.24, 0.0, 1.0)
	tremor_intensity = lerpf(tremor_intensity, target, 1.0 - exp(-delta * 9.0))
	if tremor_intensity < 0.004:
		clear_camera_tremor()
		return
	tremor_phase += delta * (22.0 + tremor_intensity * 16.0)
	var amp: float = tremor_intensity * tremor_intensity
	camera.h_offset = (sin(tremor_phase * 1.13) * 0.62 + sin(tremor_phase * 2.71) * 0.38) * 0.0072 * amp
	camera.v_offset = (cos(tremor_phase * 1.47) * 0.66 + sin(tremor_phase * 3.19) * 0.34) * 0.0052 * amp
	camera.rotation.z = sin(tremor_phase * 0.89) * 0.0026 * amp


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		quit_session()


func quit_session() -> void:
	if closing:
		return
	closing = true
	soundscape.stop_all()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
