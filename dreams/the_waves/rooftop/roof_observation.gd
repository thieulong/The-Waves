extends Node3D

const DECK_Y := CoastalLayout.ROOFTOP_DECK_Y
const HALF_SIZE := Vector2(8.2, 10.0)
const DRY_MARGIN := 0.88
const BLEND_LIMIT := 9.2
const DECK_SHADER := preload("res://dreams/the_waves/shaders/rooftop_concrete.gdshader")
const FILM_SHADER := preload("res://dreams/the_waves/shaders/rooftop_film.gdshader")
const DROPLETS := preload("res://dreams/the_waves/water/impact_droplets.gd")
const CONCRETE := preload("res://dreams/the_waves/assets/city_surfaces/Concrete034_Color.jpg")

var state: OceanState
var deck_material: ShaderMaterial
var film_material: ShaderMaterial
var film: MeshInstance3D
var contact: float = 0.0
var overflow: float = 0.0
var wetness: float = 0.0
var local_height: float = 0.0
var spray: MultiMeshInstance3D


func _ready() -> void:
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	position = Vector3(site.x, DECK_Y, site.y)
	deck_material = ShaderMaterial.new()
	deck_material.shader = DECK_SHADER
	deck_material.set_shader_parameter("concrete", CONCRETE)
	deck_material.set_shader_parameter("relief_map", preload("res://dreams/the_waves/assets/pbr/Concrete034_NormalGL.jpg"))
	deck_material.set_shader_parameter("roughness_map", preload("res://dreams/the_waves/assets/pbr/Concrete034_Roughness.jpg"))
	deck_material.set_shader_parameter("footprint", HALF_SIZE)
	deck_material.set_shader_parameter("center", site)
	var hatch: Rect2 = CoastalLayout.ROOF_ACCESS
	for strip: Rect2 in [
		Rect2(-HALF_SIZE.x, -HALF_SIZE.y, HALF_SIZE.x * 2.0, hatch.position.y + HALF_SIZE.y),
		Rect2(-HALF_SIZE.x, hatch.end.y, HALF_SIZE.x * 2.0, HALF_SIZE.y - hatch.end.y),
		Rect2(-HALF_SIZE.x, hatch.position.y, hatch.position.x + HALF_SIZE.x, hatch.size.y),
		Rect2(hatch.end.x, hatch.position.y, HALF_SIZE.x - hatch.end.x, hatch.size.y),
	]:
		var center: Vector2 = strip.get_center()
		box(Vector3(center.x, -0.19, center.y), Vector3(strip.size.x, 0.38, strip.size.y), deck_material, true)
	var render_wall := finish(Color("#77746b"), 0.94)
	var coping := finish(Color("#64605b"), 0.83)
	var grate := finish(Color("#48483e"), 0.86)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (HALF_SIZE.x - 0.16)
		var z: float = side * (HALF_SIZE.y - 0.16)
		box(Vector3(x, 0.48, 0), Vector3(0.30, 0.96, HALF_SIZE.y * 2.0 - 0.40), render_wall, true)
		box(Vector3(0, 0.48, z), Vector3(HALF_SIZE.x * 2.0, 0.96, 0.30), render_wall, true)
		box(Vector3(x, 0.98, 0), Vector3(0.46, 0.12, HALF_SIZE.y * 2.0 - 0.48), coping)
		box(Vector3(0, 0.98, z), Vector3(HALF_SIZE.x * 2.0, 0.12, 0.46), coping)
		for x_drain: float in [-5.2, -2.9, 4.8]:
			var position_local := Vector3(x_drain, 0.009, z - side * 0.68)
			box(position_local, Vector3(0.43, 0.023, 0.32), coping)
			for line: int in range(5):
				box(position_local + Vector3((line - 2) * 0.067, 0.014, 0), Vector3(0.027, 0.011, 0.25),
					grate)
	build_services(render_wall, coping)
	build_ladder(hatch, coping)
	var plane := PlaneMesh.new()
	plane.size = HALF_SIZE * 2.0 - Vector2.ONE * 0.60
	plane.subdivide_width = 40
	plane.subdivide_depth = 40
	film_material = ShaderMaterial.new()
	film_material.shader = FILM_SHADER
	film_material.set_shader_parameter("footprint", HALF_SIZE)
	film_material.set_shader_parameter("access_opening", Vector4(hatch.position.x, hatch.position.y, hatch.end.x, hatch.end.y))
	film = MeshInstance3D.new()
	film.mesh = plane
	film.material_override = film_material
	film.position.y = 0.017
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visible = false
	add_child(film)


