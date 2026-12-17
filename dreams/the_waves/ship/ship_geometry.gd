extends RefCounted

const WOOD := preload("res://dreams/the_waves/shaders/ship_timber.gdshader")
const SPRAY := preload("res://dreams/the_waves/shaders/ship_spray.gdshader")
const DECK_LAYER := 2
# z, half beam. Negative z is the bow.
const SECTIONS := [
	Vector2(-30.4, 0.18), Vector2(-27.9, 2.4), Vector2(-24.0, 4.58), Vector2(-19.5, 6.53),
	Vector2(-12.0, 7.29), Vector2(0.0, 7.48), Vector2(12.0, 7.31), Vector2(20.0, 6.65),
	Vector2(25.9, 5.47), Vector2(29.1, 4.34), Vector2(29.7, 0.14),
]
const STRAKES := [Vector2(-7.95, 0.21), Vector2(-7.1, 0.63), Vector2(-5.55, 0.86),
	Vector2(-3.60, 0.97), Vector2(-1.75, 1.04), Vector2(-0.34, 1.02), Vector2(0.0, 1.0)]

var vessel: Node3D
var deck_finish: ShaderMaterial
var spray_finish: ShaderMaterial
var film_finish: ShaderMaterial
var spray_meshes: Array[MeshInstance3D] = []


func build(root: Node3D) -> void:
	vessel = root
	deck_finish = wood(Color("#76563f"), 1)
	var dark_hull := wood(Color("#5f4030"), 2)
	var beam := wood(Color("#543829"))
	var trim := wood(Color("#654737"))
	var roof := wood(Color("#644c3d"), 3)
	var steel := solid(Color("#514e44"), 0.8)
	build_hull(dark_hull, trim)
	build_deck(beam, trim)
	build_pavilion(beam, trim, roof, steel)
	build_berth_fittings(beam, steel)
	build_rigging(beam, trim, steel)
	build_stern(beam, trim, roof)
	build_deck_fittings(beam, trim, steel)
	build_water_effects()


func build_hull(material: ShaderMaterial, trim: ShaderMaterial) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for side: float in [-1.0, 1.0]:
		for ring: int in range(STRAKES.size() - 1):
			for index: int in range(SECTIONS.size() - 1):
				var a: Vector3 = hull_point(index, ring, side)
				var b: Vector3 = hull_point(index + 1, ring, side)
				var c: Vector3 = hull_point(index + 1, ring + 1, side)
				var d: Vector3 = hull_point(index, ring + 1, side)
				var previous: int = maxi(0, index - 1)
				var next: int = mini(SECTIONS.size() - 1, index + 2)
				for segment: int in range(4):
					var start: float = segment * 0.25
					var end: float = start + 0.25
					var bottom_before: Vector3 = hull_point(previous, ring, side)
					var bottom_after: Vector3 = hull_point(next, ring, side)
					var top_before: Vector3 = hull_point(previous, ring + 1, side)
					var top_after: Vector3 = hull_point(next, ring + 1, side)
					quad(surface, a.cubic_interpolate(b, bottom_before, bottom_after, start),
						a.cubic_interpolate(b, bottom_before, bottom_after, end),
						d.cubic_interpolate(c, top_before, top_after, end),
						d.cubic_interpolate(c, top_before, top_after, start), side < 0.0)
	for end: int in [0, SECTIONS.size() - 1]:
		for ring: int in range(STRAKES.size() - 1):
			var a: Vector3 = hull_point(end, ring, -1.0)
			var b: Vector3 = hull_point(end, ring, 1.0)
			var c: Vector3 = hull_point(end, ring + 1, 1.0)
			var d: Vector3 = hull_point(end, ring + 1, -1.0)
			quad(surface, a, b, c, d, end == 0)
	surface.generate_normals()
	mesh_node(surface.commit())
	for side: float in [-1.0, 1.0]:
		for i: int in range(SECTIONS.size() - 1):
			for strake: int in [3, 5, 6]:
				var a: Vector3 = hull_point(i, strake, side) + Vector3.RIGHT * side * 0.03
				var b: Vector3 = hull_point(i + 1, strake, side) + Vector3.RIGHT * side * 0.03
				beam_between(a, b, Vector2(0.22, 0.13), trim)


