extends CharacterBody3D

## Speeds use world metres and look sensitivity uses radians per screen pixel.
@export_range(0.1, 10.0, 0.1) var walk_speed: float = 4.0
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0025
@export_range(10.0, 89.0, 1.0) var pitch_limit_degrees: float = 85.0

@onready var camera: Camera3D = $Camera3D

var spawn_transform: Transform3D
var spawn_pitch: float
var floating_deck: Node3D
var reduce_camera_motion: bool
var eye_level: float

func _ready() -> void:
	spawn_transform = global_transform
	spawn_pitch = camera.rotation.x
	eye_level = camera.position.y


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_inside_tree():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("reset_lab"):
		reset_observer()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_by(-event.screen_relative * mouse_sensitivity)


func look_by(rotation_delta: Vector2) -> void:
	rotate_y(rotation_delta.x)
	var limit: float = deg_to_rad(pitch_limit_degrees)
	camera.rotation.x = clampf(camera.rotation.x + rotation_delta.y, -limit, limit)


func _physics_process(delta: float) -> void:
	if not camera.top_level:
		var correction: float = 0.0
		if reduce_camera_motion and floating_deck != null:
			correction = clampf(-floating_deck.lift_speed * 0.017, -0.09, 0.09)
		camera.position.y = lerpf(camera.position.y, eye_level + correction, 1.0 - exp(-delta * 10.0))
	var movement: Vector2 = Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var look: Vector2 = Input.get_vector("look_right", "look_left", "look_down", "look_up")
		if look != Vector2.ZERO:
			look_by(look * delta * 1.65)

	var direction: Vector3 = global_basis * Vector3(movement.x, 0.0, movement.y)
	if floating_deck != null:
		walk_on_deck(direction)
		return
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func walk_on_deck(direction: Vector3) -> void:
	var normal: Vector3 = floating_deck.global_basis.y
	velocity = direction.slide(normal) * walk_speed - normal * 3.3
	move_and_slide()
	# Keep the upright capsule at deck level when a large 8x transform lands
	# between physics contact updates. The rail and column colliders still
	# constrain both horizontal directions through move_and_slide.
	var deck_position: Vector3 = floating_deck.to_local(global_position)
	deck_position.y = clampf(deck_position.y, 0.90, 0.98)
	global_position = floating_deck.to_global(deck_position)


func reset_observer() -> void:
	global_transform = spawn_transform
	if not camera.top_level:
		camera.position.y = eye_level
	camera.rotation.x = spawn_pitch
	velocity = Vector3.ZERO
	reset_physics_interpolation()

func set_spawn_pose(pose: Transform3D, pitch: float) -> void:
	spawn_transform = pose
	spawn_pitch = pitch
	reset_observer()
