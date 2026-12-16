extends Node3D

## Exterior visible from the shared apartment. Positions are in world metres.
const COAST := 3.55
const ROAD_CENTER := CoastalLayout.HIGHWAY_X
const ROAD_HEIGHT := CoastalLayout.ROAD_HEIGHT
const TRAFFIC_STEP := 0.25
const DISTRICTS := preload("res://dreams/the_waves/city/living_districts.gd")
const CITY_SHADER := preload("res://dreams/the_waves/shaders/city_surface.gdshader")
const ASPHALT := preload("res://dreams/the_waves/assets/city_surfaces/Asphalt012_Color.jpg")
const CONCRETE := preload("res://dreams/the_waves/assets/city_surfaces/Concrete034_Color.jpg")

@export_range(0, 12, 1) var vehicles_per_lane: int = 5

var batches: Dictionary[String, Array] = {}
var vehicle_bodies: MultiMesh
var vehicle_roofs: MultiMesh
var vehicle_wheels: MultiMesh
var vehicle_origins: Array[Vector4] = []
var vehicle_stops := PackedFloat32Array()
var vehicle_removed := PackedByteArray()
var traffic_sample_time: float = 0.0
var flood_latched: bool = false
var visible_vehicle_count: int = 0
var traffic_state: OceanState
var asphalt: ShaderMaterial
var canopy_material: ShaderMaterial
var wetness: float = 0.0
var land_footprints: Array[Rect2] = []
var traffic_render_time: float = -1.0


func _ready() -> void:
	build_shore()
	build_highway()
	build_bridge()
	build_residential()
	build_ocean_layers()
	DISTRICTS.new().build(self)
	flush_batches()
	build_traffic()


func build_shore() -> void:
	cube("terrain", Vector3(45, -0.45, 239), Vector3(230, 3.4, 470.9), Color("#777970"))
	cube("seawall", Vector3(18, -0.23, COAST), Vector3(178, 3.20, 0.80), Color("#777771"))
	cube("promenade", Vector3(12, 0.63, 6.0), Vector3(159, 0.45, 4.8), Color("#9c9685"))
	cube("terrain", Vector3(56, -0.43, -4.0), Vector3(93, 3.25, 24.5), Color("#8c8c7e"))
	var floor_y: float = ApartmentLayout.FLOOR
	cube("concrete", Vector3(0, (floor_y - 0.26) * 0.5, 0),
		Vector3(6.08, floor_y - 0.26, 6.08), Color("#aaa398"))
	for level: int in range(ApartmentLayout.LEVEL - 1):
		var y: float = 1.83 + level * (floor_y / (ApartmentLayout.LEVEL - 1))
		for side: float in [-1.0, 1.0]:
			cube("window", Vector3(3.06, y, 1.32 * side), Vector3(0.05, 1.43, 1.55), Color("#465556"))
			cube("window", Vector3(1.32 * side, y, -3.06), Vector3(1.55, 1.43, 0.05), Color("#4a5754"))
			cube("concrete", Vector3(1.32 * side, y - 0.79, -3.24), Vector3(2.0, 0.16, 0.6), Color("#b0a391"))
	cube("concrete", Vector3(0, floor_y - 0.26, 0), Vector3(6.32, 0.27, 6.31), Color("#b2a897"))
	cube("concrete", Vector3(0, floor_y + ApartmentLayout.HEIGHT + 0.18, 0),
		Vector3(6.36, 0.20, 6.35), Color("#a19a8b"))
	for index: int in range(18):
		var x: float = -36.0 + index * 5.3
		cube("rail", Vector3(x, 1.22, 4.25), Vector3(0.085, 0.78, 0.085), Color("#626b63"))
	cube("rail", Vector3(9, 1.54, 4.25), Vector3(90, 0.07, 0.09), Color("#73796c"))