func hull_point(section: int, strake: int, side: float) -> Vector3:
	var cross: Vector2 = SECTIONS[section]
	var level: Vector2 = STRAKES[strake]
	var sheer: float = 0.30 * smoothstep(16.0, 25.5, absf(cross.x))
	var draft_length: float = cross.x * lerpf(0.78, 1.0, (level.x + 7.95) / 7.95)
	return Vector3(side * cross.y * level.y, level.x + sheer, draft_length)


func build_deck(beam: ShaderMaterial, trim: ShaderMaterial) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(SECTIONS.size() - 1):
		var a: Vector2 = SECTIONS[i]
		var b: Vector2 = SECTIONS[i + 1]
		quad(surface, Vector3(-a.y, 0.0, a.x), Vector3(a.y, 0.0, a.x),
			Vector3(b.y, 0.0, b.x), Vector3(-b.y, 0.0, b.x), false)
	surface.generate_normals()
	var deck: ArrayMesh = surface.commit()
	mesh_node(deck)
	var floor_shape: ConcavePolygonShape3D = deck.create_trimesh_shape()
	floor_shape.backface_collision = true
	collision(Transform3D.IDENTITY, floor_shape)
	for side: float in [-1.0, 1.0]:
		for i: int in range(2, SECTIONS.size() - 2):
			var a: Vector2 = SECTIONS[i]
			var b: Vector2 = SECTIONS[i + 1]
			var edge_a := Vector3(side * (a.y - 0.20), 0.94, a.x)
			var edge_b := Vector3(side * (b.y - 0.20), 0.94, b.x)
			beam_between(edge_a, edge_b, Vector2(0.16, 0.13), trim)
			beam_between(edge_a - Vector3.UP * 0.47, edge_b - Vector3.UP * 0.47, Vector2(0.075, 0.10), trim)
			box(edge_a - Vector3.UP * 0.51, Vector3(0.15, 1.05, 0.15), beam)
			var barrier: Vector3 = (edge_a + edge_b) * 0.5 - Vector3.UP * 0.43
			box(barrier, Vector3(0.18, 1.02, edge_a.distance_to(edge_b) + 0.07), beam, true, false,
				Basis.looking_at((edge_b - edge_a).normalized()))
	box(Vector3(0, 0.54, -19.2), Vector3(11.50, 1.08, 0.19), beam, true, false)
	box(Vector3(0, 0.54, 18.12), Vector3(13.20, 1.08, 0.19), beam, true, false)
	for side: float in [-1.0, 1.0]:
		for z: float in [-20.2, 17.0]:
			box(Vector3(side * 2.24, 0.38, z), Vector3(0.24, 0.79, 0.26), beam)
	beam_between(Vector3(-4.4, 0.95, -20.0), Vector3(4.4, 0.95, -20.0), Vector2(0.16, 0.14), trim)
	beam_between(Vector3(-5.48, 0.95, 15.65), Vector3(5.48, 0.95, 15.65), Vector2(0.16, 0.14), trim)


