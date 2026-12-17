extends MultiMeshInstance3D

const SHADER := preload("res://dreams/the_waves/shaders/impact_droplets.gdshader")
const PARTICLE_BUDGET := [84, 260, 620, 1200]
var effect: ShaderMaterial


func initialize(patch: Vector2, reach: float, height: float, offset: float, radius: float = 1.0) -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.65
	drop.height = 2.0
	drop.radial_segments = 6
	drop.rings = 3
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = drop
	multimesh.instance_count = PARTICLE_BUDGET.back()
	multimesh.visible_instance_count = PARTICLE_BUDGET[1]
	for index: int in range(multimesh.instance_count):
		multimesh.set_instance_transform(index, Transform3D.IDENTITY)
	multimesh.custom_aabb = AABB(Vector3(-patch.x * 0.5 - reach, -0.7, -patch.y),
		Vector3(patch.x + reach * 2.0, height + 1.0, patch.y * 2.0 + reach * 1.6))
	effect = ShaderMaterial.new()
	effect.shader = SHADER
	effect.set_shader_parameter("patch_size", patch)
	effect.set_shader_parameter("reach", reach)
	effect.set_shader_parameter("height", height)
	effect.set_shader_parameter("random_offset", offset)
	effect.set_shader_parameter("radius_scale", radius)
	material_override = effect
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func update_impact(seconds: float, intensity: float) -> void:
	visible = intensity > 0.045
	if visible:
		effect.set_shader_parameter("event_time", seconds)
		effect.set_shader_parameter("intensity", intensity)


func set_quality(tier: int) -> void:
	multimesh.visible_instance_count = PARTICLE_BUDGET[tier]
