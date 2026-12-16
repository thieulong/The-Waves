extends Node3D

## M03 exterior sightline kit. Local extents are shared world coordinates.
const COAST := 3.55
const ROAD_CENTER := 27.0
const ROAD_HEIGHT := 2.65
const VEHICLE_LENGTH := 332.0

var batches: Dictionary[String, Array] = {}
var vehicle_bodies: MultiMesh
var vehicle_roofs: MultiMesh
var vehicle_wheels: MultiMesh
var vehicle_origins: Array[Vector4] = []


func _ready() -> void:
	build_shore()
	build_highway()
	build_bridge()
	build_residential()
	flush_batches()
	build_traffic()


func build_shore() -> void:
	cube("terrain", Vector3(45, -1.05, 79), Vector3(230, 3.2, 150.9), Color("#777970"))
	cube("seawall", Vector3(18, -0.23, COAST), Vector3(178, 3.20, 0.80), Color("#777771"))
	cube("promenade", Vector3(12, 0.63, 6.0), Vector3(159, 0.45, 4.8), Color("#9c9685"))
	cube("terrain", Vector3(56, -1.13, -4.0), Vector3(93, 3.00, 24.5), Color("#8c8c7e"))
	cube("concrete", Vector3(0, 8.73, 0), Vector3(6.08, 17.5, 6.08), Color("#9b9587"))
	for level: int in range(5):
		var y: float = 1.82 + level * 3.35
		for side: float in [-1.0, 1.0]:
			cube("window", Vector3(3.06, y, 1.32 * side), Vector3(0.05, 1.43, 1.55), Color("#465556"))
			cube("window", Vector3(1.32 * side, y, -3.06), Vector3(1.55, 1.43, 0.05), Color("#4a5754"))
			cube("concrete", Vector3(1.32 * side, y - 0.79, -3.24), Vector3(2.0, 0.16, 0.6), Color("#b0a391"))
	cube("concrete", Vector3(0, 17.79, 0), Vector3(6.32, 0.34, 6.31), Color("#b2a897"))
	cube("concrete", Vector3(0, 21.16, 0), Vector3(6.36, 0.27, 6.35), Color("#a19a8b"))
	for index: int in range(18):
		var x: float = -36.0 + index * 5.3
		cube("rail", Vector3(x, 1.22, 4.25), Vector3(0.085, 0.78, 0.085), Color("#626b63"))
	cube("rail", Vector3(9, 1.54, 4.25), Vector3(90, 0.07, 0.09), Color("#73796c"))


func build_highway() -> void:
	cube("road", Vector3(14, ROAD_HEIGHT - 0.20, ROAD_CENTER), Vector3(390, 0.40, 22.0), Color("#414748"))
	for z: float in [ROAD_CENTER - 11.0, ROAD_CENTER + 11.0, ROAD_CENTER]:
		cube("concrete", Vector3(14, ROAD_HEIGHT + 0.42, z), Vector3(390, 0.84, 0.45), Color("#a39680"))
	for z: float in [ROAD_CENTER - 10.4, ROAD_CENTER - 0.76, ROAD_CENTER + 0.76, ROAD_CENTER + 10.4]:
		cube("marking", Vector3(14, ROAD_HEIGHT + 0.013, z), Vector3(389, 0.016, 0.12), Color("#ded7b9"))
	for lane: int in [-2, -1, 1, 2]:
		for step: int in range(42):
			cube("marking", Vector3(-175.0 + step * 9.25, ROAD_HEIGHT + 0.014, ROAD_CENTER + lane * 3.45),
				Vector3(3.5, 0.019, 0.13), Color("#c7c6b2"))
	for index: int in range(17):
		var x: float = -155.0 + index * 20.0
		for side: float in [-1.0, 1.0]:
			var z: float = ROAD_CENTER + side * 10.85
			cube("rail", Vector3(x, ROAD_HEIGHT + 3.4, z), Vector3(0.11, 6.8, 0.11), Color("#5f6663"))
			cube("rail", Vector3(x, ROAD_HEIGHT + 6.73, z - side * 0.85), Vector3(0.09, 0.075, 1.75), Color("#5f6663"))
			cube("fixture", Vector3(x, ROAD_HEIGHT + 6.67, z - side * 1.71), Vector3(0.28, 0.11, 0.38), Color("#c4b796"))