func build_pavilion(beam: ShaderMaterial, trim: ShaderMaterial, roof: ShaderMaterial, steel: StandardMaterial3D) -> void:
	var lamp := solid(Color("#c0925a"), 0.52)
	lamp.emission_enabled = true
	lamp.emission = Color("#dbac68")
	lamp.emission_energy_multiplier = 0.37
	for z: float in [-11.4, -5.1, 1.0, 7.2, 12.0]:
		for side: float in [-1.0, 1.0]:
			var x: float = side * 4.38
			box(Vector3(x, 2.45, z), Vector3(0.41, 4.90, 0.46), beam, true)
			box(Vector3(x, 0.15, z), Vector3(0.55, 0.29, 0.57), steel)
			box(Vector3(x, 4.68, z), Vector3(0.61, 0.40, 0.57), trim)
			beam_between(Vector3(x, 3.65, z), Vector3(x, 4.75, z + 0.83), Vector2(0.15, 0.22), trim)
			beam_between(Vector3(x, 3.85, z), Vector3(side * 3.53, 4.84, z), Vector2(0.19, 0.20), trim)
		box(Vector3(0, 4.91, z), Vector3(9.42, 0.37, 0.37), beam)
		for side: float in [-1.0, 1.0]:
			beam_between(Vector3(0, 6.04, z), Vector3(side * 5.45, 4.86, z), Vector2(0.22, 0.27), trim)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 4.43, 4.95, 0.37), Vector3(0.43, 0.41, 25.4), beam)
		box(Vector3(side * 2.80, 5.48, 0.30), Vector3(5.75, 0.26, 26.6), roof, false, true,
			Basis(Vector3.BACK, -side * 0.212))
		box(Vector3(side * 5.62, 4.92, 0.30), Vector3(0.23, 0.29, 27.0), trim)
		for z: float in [-9.8, 9.15]:
			box(Vector3(side * 3.93, 4.25, z), Vector3(0.12, 0.58, 0.12), steel)
			box(Vector3(side * 3.93, 3.98, z), Vector3(0.24, 0.30, 0.24), lamp)
		for z: float in [-5.8, 5.8]:
			box(Vector3(side * 5.14, 0.43, z), Vector3(0.48, 0.16, 2.19), trim, true)
			for end: float in [-0.84, 0.84]:
				box(Vector3(side * 5.14, 0.24, z + end), Vector3(0.32, 0.46, 0.15), beam)
	box(Vector3(0, 6.15, 0.30), Vector3(0.36, 0.29, 27.0), trim)
	box(Vector3(-3.35, 0.26, 11.0), Vector3(0.88, 0.52, 1.16), trim, true)


func build_berth_fittings(wooden: ShaderMaterial, steel: StandardMaterial3D) -> void:
	var side: float = CoastalLayout.MOORING_SIDE
	for z: float in [-13.8, 14.1]:
		box(Vector3(side * 4.89, 0.31, z), Vector3(0.32, 0.63, 0.31), steel, true)
		box(Vector3(side * 4.89, 0.59, z), Vector3(0.55, 0.18, 0.17), steel)
		# Buoyant guide floats follow the vessel. Their connection lives at the waterline.
		box(Vector3(side * 9.28, -4.45, z), Vector3(2.20, 1.48, 4.85), wooden)
		box(Vector3(side * 9.30, -3.63, z), Vector3(1.99, 0.16, 4.57), steel)
		beam_between(Vector3(side * 5.90, -3.28, z), Vector3(side * 9.0, -3.28, z), Vector2(0.23, 0.24), steel)
		box(Vector3(side * 8.83, -3.14, z), Vector3(0.34, 1.23, 0.34), steel)