func build_highway() -> void:
	var start: float = CoastalLayout.HIGHWAY_START
	var length: float = CoastalLayout.HIGHWAY_LENGTH
	var middle: float = start + length * 0.5
	cube("road", Vector3(ROAD_CENTER, ROAD_HEIGHT - 0.20, middle),
		Vector3(CoastalLayout.HIGHWAY_WIDTH, 0.40, length), Color("#3b4243"))
	for lateral: float in [-11.0, 0.0, 11.0]:
		cube("concrete", Vector3(ROAD_CENTER + lateral, ROAD_HEIGHT + 0.38, middle),
			Vector3(0.45, 0.76, length), Color("#a49e92"))
	for lateral: float in [-10.4, -0.72, 0.72, 10.4]:
		cube("marking", Vector3(ROAD_CENTER + lateral, ROAD_HEIGHT + 0.018, middle),
			Vector3(0.12, 0.019, length - 0.4), Color("#ded9be"))
	for lane: int in [-2, -1, 1, 2]:
		for step: int in range(int(length / 9.25)):
			cube("marking", Vector3(ROAD_CENTER + lane * 3.45, ROAD_HEIGHT + 0.019, start + 3.0 + step * 9.25),
				Vector3(0.13, 0.019, 3.5), Color("#c7c7b5"))
	for index: int in range(int(length / 19.0)):
		var z: float = start + 6.0 + index * 19.0
		for side: float in [-1.0, 1.0]:
			var x: float = ROAD_CENTER + side * 10.85
			cube("rail", Vector3(x, ROAD_HEIGHT + 3.15, z), Vector3(0.12, 6.3, 0.12), Color("#646b66"))
			cube("rail", Vector3(x - side * 0.8, ROAD_HEIGHT + 6.3, z), Vector3(1.6, 0.07, 0.10), Color("#646b66"))
			cube("fixture", Vector3(x - side * 1.58, ROAD_HEIGHT + 6.25, z), Vector3(0.33, 0.12, 0.29), Color("#c4b796"))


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
	modern_tower(Vector2(43, -14), Vector2(15, 17), 17, 0)
	modern_tower(Vector2(45, 10), Vector2(13, 18), 8, 1)
	modern_tower(Vector2(64, 35), Vector2(16, 19), 23, 2)
	modern_tower(Vector2(72, -27), Vector2(17, 20), 13, 1)
	modern_tower(Vector2(89, -5), Vector2(17, 17), 25, 0)
	modern_tower(Vector2(55, 65), Vector2(16, 18), 11, 1)
	modern_tower(Vector2(82, 85), Vector2(14, 17), 19, 2)
	for site: Vector2 in [Vector2(-19, 71), Vector2(-16, 131), Vector2(48, 192), Vector2(-8, 227)]:
		var height: float = 18.0 + fposmod(site.y, 20.0)
		cube("distant", Vector3(site.x, height * 0.5 + 1.0, site.y), Vector3(18.0, height, 20.0), Color("#949b93"))


func modern_tower(site: Vector2, size: Vector2, floors: int, kind: int) -> void:
	var light: Color = [Color("#d9d9d0"), Color("#d0d0c8"), Color("#d3d8d4")][kind]
	var reveal: Color = [Color("#a9afa8"), Color("#a6a69a"), Color("#929d9a")][kind]
	var base := 0.9
	var floor_height := 3.06
	var h: float = floors * floor_height
	var front: float = site.x - size.x * 0.5
	cube("concrete", Vector3(site.x + 0.32, base + h * 0.49, site.y),
		Vector3(size.x - 0.64, h * 0.98, size.y - 0.5), light)
	var wing_x: float = site.x + (0.18 if kind == 1 else 0.34) * size.x
	var wing_z: float = site.y + (0.26 if kind != 2 else -0.28) * size.y
	var wing_h: float = h + (1.9 if kind == 0 else -7.1)
	cube("concrete", Vector3(wing_x, base + wing_h * 0.5, wing_z),
		Vector3(size.x * 0.52, wing_h, size.y * 0.59), light.darkened(0.065))
	cube("concrete", Vector3(site.x, base + h, site.y), Vector3(size.x + 0.58, 0.42, size.y + 0.2), light)
	cube("concrete", Vector3(site.x + 1.25, base + h + 1.1, site.y - size.y * 0.11),
		Vector3(4.4, 2.2, 3.9), reveal)
	cube("concrete", Vector3(site.x, base + 1.46, site.y), Vector3(size.x + 1.2, 2.9, size.y + 0.65), reveal)
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(front - 0.38, base + h * 0.5, site.y + side * (size.y * 0.5 - 0.26)),
			Vector3(0.80, h, 0.67), light)
	for floor_index: int in range(1, floors):
		var y: float = base + floor_index * floor_height
		cube("concrete", Vector3(front - 0.20, y, site.y), Vector3(1.65, 0.165, size.y), light)
		for bay: int in range(5):
			var z: float = site.y + (bay - 2) * size.y / 5.25
			var window_color: Color = Color("#526566").lerp(Color("#899794"), (bay * 7 + floor_index * 3) % 11 / 14.0)
			if (bay + floor_index * 3) % 19 == 0:
				window_color = Color("#a39470")
			cube("window", Vector3(front + 0.285, y + 1.46, z), Vector3(0.08, 2.21, size.y / 6.95), window_color)
			cube("rail", Vector3(front + 0.209, y + 1.48, z), Vector3(0.054, 2.21, 0.044), reveal)
			if (bay + kind + floor_index / 3) % 3 != 0:
				cube("balcony_glass", Vector3(front - 0.94, y + 0.58, z),
					Vector3(0.047, 0.69, size.y / 6.35), Color("#819e9e"))
				cube("rail", Vector3(front - 0.94, y + 0.96, z),
					Vector3(0.07, 0.063, size.y / 6.30), Color("#525f5d"))
			if kind != 0 and (bay + floor_index) % 7 == 0:
				cube("fixture", Vector3(front - 0.1, y + 0.29, z + 0.63),
					Vector3(0.43, 0.30, 0.58), light.darkened(0.14))
		for bay: int in range(4):
			var x: float = site.x + (bay - 1.5) * size.x / 4.6
			for side: float in [-1.0, 1.0]:
				cube("window", Vector3(x, y + 1.55, site.y + side * (size.y * 0.5 - 0.18)),
					Vector3(size.x / 6.5, 1.92, 0.095), Color("#647b7b").lightened(((bay + floor_index) % 5) * 0.037))