func build_bridge() -> void:
	# The viaduct occupies the western part of the ocean view, leaving the crest axis clear.
	var start := Vector3(-137.0, 9.5, -108.0)
	var finish := Vector3(-43.0, 9.5, -196.0)
	var line: Vector3 = finish - start
	var axis := Basis.looking_at(line.normalized())
	# Small headlands and landing slabs anchor the bridge at both ends.
	for endpoint: Vector3 in [start, finish]:
		var banking := Vector3(-18.0, 0.0, 5.0) if endpoint == start else Vector3(0.0, 0.0, -19.0)
		cube("terrain", Vector3(endpoint.x, 2.3, endpoint.z) + banking, Vector3(28.0, 9.5, 26.0), Color("#777d6a"))
		cube("concrete", Vector3(endpoint.x, 3.3, endpoint.z), Vector3(7.0, 11.8, 9.0), Color("#8e8b7d"))
		cube("road", endpoint + banking * 0.38, Vector3(6.05, 0.61, banking.length()), Color("#595e58"),
			Basis.looking_at(banking.normalized()))
	cube("concrete", (start + finish) * 0.5, Vector3(5.55, 0.68, line.length()), Color("#9e9888"), axis)
	for sign_value: float in [-1.0, 1.0]:
		cube("rail", (start + finish) * 0.5 + axis.x * sign_value * 2.54 + Vector3.UP * 0.63,
			Vector3(0.17, 0.82, line.length()), Color("#687270"), axis)
	for index: int in range(8):
		var at: Vector3 = start + line * (index / 7.0)
		cube("concrete", Vector3(at.x, 3.05, at.z), Vector3(1.58, 12.6, 1.72), Color("#888b83"))
		cube("concrete", at - Vector3.UP * 0.78, Vector3(5.35, 0.66, 2.25), Color("#99998d"), axis)
		cube("rail", at + Vector3.UP * 2.34, Vector3(0.09, 4.6, 0.10), Color("#747c7a"))


func build_residential() -> void:
	var palette: Array[Color] = [Color("#b9a992"), Color("#aaa696"), Color("#c0b398"),
		Color("#9faaa1"), Color("#aa9b87"), Color("#bca79b")]
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 53281
	# Closest facades face toward the apartment at x = 0.
	apartment_block(Vector2(23, -3), 16.5, 10.0, 6, palette[0], seed_rng)
	apartment_block(Vector2(42, 10), 18.5, 11.5, 9, palette[3], seed_rng)
	apartment_block(Vector2(39, -21), 13.0, 10.0, 7, palette[2], seed_rng)
	apartment_block(Vector2(61, 12), 14.0, 11.0, 11, palette[4], seed_rng)
	apartment_block(Vector2(61, -15), 15.0, 12.0, 8, palette[5], seed_rng)
	cube("terrain", Vector3(-29, -0.61, -2), Vector3(35, 2.27, 15), Color("#777c70"))
	apartment_block(Vector2(-33, -1), 10.6, 10.3, 4, palette[4], seed_rng)
	apartment_block(Vector2(-48, 8.0), 11.6, 15.0, 5, palette[1], seed_rng, false)
	for index: int in range(13):
		var x: float = -68.0 + index * 12.4
		var z: float = 57.0 + seed_rng.randf_range(-5.0, 19.0)
		apartment_block(Vector2(x, z), 10.6, 10.0, seed_rng.randi_range(4, 10),
			palette[index % palette.size()], seed_rng, false)
	for index: int in range(20):
		var z: float = -33.0 + index * 8.5
		var x: float = 95.0 + seed_rng.randf_range(0, 54.0)
		var floors: int = seed_rng.randi_range(5, 15)
		cube("distant", Vector3(x, floors * 1.5, z), Vector3(8.9, floors * 3.0, 8.3), palette[index % palette.size()].darkened(0.14))


func apartment_block(site: Vector2, width: float, depth: float, floors: int, paint: Color,
		seed_rng: RandomNumberGenerator, detailed: bool = true) -> void:
	var h: float = floors * 3.12
	var x: float = site.x - depth * 0.5
	var base: float = 0.65
	cube("concrete", Vector3(site.x, base + h / 2.0, site.y), Vector3(depth, h, width), paint)
	cube("concrete", Vector3(site.x, base + h + 0.16, site.y), Vector3(depth + 0.44, 0.34, width + 0.45), paint.lightened(0.12))
	cube("concrete", Vector3(site.x + 1.6, base + h + 1.1, site.y - width * 0.25), Vector3(3.3, 2.2, 4.1), paint.darkened(0.18))
	var accents: Color = paint.darkened(0.27)
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(x - 0.145, base + h / 2.0, site.y + side * (width / 2.0 - 0.27)),
			Vector3(0.43, h, 0.62), accents)
	for floor_index: int in range(floors):
		var y: float = base + floor_index * 3.12
		cube("concrete", Vector3(x - 0.11, y + 0.66, site.y), Vector3(0.48, 0.17, width), paint.darkened(0.14))
		var bays: int = int(width / 2.60)
		for bay: int in range(bays):
			var z: float = site.y + (bay - (bays - 1) * 0.5) * 2.48
			var glass := Color("#4c6260").lerp(Color("#828274"), seed_rng.randf() * 0.75)
			if (bay + floor_index * 3) % 13 == 0:
				glass = Color("#aa9266")
			cube("window", Vector3(x - 0.033, y + 1.86, z), Vector3(0.068, 1.45, 1.91), glass)
			cube("rail", Vector3(x - 0.076, y + 1.88, z), Vector3(0.058, 1.46, 0.061), Color("#b2b1a0"))
			if detailed and (bay + floor_index) % 3 != 0:
				cube("concrete", Vector3(x - 0.50, y + 0.80, z), Vector3(1.21, 0.20, 2.25), paint.lightened(0.07))
				cube("rail", Vector3(x - 1.04, y + 1.23, z), Vector3(0.081, 0.66, 2.15), accents)
				cube("fixture", Vector3(x - 0.29, y + 1.29, z + 0.67), Vector3(0.41, 0.40, 0.63), Color("#c6c2ad"))
				cube("dark", Vector3(x - 0.51, y + 1.29, z + 0.67), Vector3(0.043, 0.25, 0.43), Color("#767d74"))
			var end_x: float = site.x + (bay - (bays - 1) * 0.5) * (depth * 0.78 / bays)
			var end_z: float = site.y - width * 0.5
			cube("window", Vector3(end_x, y + 1.82, end_z - 0.041),
				Vector3(1.08, 1.32, 0.09), glass.darkened(0.08))
			if bay % 2 == 0:
				cube("fixture", Vector3(end_x + 0.14, y + 0.99, end_z - 0.14),
					Vector3(0.52, 0.32, 0.31), paint.lightened(0.13))
		if not detailed:
			cube("concrete", Vector3(site.x, y + 0.61, site.y - width * 0.5 - 0.21),
				Vector3(depth * 0.81, 0.16, 0.40), paint.darkened(0.15))


