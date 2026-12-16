extends Node3D

## Host-coordinate dimensions follow ApartmentLayout; this node is placed at the carpet.
const SURFACE_SHADER := preload("res://dreams/the_waves/shaders/studio_surface.gdshader")
const GLASS_SHADER := preload("res://dreams/the_waves/shaders/apartment_glass.gdshader")
const WINDOW_WIDTH := ApartmentLayout.HALF_WIDTH * 2.0
const WINDOW_HEIGHT := ApartmentLayout.WINDOW_TOP - ApartmentLayout.WINDOW_SILL

var windows: Array[MeshInstance3D] = []


func _ready() -> void:
	var painted := surface(Color("#c4b9a2"), 0.94, 0)
	var ceiling := surface(Color("#b7b8ae"), 0.97, 0)
	var navy := surface(Color("#2b3e57"), 0.98, 1)
	var steel := surface(Color("#222a2d"), 0.39, 0)
	var teak := surface(Color("#77472d"), 0.62, 2)
	var dark_teak := surface(Color("#493027"), 0.71, 2)
	build_shell(painted, ceiling, navy, steel, teak)
	build_bed(teak, dark_teak)
	furnish(teak, dark_teak, steel)


func build_shell(painted: Material, ceiling: Material, navy: Material, steel: Material, teak: Material) -> void:
	box("Carpet", Vector3(0, -0.12, 0), Vector3(6.02, 0.24, 6.02), navy, true)
	box("Ceiling", Vector3(0, 3.10, 0), Vector3(6.34, 0.20, 6.34), ceiling, true)
	box("SolidWall", Vector3(-3.09, 1.5, 0), Vector3(0.18, 3, 6.18), painted, true)
	box("WallSkirting", Vector3(-2.981, 0.071, 0), Vector3(0.042, 0.14, 5.9), teak)
	box("CurtainPelmet", Vector3(0, 2.89, 0), Vector3(5.94, 0.084, 0.13), painted).position.z = -2.87
	for wall_index: int in range(ApartmentLayout.WALLS.size()):
		var outward: Vector3 = ApartmentLayout.WALLS[wall_index]
		var side: Vector3 = Vector3.UP.cross(outward)
		var wall := Node3D.new()
		wall.name = ApartmentLayout.WINDOW_NAMES[wall_index]
		add_child(wall)
		wall.transform = Transform3D(Basis(side, Vector3.UP, outward), outward * ApartmentLayout.HALF_WIDTH)
		box("GlassCollision", Vector3(0, 1.5, 0.02), Vector3(6, 3, 0.09), null, true, wall)
		for offset: float in [-3.0, -1.50, 0, 1.50, 3.0]:
			box("Mullion", Vector3(offset, 1.5, 0), Vector3(0.065, 3.0, 0.092), steel, false, wall)
		for offset: float in [ApartmentLayout.WINDOW_SILL, ApartmentLayout.WINDOW_TOP]:
			box("Rail", Vector3(0, offset, 0), Vector3(6.04, 0.11, 0.11), steel, false, wall)
		for offset: float in [-2.25, -0.75, 0.75, 2.25]:
			box("WindowCatch", Vector3(offset + 0.717, 1.23, -0.053), Vector3(0.038, 0.12, 0.03), steel, false, wall)
		var glass := ShaderMaterial.new()
		glass.shader = GLASS_SHADER
		glass.render_priority = 12
		glass.set_shader_parameter("wall_seed", float(wall_index) * 17.0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(5.996, WINDOW_HEIGHT)
		var pane := mesh_node("Glass", sheet, glass, Vector3(0, 1.5, -0.022), wall)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		windows.append(pane)

	var curtain := surface(Color("#8f755e"), 0.92, 3)
	for location: Vector3 in [Vector3(-2.76, 1.49, -2.81), Vector3(-2.76, 1.49, 2.81)]:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index: int in range(32):
			var a := float(index) / 32.0
			var b := float(index + 1) / 32.0
			var left := Vector3(a * 0.48, 1.43, sin(a * 35.0) * 0.023)
			var right := Vector3(b * 0.48, 1.43, sin(b * 35.0) * 0.023)
			var hem := Vector3(0.04, -2.86, 0.045)
			for point: Vector3 in [left, right, left + hem, right, right + hem, left + hem]:
				mesh.add_vertex(point)
		mesh.generate_normals()
		mesh_node("GatheredCurtain", mesh.commit(), curtain, location)


func build_bed(teak: Material, dark_teak: Material) -> void:
	var flax := surface(Color("#d4d0b9"), 0.98, 3)
	var white := surface(Color("#d2ccba"), 0.99, 3)
	var blanket := surface(Color("#58695c"), 0.94, 3)
	var trim := surface(Color("#a79a7b"), 0.97, 3)
	var center := Vector3(-1.61, 0, 0.28)
	box("BedCollision", center + Vector3.UP * 0.32, Vector3(2.28, 0.63, 1.46), null, true)
	soft_box("BedBase", center + Vector3.UP * 0.27, Vector3(2.18, 0.22, 1.42), 0.035, teak)
	for x: float in [-2.55, -0.68]:
		for z: float in [-0.33, 0.89]:
			box("BedLeg", Vector3(x, 0.09, z), Vector3(0.11, 0.18, 0.11), dark_teak)
	soft_box("Headboard", Vector3(-2.78, 0.69, 0.28), Vector3(0.15, 1.10, 1.48), 0.047, teak)
	for location: float in [-0.33, 0.89]:
		soft_box("HeadboardPost", Vector3(-2.76, 0.62, location), Vector3(0.21, 1.23, 0.10), 0.04, dark_teak)
	soft_box("Mattress", center + Vector3.UP * 0.465, Vector3(2.09, 0.24, 1.37), 0.095, flax)
	soft_box("MattressSeam", center + Vector3.UP * 0.454, Vector3(2.10, 0.021, 1.38), 0.009, trim)
	for index: int in range(2):
		var pillow := soft_box("Pillow", Vector3(-2.38, 0.658, -0.06 + index * 0.67), Vector3(0.43, 0.15, 0.60), 0.073, white)
		pillow.rotation.y = -0.10 + index * 0.19
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(30):
		for column: int in range(34):
			var a := Vector2(float(row) / 30.0, float(column) / 34.0)
			var b := a + Vector2(1.0 / 30.0, 1.0 / 34.0)
			for uv: Vector2 in [a, Vector2(a.x, b.y), b, a, b, Vector2(b.x, a.y)]:
				cloth.set_uv(uv)
				cloth.add_vertex(blanket_point(uv))
	cloth.generate_normals()
	mesh_node("DrapedBlanket", cloth.commit(), blanket, Vector3.ZERO)
	var throw := soft_box("FoldedThrow", Vector3(-0.66, 0.685, 0.54), Vector3(0.29, 0.075, 0.72), 0.035, trim)
	throw.rotation.y = 0.12


func blanket_point(uv: Vector2) -> Vector3:
	var edge: float = pow(absf(uv.y * 2.0 - 1.0), 9.0)
	var x: float = lerpf(-2.16, -0.48, uv.x) + sin(uv.y * 11.0) * 0.052 * (1.0 - uv.x)
	var y: float = 0.649 + sin(uv.x * 20.0 + uv.y * 12.0) * 0.021 \
		+ cos(uv.y * 22.0 - uv.x * 5.0) * 0.018 - edge * (0.14 + sin(uv.x * 18.0) * 0.024)
	var z: float = lerpf(-0.48, 1.04, uv.y) + sin(uv.x * 17.0) * edge * 0.031
	return Vector3(x, y, z)


func furnish(teak: Material, dark_teak: Material, steel: Material) -> void:
	var cream := surface(Color("#bdab83"), 0.86, 3)
	var rust := surface(Color("#8a5140"), 0.94, 3)
	var leather := surface(Color("#493833"), 0.83, 3)
	var paper := surface(Color("#b7b092"), 0.96, 0)
	var blue := surface(Color("#405c67"), 0.88, 3)
	box("BedsideCabinet", Vector3(-2.59, 0.31, -0.91), Vector3(0.51, 0.61, 0.46), teak, true)
	for level: float in [0.34, 0.51]:
		box("Drawer", Vector3(-2.325, level, -0.91), Vector3(0.027, 0.143, 0.40), dark_teak)
		box("DrawerPull", Vector3(-2.288, level, -0.91), Vector3(0.042, 0.021, 0.13), steel)
	cylinder("LampFoot", Vector3(-2.59, 0.641, -0.92), 0.094, 0.10, 0.047, dark_teak)
	cylinder("LampStem", Vector3(-2.59, 0.772, -0.92), 0.013, 0.017, 0.24, steel)
	cylinder("LampShade", Vector3(-2.59, 0.91, -0.92), 0.086, 0.155, 0.18, cream)
	box("BookOnTable", Vector3(-2.46, 0.636, -1.032), Vector3(0.16, 0.026, 0.15), rust)
	var lamp := OmniLight3D.new()
	lamp.name = "BedsideBounce"
	lamp.position = Vector3(-2.52, 0.88, -0.88)
	lamp.light_color = Color("#ffd0a0")
	lamp.light_energy = 0.47
	lamp.omni_range = 2.40
	add_child(lamp)
	var fill := OmniLight3D.new()
	fill.name = "WindowBounce"
	fill.light_color = Color("#c4d6dd")
	fill.light_energy = 0.54
	fill.omni_range = 5.3
	fill.position = Vector3(1.8, 1.98, -0.67)
	add_child(fill)

	box("CeilingBatten", Vector3(-0.5, 2.95, 0.35), Vector3(1.12, 0.058, 0.128), cream)
	box("BattenBase", Vector3(-0.5, 2.99, 0.35), Vector3(1.23, 0.035, 0.162), steel)
	box("ApartmentDoor", Vector3(-2.955, 1.05, -2.05), Vector3(0.075, 2.10, 0.84), dark_teak)
	for height: float in [0.11, 2.06]:
		box("DoorRail", Vector3(-2.903, height, -2.05), Vector3(0.043, 0.075, 0.90), teak)
	box("DoorHandle", Vector3(-2.86, 1.04, -1.76), Vector3(0.072, 0.038, 0.13), steel)
	box("LightSwitch", Vector3(-2.978, 1.22, -1.48), Vector3(0.047, 0.12, 0.078), cream)
	box("CeilingConduit", Vector3(-1.72, 2.978, 0.35), Vector3(1.34, 0.023, 0.023), cream)
	box("Outlet", Vector3(-2.978, 0.27, 1.31), Vector3(0.048, 0.086, 0.133), cream)
	box("PictureFrame", Vector3(-2.967, 1.81, 0.28), Vector3(0.054, 0.54, 0.76), dark_teak)
	box("PictureMat", Vector3(-2.936, 1.81, 0.28), Vector3(0.014, 0.465, 0.68), paper)
	box("Print", Vector3(-2.925, 1.81, 0.28), Vector3(0.012, 0.308, 0.51), blue)
	for i: int in range(4):
		box("PrintLand", Vector3(-2.917, 1.69 + i * 0.042, 0.26 + i * 0.058), Vector3(0.008, 0.037, 0.32 - i * 0.047), cream)
	var shirt := soft_box("LooseShirt", Vector3(-0.46, 0.027, -1.66), Vector3(0.45, 0.054, 0.52), 0.026, blue)
	shirt.rotation.y = 0.26
	for sign_value: float in [-1.0, 1.0]:
		var sleeve := soft_box("ShirtSleeve", Vector3(-0.58, 0.029, -1.66 + sign_value * 0.25), Vector3(0.21, 0.052, 0.22), 0.024, blue)
		sleeve.rotation.y = sign_value * 0.47
		var shoe := soft_box("Slipper", Vector3(0.25 + sign_value * 0.063, 0.044, 0.94 + sign_value * 0.113), Vector3(0.26, 0.086, 0.106), 0.039, leather)
		shoe.rotation.y = sign_value * 0.29
		soft_box("SlipperUpper", shoe.position + Vector3(-0.027, 0.039, 0), Vector3(0.116, 0.062, 0.108), 0.03, rust)
	for index: int in range(3):
		var book := box("FloorBook", Vector3(0.92 + index * 0.034, 0.019 + index * 0.032, 1.73), Vector3(0.22, 0.033, 0.16), [rust, paper, dark_teak][index])
		book.rotation.y = index * 0.13 - 0.24
	box("LowShelf", Vector3(-2.66, 0.34, 1.84), Vector3(0.53, 0.68, 0.63), teak, true)
	for index: int in range(6):
		box("ShelfBook", Vector3(-2.62, 0.767 + (index % 3) * 0.017, 1.60 + index * 0.084), Vector3(0.21, 0.175 + (index % 3) * 0.032, 0.065), [rust, blue, paper][index % 3])


func surface(color: Color, roughness: float, detail: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("detail_kind", detail)
	return material


func mesh_node(label: String, mesh: Mesh, material: Material, location: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	object.name = label
	object.mesh = mesh
	object.material_override = material
	var target: Node3D = self if parent == null else parent
	target.add_child(object)
	object.position = location
	return object


func box(label: String, location: Vector3, size: Vector3, material: Material, collider: bool = false, parent: Node3D = null) -> MeshInstance3D:
	if collider:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		var target: Node3D = self if parent == null else parent
		target.add_child(body)
		body.position = location
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
	if material == null:
		return null
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_node(label, mesh, material, location, parent)


func soft_box(label: String, location: Vector3, size: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var base := BoxMesh.new()
	base.size = size
	base.subdivide_width = 8
	base.subdivide_height = 8
	base.subdivide_depth = 8
	var arrays: Array = base.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inner: Vector3 = size * 0.5 - Vector3.ONE * radius
	for index: int in range(vertices.size()):
		var core: Vector3 = vertices[index].clamp(-inner, inner)
		normals[index] = (vertices[index] - core).normalized()
		vertices[index] = core + normals[index] * radius
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh_node(label, mesh, material, location)


func cylinder(label: String, location: Vector3, upper: float, lower: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = upper
	mesh.bottom_radius = lower
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	mesh_node(label, mesh, material, location)