func build_ocean_layers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 68219
	var west := Color("#6f7566")
	cube("terrain", Vector3(-49, -1.00, -30), Vector3(65, 3.8, 78), west)
	cube("seawall", Vector3(-49, 0.12, -69), Vector3(65, 2.9, 1.05), Color("#858274"))
	cube("terrain", Vector3(112, -1.40, -76), Vector3(133, 4.7, 147), Color("#777e70"))
	cube("promenade", Vector3(-43, 0.94, -25), Vector3(59, 0.12, 7.5), Color("#aca28b"))
	for index: int in range(6):
		var x: float = -22.0 - index * 9.0
		var z: float = -17.0 - float(index % 3) * 13.0
		apartment_block(Vector2(x, z), 7.2 + rng.randf_range(0.0, 3.0), 8.6,
			rng.randi_range(2, 5), Color("#b9aa92").lerp(Color("#949f92"), rng.randf()), rng, true)
		tree_at(Vector3(x + 2.5, 0.95, -23.0 + (index % 3) * 3.4), 0.8 + rng.randf() * 0.55)
		tree_at(Vector3(x, 0.95, -53.0 + (index % 2) * 2.7), 0.75 + rng.randf() * 0.44)
	for index: int in range(7):
		var x: float = 45.0 + index * 14.0
		var z: float = -58.0 - (index % 3) * 19.0
		apartment_block(Vector2(x, z), 11.5, 12.5, rng.randi_range(3, 8),
			Color("#bdb1a0").lerp(Color("#94a3a0"), rng.randf()), rng, false)
	var skyline: Vector2 = CoastalLayout.SKYLINE_CENTER
	cube("terrain", Vector3(skyline.x + 36.0, -2.0, skyline.y), Vector3(192, 5.1, 110), Color("#767e77"))
	cube("terrain", Vector3(-174.0, -1.4, -269), Vector3(112.0, 5.0, 97.0), Color("#6f786d"))


