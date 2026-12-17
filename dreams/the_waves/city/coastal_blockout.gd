extends Node3D

## Exterior visible from the shared apartment. Positions are in world metres.
const ROAD_CENTER := CoastalLayout.HIGHWAY_X
const ROAD_HEIGHT := CoastalLayout.ROAD_HEIGHT
const TRAFFIC_STEP := 0.25
const BATCH_CELL_SIZE := 192.0
const TRAFFIC_PALETTE := [Color("#aa7863"), Color("#536877"), Color("#b2aca0"), Color("#696e56"), Color("#9a8a69")]
const DISTRICTS := preload("res://dreams/the_waves/city/living_districts.gd")
const CITY_SHADER := preload("res://dreams/the_waves/shaders/city_surface.gdshader")
const ASPHALT := preload("res://dreams/the_waves/assets/city_surfaces/Asphalt012_Color.jpg")
const CONCRETE := preload("res://dreams/the_waves/assets/city_surfaces/Concrete034_Color.jpg")
const CONCRETE_NORMAL := preload("res://dreams/the_waves/assets/pbr/Concrete034_NormalGL.jpg")
const CONCRETE_ROUGHNESS := preload("res://dreams/the_waves/assets/pbr/Concrete034_Roughness.jpg")
const ASPHALT_NORMAL := preload("res://dreams/the_waves/assets/pbr/Asphalt012_NormalGL.jpg")
const ASPHALT_ROUGHNESS := preload("res://dreams/the_waves/assets/pbr/Asphalt012_Roughness.jpg")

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
var rain: float
var wetness: float = 0.0
var land_footprints: Array[Rect2] = []
var street_footprints: Array[Rect2] = []
var structure_footprints: Array[Rect2] = []
var traffic_render_time: float = -1.0


func _ready() -> void:
	build_apartment_host()
	build_highway()
	build_residential()
	DISTRICTS.new().build(self)
	flush_batches()
	build_traffic()


func build_apartment_host() -> void:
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


func build_residential() -> void:
	modern_tower(Vector2(45, -13), Vector2(15, 17), 17, 0)
	modern_tower(Vector2(46, 10), Vector2(13, 15), 8, 1)
	modern_tower(Vector2(65, 39), Vector2(14, 16), 23, 2)
	modern_tower(Vector2(62, -61), Vector2(15, 16), 13, 1)
	modern_tower(Vector2(94, -7), Vector2(17, 17), 25, 0)
	modern_tower(Vector2(52, 62), Vector2(16, 18), 11, 1)
	modern_tower(Vector2(97, 61), Vector2(14, 17), 19, 2)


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


func tree_at(root_position: Vector3, size: float) -> void:
	var phase: float = fposmod(root_position.x * 0.177 + root_position.z * 0.241, TAU)
	var rotate := Basis(Vector3.UP, phase)
	var slender: float = 0.78 + 0.40 * absf(sin(phase * 2.1))
	var rise: float = 0.78 + 0.34 * absf(cos(phase * 1.6))
	cube("branches", root_position + Vector3.UP * size * 1.38 * rise,
		Vector3(0.31, 2.76 * rise, 0.30) * size, Color("#665845"))
	var lumps: Array[Vector3] = [
		Vector3(-0.87, 3.1, -0.08), Vector3(0.79, 3.52, 0.38),
		Vector3(0.18, 3.27, -0.77), Vector3(-0.15, 4.02, 0.23),
		Vector3(-1.12, 2.82, 0.58), Vector3(0.88, 3.0, -0.59),
		Vector3(-0.55, 3.69, 0.83), Vector3(0.93, 3.61, -0.16)]
	for index: int in range(lumps.size()):
		var offset: Vector3 = rotate * (lumps[index] * Vector3(slender, rise, slender)) * size
		var weight: float = 0.63 + (index % 4) * 0.13
		var shape := Vector3(2.08 * slender, 1.41 * rise, 1.90 * slender) * size * weight
		var green: Color = Color("#3c4e36").lerp(Color("#77825d"), fposmod(index * 0.19 + phase * 0.12, 1.0))
		cube("canopy", root_position + offset, shape, green, rotate)
		if index < 5 and size > 0.95:
			var start: Vector3 = root_position + Vector3.UP * size * (1.64 + 0.12 * index) * rise
			var tip: Vector3 = root_position + offset * Vector3(0.91, 0.94, 0.91)
			var delta: Vector3 = tip - start
			var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
			var width: float = size * (0.146 - index * 0.014)
			cube("branches", (start + tip) * 0.5, Vector3(width, delta.length(), width), Color("#635843"), frame)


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
	if group == "road" and orientation == Basis.IDENTITY and is_equal_approx(position_world.y + size.y * 0.5, CoastalLayout.STREET_Y):
		street_footprints.append(Rect2(Vector2(position_world.x, position_world.z) - Vector2(size.x, size.z) * 0.5,
			Vector2(size.x, size.z)))
	if not batches.has(group):
		batches[group] = []
	batches[group].append([Transform3D(orientation.scaled_local(size), position_world), color])


