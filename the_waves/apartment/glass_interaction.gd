extends Node3D

const SAMPLE_COUNT := 13
const DRY_MARK := ApartmentLayout.FLOOR - 0.25
const DROPLETS := preload("res://the_waves/water/impact_droplets.gd")

var state: OceanState
var panes: Array[MeshInstance3D] = []
var wet_marks: Array[PackedFloat32Array] = []
var last_time: float = 0.0
var impact_strength: float = 0.0
var exterior_coverage: float = 0.0
var peak_wet_mark: float = DRY_MARK
var sample_values: Array[PackedVector3Array] = []
var spray: Array[MultiMeshInstance3D] = []
var last_reduced_motion: float = -1.0


func configure(ocean_state: OceanState, windows: Array[MeshInstance3D]) -> void:
	state = ocean_state
	panes = windows
	for pane: MeshInstance3D in panes:
		var marks := PackedFloat32Array()
		marks.resize(SAMPLE_COUNT)
		marks.fill(DRY_MARK)
		wet_marks.append(marks)
		var values := PackedVector3Array()
		values.resize(SAMPLE_COUNT)
		sample_values.append(values)
		var emitter := DROPLETS.new()
		pane.get_parent().add_child(emitter)
		emitter.position.z = 0.24
		emitter.initialize(Vector2(5.4, 0.24), 0.89, 2.25, 290.0 + spray.size() * 67.0, 0.43)
		spray.append(emitter)
	state.time_changed.connect(update_windows)
	state.settings_changed.connect(update_windows)
	state.event_changed.connect(on_event_changed)
	update_windows()


func on_event_changed() -> void:
	if not state.tsunami.active:
		for index: int in range(wet_marks.size()):
			wet_marks[index].fill(DRY_MARK)
		last_time = state.sim_time
		update_windows()


func update_windows() -> void:
	var delta: float = maxf(state.sim_time - last_time, 0.0)
	last_time = state.sim_time
	impact_strength = 0.0
	exterior_coverage = 0.0
	peak_wet_mark = DRY_MARK
	for index: int in range(panes.size()):
		var pane: MeshInstance3D = panes[index]
		var wall: Node3D = pane.get_parent()
		var side: Vector3 = wall.global_basis.x
		var outward: Vector3 = wall.global_basis.z
		var material: ShaderMaterial = pane.material_override
		var samples: PackedVector3Array = sample_values[index]
		var marks: PackedFloat32Array = wet_marks[index]
		var wall_force: float = 0.0
		for point_index: int in range(SAMPLE_COUNT):
			var across: float = lerpf(-ApartmentLayout.HALF_WIDTH, ApartmentLayout.HALF_WIDTH,
				float(point_index) / (SAMPLE_COUNT - 1))
			var point: Vector3 = wall.global_position + side * across + outward * 0.07
			var water: Vector4 = state.surface_and_velocity_at(Vector2(point.x, point.z), state.sim_time)
			samples[point_index] = Vector3(water.x, water.w, Vector2(water.y, water.z).length())
			var previous: float = maxf(DRY_MARK, marks[point_index] - delta * 0.155)
			var contacted_height: float = clampf(water.x, DRY_MARK,
				ApartmentLayout.FLOOR + ApartmentLayout.WINDOW_TOP)
			marks[point_index] = maxf(previous, contacted_height)
			peak_wet_mark = maxf(peak_wet_mark, marks[point_index])
			var submerged: float = coverage_for_height(water.x)
			exterior_coverage += submerged
			if submerged > 0.01 and submerged < 0.99:
				wall_force = maxf(wall_force, smoothstep(0.25, 2.8, water.w))
		impact_strength = maxf(impact_strength, wall_force)
		var center_height: float = samples[SAMPLE_COUNT / 2].x
		spray[index].position.y = clampf(center_height - ApartmentLayout.FLOOR - 0.10, -0.7, 2.82)
		spray[index].update_impact(state.sim_time, wall_force)
		sample_values[index] = samples
		wet_marks[index] = marks
		var flow: Vector2 = state.horizontal_flow_at(Vector2(wall.global_position.x, wall.global_position.z), state.sim_time)
		var travel: Vector2 = state.tsunami.direction() if flow.length_squared() < 0.04 else flow.normalized()
		material.set_shader_parameter("samples", samples)
		material.set_shader_parameter("wet_marks", marks)
		material.set_shader_parameter("sim_time", state.sim_time)
		material.set_shader_parameter("visual_flow", 2.2 * Vector2(side.x, side.z).dot(travel))
		material.set_shader_parameter("flow_speed", flow.length())
		material.set_shader_parameter("wall_impact", wall_force)
		material.set_shader_parameter("window_floor", ApartmentLayout.FLOOR + ApartmentLayout.WINDOW_SILL)
	sync_reduced_motion()
	exterior_coverage /= maxf(1.0, float(panes.size() * SAMPLE_COUNT))


func _process(_delta: float) -> void:
	sync_reduced_motion()


func sync_reduced_motion() -> void:
	var reduced: float = 0.0
	var host: Node = get_parent()
	if host != null:
		if host.get("weather") != null and bool(host.weather.get("reduced_motion")):
			reduced = 1.0
		elif host.get("observer") != null and bool(host.observer.get("reduce_camera_motion")):
			reduced = 1.0
	if is_equal_approx(reduced, last_reduced_motion):
		return
	last_reduced_motion = reduced
	for pane: MeshInstance3D in panes:
		pane.material_override.set_shader_parameter("reduced_motion", reduced)


func set_quality(tier: int) -> void:
	for pane: MeshInstance3D in panes:
		pane.material_override.set_shader_parameter("quality", tier)
	for emitter: MultiMeshInstance3D in spray:
		emitter.set_quality(tier)


func coverage_for_height(elevation: float) -> float:
	var sill: float = ApartmentLayout.FLOOR + ApartmentLayout.WINDOW_SILL
	return clampf((elevation - sill) / (ApartmentLayout.WINDOW_TOP - ApartmentLayout.WINDOW_SILL), 0.0, 1.0)