func tree_at(root_position: Vector3, size: float) -> void:
	cube("rail", root_position + Vector3.UP * size * 1.38,
		Vector3(0.19, 2.76, 0.18) * size, Color("#665845"))
	# Cluster lobes at two scales, with deterministically varied orientation and spread.
	var phase: float = fposmod(root_position.x * 0.177 + root_position.z * 0.241, TAU)
	var rotate := Basis(Vector3.UP, phase)
	var lumps: Array[Vector3] = [
		Vector3(-0.87, 3.1, -0.08), Vector3(0.79, 3.52, 0.38),
		Vector3(0.18, 3.27, -0.77), Vector3(-0.15, 4.02, 0.23),
		Vector3(-0.95, 2.82, 0.58), Vector3(0.74, 3.0, -0.59)]
	for index: int in range(lumps.size()):
		var offset: Vector3 = lumps[index]
		var weight: float = 0.76 + (index % 4) * 0.11
		cube("canopy", root_position + rotate * offset * size,
			Vector3(2.09, 1.95, 2.06) * size * weight,
			Color("#4b5939").lerp(Color("#778061"), (index * 0.19 + phase * 0.12) - floorf(index * 0.19 + phase * 0.12)), rotate)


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
	if group == "terrain":
		land_footprints.append(Rect2(Vector2(position_world.x, position_world.z) - Vector2(size.x, size.z) * 0.5,
			Vector2(size.x, size.z)))
	if not batches.has(group):
		batches[group] = []
	batches[group].append([Transform3D(orientation.scaled_local(size), position_world), color])


func flush_batches() -> void:
	for group: String in batches:
		var records: Array = batches[group]
		var shape: PrimitiveMesh
		if group == "canopy":
			var canopy := SphereMesh.new()
			canopy.radial_segments = 10
			canopy.rings = 5
			shape = canopy
		var instances := make_instances(records.size(), group.capitalize(), shape)
		configure_finish(group, instances)
		for index: int in range(records.size()):
			instances.set_instance_transform(index, records[index][0])
			instances.set_instance_color(index, records[index][1])
	batches.clear()


