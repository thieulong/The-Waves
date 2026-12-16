extends "res://laboratories/ocean/ocean_lab.gd"

enum Perspective { APARTMENT, ROOFTOP }

@onready var rooftop: Node3D = $Rooftop
@onready var studio: Node3D = $Studio
@onready var coast: Node3D = $CoastalBlockout
@onready var glass: Node3D = $GlassInteraction
@onready var apartment_audio: Node = $ApartmentAudio

var hud_visible: bool = false
var closing: bool = false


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
	coast.configure_water(ocean_state)
	glass.configure(ocean_state, studio.windows)
	rooftop.configure(ocean_state, ocean.water_material)
	apartment_audio.configure(ocean_state, glass, coast)
	var environment: Environment = world_environment.environment
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#828d96")
	environment.fog_sky_affect = 0.0
	environment.fog_depth_begin = 112.0
	environment.fog_depth_end = 760.0
	environment.fog_density = 0.49
	$CloudFilteredLight.directional_shadow_max_distance = 105.0
	get_tree().auto_accept_quit = false
	super._ready()
	view_select.set_item_text(0, "The Apartment")
	view_select.set_item_text(1, "The Rooftop")
	set_view(Perspective.ROOFTOP if OS.get_cmdline_user_args().has("--rooftop") else Perspective.APARTMENT)
	toggle_hud(false)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("apartment_hud"):
		toggle_hud(not hud_visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ocean_next_view"):
		if not event.is_echo():
			set_view(1 - current_view)
		get_viewport().set_input_as_handled()
	else:
		super._input(event)


func set_view(index: int) -> void:
	current_view = index
	if index == Perspective.ROOFTOP:
		observer.set_spawn_pose(rooftop.spawn_pose(), deg_to_rad(-7.0))
	else:
		var yaw := Basis(Vector3.UP, ApartmentLayout.LOOK_FRONT)
		observer.set_spawn_pose(Transform3D(yaw, ApartmentLayout.SPAWN), deg_to_rad(-4.0))
	apartment_audio.set_rooftop_profile(index == Perspective.ROOFTOP, rooftop)
	view_select.select(index)
	get_node("HUD/Controls/Rows/TitleRow/Title").text = "Rooftop controls" if index == Perspective.ROOFTOP else "Apartment controls"
	sync_event_ui()


func reset_lab() -> void:
	ocean_state.reset()
	sync_controls()
	set_quality(1)
	set_view(current_view)


func set_quality(index: int) -> void:
	super.set_quality(index)
	glass.set_quality(index)
	rooftop.set_quality(index)
	var environment: Environment = world_environment.environment
	environment.ssao_enabled = index == 2
	environment.ssao_radius = 1.7
	environment.ssao_intensity = 0.83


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
	if not hud_visible:
		return
	status_elapsed += delta
	if status_elapsed >= 0.15:
		status_elapsed = 0.0
		var eye: Vector3 = observer.camera.global_position
		update_event_status(ocean_state.elevation_at(Vector2(eye.x, eye.z), ocean_state.sim_time), false)
		if current_view == Perspective.ROOFTOP:
			%EventStatus.text += "\nThe Rooftop   •   Deck wash %d%%" % roundi(rooftop.overflow * 100.0)
		else:
			%EventStatus.text += "\nDry interior   •   Mean glass coverage %d%%" % roundi(glass.exterior_coverage * 100.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and not closing:
		closing = true
		apartment_audio.stop_all()
		# The mixer releases playback references on its next update.
		await get_tree().create_timer(0.09).timeout
		get_tree().quit()