func flush_batches() -> void:
	for group: String in batches:
		var records: Array = batches[group]
		var shape: PrimitiveMesh = BoxMesh.new()
		if group == "canopy":
			var canopy := SphereMesh.new()
			canopy.radial_segments = 10
			canopy.rings = 5
			shape = canopy
		elif group == "branches":
			var branch := CylinderMesh.new()
			branch.top_radius = 0.32
			branch.bottom_radius = 0.5
			branch.height = 1.0
			branch.radial_segments = 6
			branch.rings = 0
			shape = branch
		shape.material = make_instance_material()
		configure_finish(group, shape)
		var cells: Dictionary[Vector2i, Array] = {}
		for record: Array in records:
			var frame: Transform3D = record[0]
			if group in ["concrete", "distant"]:
				add_structure_footprint(frame)
			var cell := Vector2i.ZERO
			if records.size() >= 128:
				cell = Vector2i((Vector2(frame.origin.x, frame.origin.z) / BATCH_CELL_SIZE).floor())
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(record)
		var casts_shadow: bool = group in ["concrete", "roof", "canopy"]
		for cell: Vector2i in cells:
			var visible_batch: Array = cells[cell]
			var label: String = group.capitalize()
			if cells.size() > 1:
				label += "_%d_%d" % [cell.x, cell.y]
			# The canopy shader distorts its mesh beyond the unshaded sphere.
			var margin: float = 2.0 if group == "canopy" else 0.0
			var instances := make_instances(visible_batch.size(), label, shape, casts_shadow, margin)
			for index: int in range(visible_batch.size()):
				instances.set_instance_transform(index, visible_batch[index][0])
				instances.set_instance_color(index, visible_batch[index][1])
	batches.clear()


func configure_finish(group: String, shape: PrimitiveMesh) -> void:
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
	shape.material = material


func make_city_material(finish: int, texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CITY_SHADER
	material.set_shader_parameter("finish", finish)
	material.set_shader_parameter("albedo_map", texture)
	if finish < 2:
		material.set_shader_parameter("relief_map", ASPHALT_NORMAL if finish == 1 else CONCRETE_NORMAL)
		material.set_shader_parameter("roughness_map", ASPHALT_ROUGHNESS if finish == 1 else CONCRETE_ROUGHNESS)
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
	asphalt.set_shader_parameter("wetness", maxf(wetness, rain * 0.92))
	canopy_material.set_shader_parameter("wetness", rain)


func make_instance_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.88
	return material


func make_instances(count: int, label: String, shape: PrimitiveMesh = null,
		casts_shadow := false, cull_margin := 0.0) -> MultiMesh:
	var mesh: PrimitiveMesh = shape
	if mesh == null:
		mesh = BoxMesh.new()
	if mesh.material == null:
		mesh.material = make_instance_material()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = count
	var renderer := MultiMeshInstance3D.new()
	renderer.name = label
	renderer.multimesh = instances
	renderer.extra_cull_margin = cull_margin
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(renderer)
	return instances


func build_traffic() -> void:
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
			vehicle_bodies.set_instance_color(slot, TRAFFIC_PALETTE[(index * 3 + lane) % TRAFFIC_PALETTE.size()])
			vehicle_roofs.set_instance_color(slot, Color("#4c5558"))
	reset_traffic()
	update_traffic(0.0)


func configure_water(state: OceanState) -> void:
	traffic_state = state
	state.event_changed.connect(on_event_changed)


func building_footprints() -> Array[Rect2]:
	return structure_footprints


func add_structure_footprint(frame: Transform3D) -> void:
	var dimensions: Vector3 = frame.basis.get_scale().abs()
	if dimensions.x < 4.0 or dimensions.z < 4.0 or dimensions.y < 5.0:
		return
	var center := Vector2(frame.origin.x, frame.origin.z)
	var extent := Vector2(dimensions.x, dimensions.z)
	structure_footprints.append(Rect2(center - extent * 0.5, extent))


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
		vehicle_bodies.set_instance_color(slot, TRAFFIC_PALETTE[(index * 3 + index / maxi(1, vehicles_per_lane)) % TRAFFIC_PALETTE.size()])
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