func build_rigging(beam: ShaderMaterial, trim: ShaderMaterial, steel: StandardMaterial3D) -> void:
	var canvas := solid(Color("#a69b82"), 0.89)
	var cord := solid(Color("#6e624f"), 0.92)
	for index: int in range(3):
		var z: float = [-18.2, -0.65, 15.5][index]
		var height: float = [21.0, 26.5, 19.2][index]
		timber_between(Vector3(0, 0.12, z), Vector3(0, height, z + 0.85), 0.32, 0.15, beam)
		for level: float in [0.57, 0.79]:
			var y: float = height * level
			var span: float = (1.32 - level) * (10.0 + index)
			timber_between(Vector3(-span, y - 0.14, z + 0.36), Vector3(span, y + 0.16, z + 0.36), 0.11, 0.085, trim)
			for roll: int in range(9):
				var x: float = (roll - 4) * span * 0.217
				timber_between(Vector3(x - span * 0.12, y - 0.24, z + 0.40),
					Vector3(x + span * 0.12, y - 0.28 + 0.15 * sin(roll * 2.7), z + 0.43),
					0.18 + 0.065 * (roll % 3), 0.20, canvas)
			for side: float in [-1.0, 1.0]:
				timber_between(Vector3(side * span, y, z + 0.36), Vector3(0, height * 0.92, z + 0.69), 0.017, 0.017, cord)
		for side: float in [-1.0, 1.0]:
			for offset: float in [-3.0, 1.0, 3.8]:
				timber_between(Vector3(side * 6.1, 0.38, z + offset),
					Vector3(0, height * 0.78, z + 0.5), 0.026, 0.021, cord)
			box(Vector3(side * 6.12, 0.46, z + 1.0), Vector3(0.28, 0.67, 0.44), steel)
	timber_between(Vector3(0, 2.1, -25.0), Vector3(0, 4.85, -34.0), 0.21, 0.09, beam)
	timber_between(Vector3(0, 4.85, -34.0), Vector3(0, 17.0, -17.56), 0.03, 0.03, cord)
	timber_between(Vector3(0, 21.0, -17.35), Vector3(0, 26.5, 0.2), 0.033, 0.031, cord)
	timber_between(Vector3(0, 26.5, 0.2), Vector3(0, 19.2, 16.35), 0.031, 0.028, cord)
	for at: Vector3 in [Vector3(-4.95, 0.42, 10.2), Vector3(5.15, 0.42, 13.9), Vector3(-3.05, 0.42, 14.7)]:
		timber_between(at - Vector3.UP * 0.38, at + Vector3.UP * 0.37, 0.40, 0.34, trim)
		for rise: float in [-0.24, 0.25]:
			timber_between(at + Vector3.UP * (rise - 0.045), at + Vector3.UP * (rise + 0.045), 0.41, 0.41, steel)


func build_stern(beam: ShaderMaterial, trim: ShaderMaterial, roof: ShaderMaterial) -> void:
	var panes := solid(Color("#68756e"), 0.49)
	box(Vector3(0, 0.94, 22.35), Vector3(10.85, 1.86, 11.4), beam)
	box(Vector3(0, 3.3, 23.4), Vector3(10.2, 2.85, 7.9), trim)
	box(Vector3(0, 4.82, 23.4), Vector3(10.8, 0.31, 8.5), roof)
	for side: float in [-1.0, 1.0]:
		for z: float in [20.65, 22.8, 24.95, 27.1]:
			box(Vector3(side * 5.125, 3.19, z), Vector3(0.13, 1.15, 1.11), beam)
			box(Vector3(side * 5.201, 3.19, z), Vector3(0.047, 0.92, 0.87), panes)
			box(Vector3(side * 5.232, 3.20, z), Vector3(0.042, 1.05, 0.07), trim)
	for step: int in range(7):
		box(Vector3(-3.68, 0.12 + step * 0.245, 15.4 + step * 0.40),
			Vector3(1.46, 0.22 + step * 0.48, 0.46), trim)
	beam_between(Vector3(-4.43, 0.81, 15.28), Vector3(-4.43, 2.36, 18.06), Vector2(0.13, 0.14), beam)


func build_deck_fittings(beam: Material, trim: Material, steel: Material) -> void:
	var rope := solid(Color("#82735c"), 0.91)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 5.48, 0.081, -8.3 + side * 0.36)
		for turn: int in range(4):
			var coil := TorusMesh.new()
			coil.inner_radius = 0.13 + turn * 0.087
			coil.outer_radius = coil.inner_radius + 0.059
			coil.rings = 18
			coil.ring_segments = 8
			coil.material = rope
			mesh_node(coil).position = at + Vector3(0, turn * 0.013, 0)
		var chest := Vector3(side * 4.65, 0.36, -15.0)
		box(chest, Vector3(0.96, 0.70, 1.14), beam, true)
		for runner: float in [-0.31, 0.31]:
			box(chest + Vector3(runner, 0.37, 0.0), Vector3(0.10, 0.076, 1.20), trim)
		box(chest + Vector3(0.0, 0.14, -0.58), Vector3(0.14, 0.16, 0.05), steel)
		for pin_z: float in [-10.82, -10.59, -10.37, -10.12]:
			var pin := Vector3(side * 4.39, 0.91, pin_z)
			timber_between(pin, pin + Vector3.UP * 0.29, 0.033, 0.055, trim)
		box(Vector3(side * 4.39, 0.96, -10.48), Vector3(0.32, 0.09, 1.12), beam)