func build_services(render_wall: StandardMaterial3D, coping: StandardMaterial3D) -> void:
	var metal := finish(Color("#737e77"), 0.70)
	var dark := finish(Color("#464e48"), 0.73)
	var service := finish(Color("#8f897b"), 0.87)
	box(Vector3(4.8, 1.28, 5.35), Vector3(4.48, 2.56, 5.02), render_wall, true)
	box(Vector3(4.8, 2.59, 5.35), Vector3(4.84, 0.16, 5.36), coping)
	box(Vector3(4.8, 1.06, 2.81), Vector3(1.05, 2.12, 0.065), metal)
	box(Vector3(5.11, 1.07, 2.748), Vector3(0.09, 0.05, 0.065), dark)
	box(Vector3(6.14, 2.55, 3.08), Vector3(0.24, 1.10, 0.23), dark)
	box(Vector3(6.14, 3.13, 3.16), Vector3(0.23, 0.23, 0.53), metal)
	for z: float in [3.4, 5.65, 7.13]:
		box(Vector3(-6.22, 0.37, z), Vector3(1.24, 0.69, 1.0), service, true)
		box(Vector3(-5.59, 0.40, z), Vector3(0.05, 0.48, 0.71), dark)
		for i: int in range(8):
			box(Vector3(-5.55, 0.19 + i * 0.060, z), Vector3(0.032, 0.017, 0.69), metal)
		box(Vector3(-7.00, 0.19, z - 0.27), Vector3(0.32, 0.13, 0.12), metal)
	box(Vector3(-7.29, 0.18, 4.73), Vector3(0.14, 0.16, 6.76), metal)
	box(Vector3(5.55, 0.48, -4.55), Vector3(1.20, 0.92, 1.08), render_wall, true)
	box(Vector3(5.55, 0.98, -4.55), Vector3(1.3, 0.13, 1.16), metal)
	for i: int in range(4):
		box(Vector3(5.55, 0.33 + 0.123 * i, -5.10), Vector3(0.75, 0.055, 0.04), dark)


func build_ladder(hatch: Rect2, surround: StandardMaterial3D) -> void:
	var ladder := finish(Color("#6e2424"), 0.72)
	var rubbed := finish(Color("#886352"), 0.85)
	var z: float = hatch.get_center().y
	var wall: float = hatch.end.x
	var ladder_x: float = wall - 0.25
	box(Vector3(hatch.get_center().x, -2.88, z), Vector3(hatch.size.x, 0.13, hatch.size.y), surround, true)
	for side: float in [-1.0, 1.0]:
		box(Vector3(ladder_x, -1.17, z + side * 0.30), Vector3(0.069, 3.00, 0.073), ladder)
		for y: float in [-2.43, -1.39, -0.36]:
			box(Vector3((wall + ladder_x) * 0.5, y, z + side * 0.30), Vector3(0.33, 0.061, 0.080), rubbed)
		box(Vector3(hatch.position.x + hatch.size.x * 0.5, 0.30, z + side * (hatch.size.y * 0.5 + 0.03)),
			Vector3(hatch.size.x + 0.09, 0.60, 0.13), surround, true)
	for i: int in range(10):
		box(Vector3(ladder_x, -2.67 + i * 0.286, z), Vector3(0.063, 0.049, 0.61), ladder if i % 4 != 1 else rubbed)
	# A low coping reveals the rungs. Collision keeps the open shaft out of the walkable area.
	var guard_x: float = hatch.position.x - 0.03
	box(Vector3(guard_x, 0.087, z), Vector3(0.16, 0.174, hatch.size.y + 0.16), surround)
	box(Vector3(hatch.end.x + 0.06, 0.085, z), Vector3(0.12, 0.17, hatch.size.y), surround, true)
	box(Vector3(hatch.end.x + 0.06, 0.52, z), Vector3(0.15, 1.04, hatch.size.y + 0.11),
		null, true)
	var guard := StaticBody3D.new()
	guard.name = "LadderGuard"
	guard.position = Vector3(guard_x, 0.51, z)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.15, 1.04, hatch.size.y + 0.16)
	collider.shape = shape
	guard.add_child(collider)
	add_child(guard)


