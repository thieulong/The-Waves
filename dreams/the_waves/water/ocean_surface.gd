extends MeshInstance3D

@export var state: OceanState

const SECTORS := 256
const RINGS := 310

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
	water_material.set_shader_parameter("clarity", state.clarity)
	water_material.set_shader_parameter("wind", state.wind)
	water_material.set_shader_parameter("cloud_coverage", state.cloud)


func sync_event() -> void:
	var event: TsunamiEvent = state.tsunami
	water_material.set_shader_parameter("tsunami_active", event.active)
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
		for sector: int in range(sectors):
			var current: int = 1 + ring * sectors + sector
			var next: int = 1 + ring * sectors + (sector + 1) % sectors
			if ring == 0:
				indices.append_array([0, current, next])
			else:
				indices.append_array([current - sectors, current, next,
					current - sectors, next, next - sectors])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface.custom_aabb = AABB(Vector3(-radii, -5.0, -radii), Vector3(radii * 2.0, 62.0, radii * 2.0))
	return surface