func configure_finish(group: String, instances: MultiMesh) -> void:
	var finish: int
	var material: ShaderMaterial
	match group:
		"road":
			finish = 1
			if asphalt == null:
				asphalt = make_city_material(finish, ASPHALT)
			material = asphalt
		"window", "balcony_glass":
			finish = 2
		"canopy":
			finish = 3
			if canopy_material == null:
				canopy_material = make_city_material(finish, CONCRETE)
			material = canopy_material
		"signage":
			finish = 4
		"concrete", "distant", "promenade", "terrain", "seawall", "roof", "awning":
			finish = 0
		_:
			return
	if material == null:
		material = make_city_material(finish, CONCRETE)
	instances.mesh.material = material
	if group in ["concrete", "roof", "canopy"]:
		get_node(group.capitalize()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func make_city_material(finish: int, texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CITY_SHADER
	material.set_shader_parameter("finish", finish)
	material.set_shader_parameter("albedo_map", texture)
	return material


func update_city_surfaces(seconds: float) -> void:
	canopy_material.set_shader_parameter("simulation_time", seconds)
	if traffic_state == null or not traffic_state.tsunami.active or not flood_latched:
		wetness = 0.0
	else:
		var platform_xz := Vector2(ROAD_CENTER, 40.0)
		var height: float = traffic_state.elevation_at(platform_xz, seconds)
		var age_after_arrival: float = maxf(0.0, -traffic_state.tsunami.signed_distance(platform_xz, seconds)
			/ traffic_state.tsunami.speed)
		var residual: float = 1.0 - smoothstep(traffic_state.tsunami.surge_duration + 100.0,
			traffic_state.tsunami.surge_duration + traffic_state.tsunami.recession_duration + 80.0, age_after_arrival)
		wetness = maxf(smoothstep(ROAD_HEIGHT - 0.2, ROAD_HEIGHT + 0.6, height), residual * 0.84)
	asphalt.set_shader_parameter("wetness", wetness)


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
	var per_lane: int = vehicles_per_lane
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
		var x: float = ROAD_CENTER + (2.05 + lane % 3 * 3.35) * side
		for index: int in range(per_lane):
			var speed: float = side * (13.0 + lane % 3 * 2.3 + index * 0.18)
			vehicle_origins.append(Vector4(fposmod(index * CoastalLayout.HIGHWAY_LENGTH / maxf(1.0, per_lane) + lane * 11.0, CoastalLayout.HIGHWAY_LENGTH), x, speed, 4.4 + 3.3 * float((index + lane) % 7 == 0)))
			var slot: int = lane * per_lane + index
			vehicle_bodies.set_instance_color(slot, palettes[(index * 3 + lane) % palettes.size()])
			vehicle_roofs.set_instance_color(slot, Color("#4c5558"))
	reset_traffic()
	update_traffic(0.0)


func configure_water(state: OceanState) -> void:
	traffic_state = state
	state.event_changed.connect(on_event_changed)


func on_event_changed() -> void:
	if not traffic_state.tsunami.active:
		reset_traffic()
		update_traffic(traffic_state.sim_time)


func reset_traffic() -> void:
	vehicle_stops.resize(vehicle_origins.size())
	vehicle_stops.fill(-1.0)
	vehicle_removed.resize(vehicle_origins.size())
	vehicle_removed.fill(0)
	visible_vehicle_count = vehicle_origins.size()
	traffic_sample_time = 0.0
	traffic_render_time = -1.0
	flood_latched = false


func vehicle_z(config: Vector4, seconds: float) -> float:
	return CoastalLayout.HIGHWAY_START + fposmod(config.x + config.z * seconds, CoastalLayout.HIGHWAY_LENGTH)


func accumulate_inundation(seconds: float) -> void:
	if traffic_state == null or not traffic_state.tsunami.active:
		return
	if seconds < traffic_sample_time - TRAFFIC_STEP:
		reset_traffic()
	traffic_sample_time = maxf(traffic_sample_time, traffic_state.tsunami.start_time)
	while traffic_sample_time + TRAFFIC_STEP <= seconds and visible_vehicle_count > 0:
		traffic_sample_time += TRAFFIC_STEP
		for index: int in range(vehicle_origins.size()):
			if vehicle_removed[index] != 0:
				continue
			var config: Vector4 = vehicle_origins[index]
			var parked: bool = vehicle_stops[index] >= 0.0
			var at_z: float = vehicle_z(config, vehicle_stops[index] if parked else traffic_sample_time)
			var depth: float = traffic_state.elevation_at(Vector2(config.y, at_z), traffic_sample_time) - ROAD_HEIGHT
			if depth > 0.22:
				flood_latched = true
				if not parked:
					vehicle_stops[index] = traffic_sample_time
			if depth > (1.90 if config.w > 5.0 else 1.44):
				vehicle_removed[index] = 1
				visible_vehicle_count -= 1


func update_traffic(seconds: float) -> void:
	if seconds == traffic_render_time:
		return
	accumulate_inundation(seconds)
	traffic_render_time = seconds
	update_city_surfaces(seconds)
	if visible_vehicle_count == 0:
		vehicle_bodies.visible_instance_count = 0
		vehicle_roofs.visible_instance_count = 0
		vehicle_wheels.visible_instance_count = 0
		return
	var palettes: Array[Color] = [Color("#aa7863"), Color("#536877"), Color("#b2aca0"), Color("#696e56"), Color("#9a8a69")]
	var slot: int = 0
	for index: int in range(vehicle_origins.size()):
		if vehicle_removed[index] != 0:
			continue
		var config: Vector4 = vehicle_origins[index]
		var z: float = vehicle_z(config, vehicle_stops[index] if vehicle_stops[index] >= 0.0 else seconds)
		var van: bool = config.w > 5.0
		var ride_height: float = 0.85 if van else 0.58
		vehicle_bodies.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(1.78, ride_height, config.w)),
			Vector3(config.y, ROAD_HEIGHT + ride_height * 0.54, z)))
		vehicle_bodies.set_instance_color(slot, palettes[(index * 3 + index / maxi(1, vehicles_per_lane)) % palettes.size()])
		vehicle_roofs.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(1.55, 0.46 if van else 0.33, config.w * 0.60)),
			Vector3(config.y, ROAD_HEIGHT + ride_height + 0.14, z + signf(config.z) * 0.18)))
		for axle: int in range(2):
			for side: int in range(2):
				var wheel_x: float = config.y + (side * 2.0 - 1.0) * 0.81
				var wheel_z: float = z + (axle * 2.0 - 1.0) * config.w * 0.30
				vehicle_wheels.set_instance_transform(slot * 4 + axle * 2 + side, Transform3D(
					Basis(Vector3.FORWARD, PI / 2.0), Vector3(wheel_x, ROAD_HEIGHT + 0.31, wheel_z)))
		slot += 1
	vehicle_bodies.visible_instance_count = slot
	vehicle_roofs.visible_instance_count = slot
	vehicle_wheels.visible_instance_count = 4 * slot