func finish(tint: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	return material


func box(at: Vector3, size: Vector3, material: Material, solid: bool = false) -> void:
	if material != null:
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		var furniture := MeshInstance3D.new()
		furniture.mesh = mesh
		furniture.position = at
		add_child(furniture)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)


func configure(world: OceanState, water: ShaderMaterial) -> void:
	state = world
	spray = DROPLETS.new()
	add_child(spray)
	spray.initialize(Vector2(15.5, 0.51), 1.75, 2.46, 580.0)
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	water.set_shader_parameter("roof_shape", Vector4(site.x, site.y, DECK_Y, 1.0))
	water.set_shader_parameter("roof_footprint", HALF_SIZE)
	water.set_shader_parameter("roof_blend", Vector2(DRY_MARGIN, BLEND_LIMIT))
	state.time_changed.connect(sync_surface)
	sync_surface()


func set_quality(tier: int) -> void:
	deck_material.set_shader_parameter("quality", tier)
	spray.set_quality(tier)


func spawn_pose() -> Transform3D:
	# Look obliquely towards the planted opening in the opposite city skyline.
	return Transform3D(Basis(Vector3.UP, 0.19), position + Vector3(-0.9, 0.91, 0.4))


func sync_surface() -> void:
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	var time: float = state.sim_time
	local_height = state.elevation_at(site, time)
	contact = 0.0
	overflow = 0.0
	wetness = 0.0
	if state.tsunami.active:
		var direction: Vector2 = state.tsunami.direction()
		var along: float = minf(HALF_SIZE.x / maxf(0.001, absf(direction.x)),
			HALF_SIZE.y / maxf(0.001, absf(direction.y)))
		var lip: Vector2 = site - direction * (along + 1.2)
		var sample: Vector4 = state.surface_and_velocity_at(lip, time)
		var at_crest: float = time + state.tsunami.signed_distance(lip, time) / state.tsunami.speed
		var peak: float = state.elevation_at(lip, at_crest)
		var since_crest: float = time - at_crest
		var stored_water: float = smoothstep(DECK_Y - 0.23, DECK_Y + 1.0, peak)
		var hold_end: float = state.tsunami.surge_duration + state.tsunami.width / state.tsunami.speed
		var residual: float = smoothstep(-0.5, 4.0, since_crest) 			* (1.0 - smoothstep(hold_end + 8.0, hold_end + 42.0, since_crest))
		contact = smoothstep(DECK_Y - 0.23, DECK_Y + 1.8, sample.x) * smoothstep(-0.5, 4.0, sample.w)
		overflow = smoothstep(DECK_Y - 0.28, DECK_Y + 1.6, sample.x) * 0.83
		wetness = maxf(overflow, residual * stored_water * 0.79)
		var flow: Vector2 = state.horizontal_flow_at(lip, time)
		var film_direction: Vector2 = direction if flow.length_squared() < 0.09 else flow.normalized()
		deck_material.set_shader_parameter("flow", film_direction)
		film_material.set_shader_parameter("flow", film_direction)
		spray.position = Vector3(-direction.x * along, 0.40, -direction.y * along)
		spray.rotation.y = atan2(direction.x, direction.y)
	spray.update_impact(time, contact)
	deck_material.set_shader_parameter("simulation_time", time)
	deck_material.set_shader_parameter("wash", Vector3(overflow, contact, wetness))
	film.visible = overflow > 0.035
	if film.visible:
		film_material.set_shader_parameter("simulation_time", time)
		film_material.set_shader_parameter("overflow", overflow)
		film_material.set_shader_parameter("contact", contact)