func cube(group: String, position_world: Vector3, size: Vector3, color: Color, orientation: Basis = Basis.IDENTITY) -> void:
	if not batches.has(group):
		batches[group] = []
	batches[group].append([Transform3D(orientation.scaled_local(size), position_world), color])


func flush_batches() -> void:
	for group: String in batches:
		var records: Array = batches[group]
		var instances := make_instances(records.size(), group.capitalize())
		for index: int in range(records.size()):
			instances.set_instance_transform(index, records[index][0])
			instances.set_instance_color(index, records[index][1])
	batches.clear()


func make_instances(count: int, label: String, shape: PrimitiveMesh = null) -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.88
	var mesh: PrimitiveMesh = BoxMesh.new() if shape == null else shape
	mesh.material = material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = count
	var renderer := MultiMeshInstance3D.new()
	renderer.name = label
	renderer.multimesh = instances
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(renderer)
	return instances


func build_traffic() -> void:
	var palettes: Array[Color] = [Color("#aa7863"), Color("#536877"), Color("#b2aca0"), Color("#696e56"), Color("#9a8a69")]
	var lane_count: int = 6
	var per_lane: int = 5
	vehicle_bodies = make_instances(lane_count * per_lane, "Vehicles")
	vehicle_roofs = make_instances(lane_count * per_lane, "VehicleCabins")
	var wheel_shape := CylinderMesh.new()
	wheel_shape.top_radius = 0.35
	wheel_shape.bottom_radius = 0.35
	wheel_shape.height = 0.28
	wheel_shape.radial_segments = 10
	wheel_shape.rings = 1
	vehicle_wheels = make_instances(4 * lane_count * per_lane, "VehicleWheels", wheel_shape)
	for index: int in range(vehicle_wheels.instance_count):
		vehicle_wheels.set_instance_color(index, Color("#343736"))
	for lane: int in range(lane_count):
		var side: float = -1.0 if lane < 3 else 1.0
		var z: float = ROAD_CENTER + (2.05 + lane % 3 * 3.35) * side
		for index: int in range(per_lane):
			var speed: float = side * (13.0 + lane % 3 * 2.3 + index * 0.18)
			vehicle_origins.append(Vector4(index * 67.5 + lane * 6.0, z, speed, 4.4 + 3.3 * float((index + lane) % 7 == 0)))
			var slot: int = lane * per_lane + index
			vehicle_bodies.set_instance_color(slot, palettes[(index * 3 + lane) % palettes.size()])
			vehicle_roofs.set_instance_color(slot, Color("#4c5558"))
	update_traffic(0.0)


func update_traffic(seconds: float) -> void:
	for index: int in range(vehicle_origins.size()):
		var config: Vector4 = vehicle_origins[index]
		var x: float = fposmod(config.x + config.z * seconds, VEHICLE_LENGTH) - 155.0
		var van: bool = config.w > 5.0
		var ride_height: float = 0.85 if van else 0.58
		vehicle_bodies.set_instance_transform(index, Transform3D(
			Basis.from_scale(Vector3(config.w, ride_height, 1.78)), Vector3(x, ROAD_HEIGHT + ride_height * 0.54, config.y)))
		vehicle_roofs.set_instance_transform(index, Transform3D(
			Basis.from_scale(Vector3(config.w * 0.60, 0.46 if van else 0.33, 1.55)),
			Vector3(x + signf(config.z) * 0.18, ROAD_HEIGHT + ride_height + 0.14, config.y)))

		for axle: int in range(2):
			for side: int in range(2):
				var wheel_x: float = x + (axle * 2.0 - 1.0) * config.w * 0.30
				var wheel_z: float = config.y + (side * 2.0 - 1.0) * 0.81
				vehicle_wheels.set_instance_transform(index * 4 + axle * 2 + side, Transform3D(
					Basis(Vector3.RIGHT, PI / 2.0), Vector3(wheel_x, ROAD_HEIGHT + 0.31, wheel_z)))
