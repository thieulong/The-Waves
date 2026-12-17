extends MeshInstance3D

@export var state: OceanState

const SECTORS := 256
const RINGS := 310
const BERTH_DIVISIONS := 8

var berth_refinement := false

var water_material: ShaderMaterial


func _ready() -> void:
	water_material = material_override
	mesh = build_radial_mesh(SECTORS, RINGS)
	water_material.set_shader_parameter("directions", state.directions)
	water_material.set_shader_parameter("wave_numbers", state.wave_numbers)
	water_material.set_shader_parameter("frequencies", state.frequencies)
	water_material.set_shader_parameter("amplitudes", state.amplitudes)
	water_material.set_shader_parameter("steepness", state.steepness)
	water_material.set_shader_parameter("phases", OceanState.PHASES)
	water_material.set_shader_parameter("detail_fade_start", OceanState.DETAIL_FADE_START)
	water_material.set_shader_parameter("detail_fade_end", OceanState.DETAIL_FADE_END)
	water_material.set_shader_parameter("offshore_wavelengths", OceanState.OFFSHORE_WAVELENGTHS)
	water_material.set_shader_parameter("offshore_amplitudes", OceanState.OFFSHORE_AMPLITUDES)
	water_material.set_shader_parameter("offshore_headings", PackedVector2Array(OceanState.OFFSHORE_HEADINGS))
	state.time_changed.connect(sync_time)
	state.settings_changed.connect(sync_state)
	state.event_changed.connect(sync_event)
	sync_time()
	sync_state()
	sync_event()


func sync_time() -> void:
	water_material.set_shader_parameter("sim_time", state.sim_time)


func sync_state() -> void:
	water_material.set_shader_parameter("sea_level", state.sea_level)
	water_material.set_shader_parameter("swell", state.swell)
	water_material.set_shader_parameter("sheltered_swell", state.sheltered_swell)
	water_material.set_shader_parameter("clarity", state.clarity)
	water_material.set_shader_parameter("wind", state.wind)
	water_material.set_shader_parameter("cloud_coverage", state.cloud)


func sync_event() -> void:
	var event: TsunamiEvent = state.tsunami
	water_material.set_shader_parameter("tsunami_active", event.active)
	water_material.set_shader_parameter("river_profile", event.river_profile)
	water_material.set_shader_parameter("tsunami_direction", event.direction())
	water_material.set_shader_parameter("tsunami_shape", event.shape_parameters())
	water_material.set_shader_parameter("tsunami_timing", event.timing_parameters())
	water_material.set_shader_parameter("tsunami_recession", event.recession_duration)
	water_material.set_shader_parameter("tsunami_birth_seconds", TsunamiEvent.BIRTH_SECONDS)


func set_quality(tier: int) -> void:
	water_material.set_shader_parameter("quality", tier)


## A single indexed disk with 0.72 m near rings and progressively wider rings
## outside 43 m. Adjacent tiers use the same vertices and cannot form T-junctions.
func build_radial_mesh(sectors: int, rings: int) -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.ZERO])
	var indices := PackedInt32Array()
	var radii: float = 0.0
	for ring: int in range(rings):
		var cap: float = 18.0 if radii < 2800.0 else 38.0
		radii += minf(0.72 * pow(1.092, maxi(ring - 59, 0)), cap)
		for sector: int in range(sectors):
			var radial := Vector2.from_angle(TAU * float(sector) / sectors) * radii
			vertices.append(Vector3(radial.x, 0.0, radial.y))
	var fine: Dictionary[int, bool] = {}
	var boundaries: Dictionary[int, int] = {}
	if berth_refinement:
		mark_berth_cells(vertices, sectors, rings, fine, boundaries)
	for ring: int in range(rings):
		for sector: int in range(sectors):
			var cell: int = ring * sectors + sector
			var current: int = 1 + cell
			var next: int = 1 + ring * sectors + (sector + 1) % sectors
			if ring == 0:
				indices.append_array([0, current, next])
				continue
			var quad := PackedInt32Array([current - sectors, current, next, next - sectors])
			if fine.has(cell):
				refine_quad(vertices, indices, quad)
			elif boundaries.has(cell):
				connect_quad(vertices, indices, quad, boundaries[cell])
			else:
				indices.append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface.custom_aabb = AABB(Vector3(-radii, -5.0, -radii), Vector3(radii * 2.0, 62.0, radii * 2.0))
	return surface



func mark_berth_cells(vertices: PackedVector3Array, sectors: int, rings: int,
		fine: Dictionary[int, bool], boundaries: Dictionary[int, int]) -> void:
	var berth: Vector2 = CoastalLayout.SHIP_CENTER
	var limit := Rect2(berth - Vector2(52, 69), Vector2(104, 138))
	for ring: int in range(1, rings - 1):
		var distance: float = vertices[1 + ring * sectors].x
		if absf(distance - berth.length()) > 105.0:
			continue
		for sector: int in range(sectors):
			var cell: int = ring * sectors + sector
			var outer: Vector3 = vertices[1 + cell]
			if not limit.has_point(Vector2(outer.x, outer.z)):
				continue
			fine[cell] = true
			var adjacent := [
				ring * sectors + posmod(sector - 1, sectors),
				cell + sectors,
				ring * sectors + posmod(sector + 1, sectors),
				cell - sectors,
			]
			for edge: int in range(4):
				var neighbour: int = adjacent[edge]
				boundaries[neighbour] = boundaries.get(neighbour, 0) | (1 << ((edge + 2) % 4))


func refine_quad(vertices: PackedVector3Array, indices: PackedInt32Array, corners: PackedInt32Array) -> void:
	var first: int = vertices.size()
	var stride: int = BERTH_DIVISIONS + 1
	for row: int in range(stride):
		var v: float = float(row) / BERTH_DIVISIONS
		var start: Vector3 = vertices[corners[0]].lerp(vertices[corners[3]], v)
		var finish: Vector3 = vertices[corners[1]].lerp(vertices[corners[2]], v)
		for column: int in range(stride):
			vertices.append(start.lerp(finish, float(column) / BERTH_DIVISIONS))
	for row: int in range(BERTH_DIVISIONS):
		for column: int in range(BERTH_DIVISIONS):
			var a: int = first + row * stride + column
			var b: int = a + 1
			indices.append_array([a, b, b + stride, a, b + stride, a + stride])


func connect_quad(vertices: PackedVector3Array, indices: PackedInt32Array,
		corners: PackedInt32Array, flags: int) -> void:
	var center: int = vertices.size()
	var middle := Vector3.ZERO
	for corner: int in corners:
		middle += vertices[corner] * 0.25
	vertices.append(middle)
	for edge: int in range(4):
		var start: int = corners[edge]
		var finish: int = corners[(edge + 1) % 4]
		var previous: int = start
		if flags & (1 << edge):
			for part: int in range(1, BERTH_DIVISIONS):
				var next: int = vertices.size()
				vertices.append(vertices[start].lerp(vertices[finish], float(part) / BERTH_DIVISIONS))
				indices.append_array([center, previous, next])
				previous = next
		indices.append_array([center, previous, finish])
