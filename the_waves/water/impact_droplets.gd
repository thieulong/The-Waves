extends MultiMeshInstance3D

const SHADER := preload("res://the_waves/shaders/impact_droplets.gdshader")
const PARTICLE_BUDGET := [84, 260, 620, 1200]
const MIST_BANK_BUDGET := [64, 128, 220, 320]
const PLUME_BUDGET := [32, 68, 124, 180]

var effect: ShaderMaterial
var active_budget: Array = PARTICLE_BUDGET


func initialize(patch: Vector2, reach: float, height: float, offset: float, radius: float = 1.0) -> void:
	_setup(patch, reach, height, offset, radius, 0, PARTICLE_BUDGET)


func initialize_mist_bank(patch: Vector2, reach: float, height: float, offset: float, radius: float = 1.0) -> void:
	_setup(patch, reach, height, offset, radius, 1, MIST_BANK_BUDGET)


func initialize_plume(patch: Vector2, reach: float, height: float, offset: float, radius: float = 1.0) -> void:
	_setup(patch, reach, height, offset, radius, 2, PLUME_BUDGET)


func _setup(patch: Vector2, reach: float, height: float, offset: float, radius: float,
		mode: int, budget: Array) -> void:
	active_budget = budget
	var drop := SphereMesh.new()
	drop.radius = 0.65
	drop.height = 2.0 if mode == 0 else 1.3
	drop.radial_segments = 6 if mode == 0 else 10
	drop.rings = 3 if mode == 0 else 6
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = drop
	multimesh.instance_count = active_budget.back()
	multimesh.visible_instance_count = active_budget[1]
	for index: int in range(multimesh.instance_count):
		multimesh.set_instance_transform(index, Transform3D.IDENTITY)
	var extra_z: float = 38.0 if mode == 1 else (12.0 if mode == 2 else 0.0)
	var extra_y: float = 28.0 if mode >= 1 else 18.0
	multimesh.custom_aabb = AABB(
		Vector3(-patch.x * 0.5 - reach * 1.3, -6.0, -patch.y - extra_z),
		Vector3(patch.x + reach * 2.6, height + extra_y, patch.y * 2.0 + reach * 2.6 + extra_z * 2.0))
	effect = ShaderMaterial.new()
	effect.shader = SHADER
	effect.set_shader_parameter("patch_size", patch)
	effect.set_shader_parameter("reach", reach)
	effect.set_shader_parameter("height", height)
	effect.set_shader_parameter("random_offset", offset)
	effect.set_shader_parameter("radius_scale", radius)
	effect.set_shader_parameter("spray_mode", mode)
	effect.set_shader_parameter("quality", 1)
	material_override = effect
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func update_impact(seconds: float, intensity: float, storm_darkening: float = 0.0) -> void:
	visible = intensity > 0.045
	if visible:
		effect.set_shader_parameter("event_time", seconds)
		effect.set_shader_parameter("intensity", intensity)
		effect.set_shader_parameter("storm_darkening", storm_darkening)


func set_quality(tier: int) -> void:
	var clamped: int = clampi(tier, 0, active_budget.size() - 1)
	multimesh.visible_instance_count = active_budget[clamped]
	if effect != null:
		effect.set_shader_parameter("quality", clamped)