func timber_between(a: Vector3, b: Vector3, start: float, end: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 1
	cylinder.height = a.distance_to(b)
	cylinder.bottom_radius = start
	cylinder.top_radius = end
	cylinder.material = material
	var frame := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	mesh_node(cylinder).transform = Transform3D(frame, (a + b) * 0.5)


func build_water_effects() -> void:
	spray_finish = ShaderMaterial.new()
	spray_finish.shader = SPRAY
	film_finish = spray_finish.duplicate()
	film_finish.set_shader_parameter("deck_film", true)
	for side: float in [-1.0, 1.0]:
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(4.95, 38.9)
		mesh.orientation = PlaneMesh.FACE_X
		var panel := mesh_node(mesh)
		panel.position = Vector3(side * 7.36, -1.62, 0.0)
		# Keep phase and spray height in deck coordinates for both panels.
		mesh.center_offset = panel.position
		panel.position = Vector3.ZERO
		panel.material_override = spray_finish
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.visible = false
		spray_meshes.append(panel)
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.55, 30.6)
	plane.subdivide_width = 16
	plane.subdivide_depth = 30
	var deck_film := mesh_node(plane)
	deck_film.position.y = 0.018
	deck_film.material_override = film_finish
	deck_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck_film.visible = false
	spray_meshes.append(deck_film)


func update_water(seconds: float, side_impact: Vector2, wash: float, wet: float) -> void:
	deck_finish.set_shader_parameter("spray", wet)
	deck_finish.set_shader_parameter("voyage_time", seconds)
	spray_meshes[0].visible = side_impact.x > 0.08
	spray_meshes[1].visible = side_impact.y > 0.08
	spray_meshes[2].visible = wash > 0.035
	spray_finish.set_shader_parameter("event_time", seconds)
	spray_finish.set_shader_parameter("side_impact", side_impact)
	film_finish.set_shader_parameter("event_time", seconds)
	film_finish.set_shader_parameter("deck_wash", wash)


func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, reverse: bool) -> void:
	for point: Vector3 in ([a, d, c, a, c, b] if reverse else [a, b, c, a, c, d]):
		surface.add_vertex(point)


func mesh_node(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	vessel.add_child(instance)
	return instance


func box(at: Vector3, size: Vector3, material: Material, collidable: bool = false,
		visible_mesh: bool = true, frame: Basis = Basis.IDENTITY) -> void:
	if visible_mesh:
		var primitive := BoxMesh.new()
		primitive.size = size
		primitive.material = material
		mesh_node(primitive).transform = Transform3D(frame, at)
	if collidable:
		var shape := BoxShape3D.new()
		shape.size = size
		collision(Transform3D(frame, at), shape)


func collision(frame: Transform3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DECK_LAYER
	body.collision_mask = 0
	body.transform = frame
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	vessel.add_child(body)


func beam_between(a: Vector3, b: Vector3, width: Vector2, material: Material) -> void:
	box((a + b) * 0.5, Vector3(width.x, width.y, (b - a).length() + 0.04), material,
		false, true, Basis.looking_at((b - a).normalized()))


func wood(tint: Color, boards: int = 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WOOD
	material.set_shader_parameter("timber", tint)
	material.set_shader_parameter("boards", boards)
	material.set_shader_parameter("wood_color", preload("res://dreams/the_waves/assets/pbr/Planks009_Color.jpg"))
	material.set_shader_parameter("wood_normal", preload("res://dreams/the_waves/assets/pbr/Planks009_NormalGL.jpg"))
	material.set_shader_parameter("wood_roughness", preload("res://dreams/the_waves/assets/pbr/Planks009_Roughness.jpg"))
	return material


func solid(tint: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	return material
