extends Node3D

const DECK_Y := CoastalLayout.ROOFTOP_DECK_Y
const HALF_SIZE := Vector2(8.2, 10.0)
const DRY_MARGIN := 0.88
const BLEND_LIMIT := 9.2
const DECK_SHADER := preload("res://the_waves/shaders/rooftop_concrete.gdshader")
const FILM_SHADER := preload("res://the_waves/shaders/rooftop_film.gdshader")
const DROPLETS := preload("res://the_waves/water/impact_droplets.gd")
const CONCRETE := preload("res://the_waves/assets/city_surfaces/Concrete034_Color.jpg")

var state: OceanState
var deck_material: ShaderMaterial
var film_material: ShaderMaterial
var film: MeshInstance3D
var contact: float = 0.0
var overflow: float = 0.0
var wetness: float = 0.0
var local_height: float = 0.0
var spray: MultiMeshInstance3D
var parapet_mist: MeshInstance3D
var mist_material: ShaderMaterial


func _ready() -> void:
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	position = Vector3(site.x, DECK_Y, site.y)
	deck_material = ShaderMaterial.new()
	deck_material.shader = DECK_SHADER
	deck_material.set_shader_parameter("concrete", CONCRETE)
	deck_material.set_shader_parameter("relief_map", preload("res://the_waves/assets/pbr/Concrete034_NormalGL.jpg"))
	deck_material.set_shader_parameter("roughness_map", preload("res://the_waves/assets/pbr/Concrete034_Roughness.jpg"))
	deck_material.set_shader_parameter("footprint", HALF_SIZE)
	deck_material.set_shader_parameter("center", site)
	var hatch: Rect2 = CoastalLayout.ROOF_ACCESS
	for strip: Rect2 in [
		Rect2(-HALF_SIZE.x, -HALF_SIZE.y, HALF_SIZE.x * 2.0, hatch.position.y + HALF_SIZE.y),
		Rect2(-HALF_SIZE.x, hatch.end.y, HALF_SIZE.x * 2.0, HALF_SIZE.y - hatch.end.y),
		Rect2(-HALF_SIZE.x, hatch.position.y, hatch.position.x + HALF_SIZE.x, hatch.size.y),
		Rect2(hatch.end.x, hatch.position.y, HALF_SIZE.x - hatch.end.x, hatch.size.y),
	]:
		var center: Vector2 = strip.get_center()
		box(Vector3(center.x, -0.19, center.y), Vector3(strip.size.x, 0.38, strip.size.y), deck_material, true)
	var render_wall := finish(Color("#77746b"), 0.94)
	var coping := finish(Color("#64605b"), 0.83)
	var flashing := finish(Color("#4f5456"), 0.42, 0.65)
	var conduit := finish(Color("#6c7474"), 0.48, 0.58)
	var grate := finish(Color("#48483e"), 0.86)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (HALF_SIZE.x - 0.16)
		var z: float = side * (HALF_SIZE.y - 0.16)
		box(Vector3(x, 0.48, 0), Vector3(0.30, 0.96, HALF_SIZE.y * 2.0 - 0.40), render_wall, true)
		box(Vector3(0, 0.48, z), Vector3(HALF_SIZE.x * 2.0, 0.96, 0.30), render_wall, true)
		box(Vector3(x, 0.98, 0), Vector3(0.46, 0.12, HALF_SIZE.y * 2.0 - 0.48), coping)
		box(Vector3(0, 0.98, z), Vector3(HALF_SIZE.x * 2.0, 0.12, 0.46), coping)
		# Metal drip-edge flashing lip beneath parapet coping and inner conduit pipes.
		box(Vector3(x - side * 0.22, 0.915, 0), Vector3(0.032, 0.055, HALF_SIZE.y * 2.0 - 0.56), flashing)
		box(Vector3(0, 0.915, z - side * 0.22), Vector3(HALF_SIZE.x * 2.0 - 0.56, 0.055, 0.032), flashing)
		pipe_between(Vector3(x - side * 0.19, 0.72, -HALF_SIZE.y + 0.55), Vector3(x - side * 0.19, 0.72, HALF_SIZE.y - 0.55), 0.024, conduit)
		pipe_between(Vector3(x - side * 0.19, 0.62, -HALF_SIZE.y + 0.55), Vector3(x - side * 0.19, 0.62, HALF_SIZE.y - 0.55), 0.018, conduit)
		for clamp_z: float in [-7.5, -3.8, 0.0, 3.8, 7.5]:
			box(Vector3(x - side * 0.175, 0.67, clamp_z), Vector3(0.055, 0.16, 0.035), flashing)
		box(Vector3(x - side * 0.19, 0.67, -3.8 if side < 0.0 else 3.8), Vector3(0.09, 0.14, 0.14), flashing)
		for x_drain: float in [-5.2, -2.9, 4.8]:
			var position_local := Vector3(x_drain, 0.009, z - side * 0.68)
			box(position_local, Vector3(0.43, 0.023, 0.32), coping)
			for line: int in range(5):
				box(position_local + Vector3((line - 2) * 0.067, 0.014, 0), Vector3(0.027, 0.011, 0.25),
					grate)
	# Conduit run along north parapet connecting east and west runs.
	pipe_between(Vector3(-HALF_SIZE.x + 0.36, 0.72, -HALF_SIZE.y + 0.35), Vector3(HALF_SIZE.x - 0.36, 0.72, -HALF_SIZE.y + 0.35), 0.024, conduit)
	for clamp_x: float in [-5.0, -1.5, 2.0, 5.5]:
		box(Vector3(clamp_x, 0.72, -HALF_SIZE.y + 0.335), Vector3(0.035, 0.06, 0.055), flashing)
	build_services(render_wall, coping)
	build_ladder(hatch, coping)
	build_parapet_mist()
	var plane := PlaneMesh.new()
	plane.size = HALF_SIZE * 2.0 - Vector2.ONE * 0.60
	plane.subdivide_width = 40
	plane.subdivide_depth = 40
	film_material = ShaderMaterial.new()
	film_material.shader = FILM_SHADER
	film_material.set_shader_parameter("footprint", HALF_SIZE)
	film_material.set_shader_parameter("access_opening", Vector4(hatch.position.x, hatch.position.y, hatch.end.x, hatch.end.y))
	film = MeshInstance3D.new()
	film.mesh = plane
	film.material_override = film_material
	film.position.y = 0.017
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visible = false
	add_child(film)


func build_services(render_wall: StandardMaterial3D, coping: StandardMaterial3D) -> void:
	var metal := finish(Color("#6b7470"), 0.56, 0.45)
	var dark := finish(Color("#39403c"), 0.68, 0.35)
	var weathered_door := finish(Color("#545c58"), 0.72, 0.30)
	var service := finish(Color("#8c8678"), 0.84)
	var copper := finish(Color("#7a5139"), 0.46, 0.65)
	var caution := finish(Color("#9e7a34"), 0.78)
	var amber_glass := finish(Color("#f2b666"), 0.25)
	amber_glass.emission_enabled = true
	amber_glass.emission = Color("#ffaa48")
	amber_glass.emission_energy_multiplier = 2.6

	# Stairwell bulkhead structure with weathered roof access door & amber bulkhead light.
	box(Vector3(4.8, 1.28, 5.35), Vector3(4.48, 2.56, 5.02), render_wall, true)
	box(Vector3(4.8, 2.59, 5.35), Vector3(4.84, 0.16, 5.36), coping)
	box(Vector3(4.8, 1.06, 2.81), Vector3(1.05, 2.12, 0.065), weathered_door)
	# Door frame jambs, header lintel, drip hood, kickplate, vent louver, panic bar & placard.
	box(Vector3(4.8, 2.14, 2.79), Vector3(1.18, 0.075, 0.11), dark)
	box(Vector3(4.8, 2.21, 2.71), Vector3(1.24, 0.036, 0.22), metal)
	for jamb_x: float in [4.24, 5.36]:
		box(Vector3(jamb_x, 1.06, 2.79), Vector3(0.072, 2.14, 0.11), dark)
	box(Vector3(4.8, 0.16, 2.77), Vector3(0.98, 0.26, 0.016), metal)
	box(Vector3(4.8, 1.62, 2.77), Vector3(0.56, 0.34, 0.020), dark)
	for vent_i: int in range(5):
		box(Vector3(4.8, 1.50 + vent_i * 0.058, 2.758), Vector3(0.50, 0.018, 0.016), metal)
	box(Vector3(4.82, 1.05, 2.742), Vector3(0.72, 0.042, 0.058), metal)
	box(Vector3(5.16, 1.05, 2.762), Vector3(0.085, 0.11, 0.045), dark)
	box(Vector3(4.8, 1.32, 2.772), Vector3(0.28, 0.095, 0.010), caution)

	# Dim warm amber marine bulkhead light beside the door and facing the stair/ladder shaft.
	var lamp_pos := Vector3(3.92, 2.06, 2.78)
	box(lamp_pos + Vector3(0.0, 0.0, 0.03), Vector3(0.18, 0.28, 0.055), dark)
	box(lamp_pos + Vector3(0.0, 0.0, -0.025), Vector3(0.115, 0.195, 0.085), amber_glass)
	for bar_y: float in [-0.075, 0.0, 0.075]:
		box(lamp_pos + Vector3(0.0, bar_y, -0.068), Vector3(0.15, 0.014, 0.016), dark)
	for bar_x: float in [-0.065, 0.065]:
		box(lamp_pos + Vector3(bar_x, 0.0, -0.068), Vector3(0.014, 0.23, 0.016), dark)
	pipe_between(Vector3(3.92, 2.20, 2.81), Vector3(3.92, 2.52, 2.81), 0.016, metal)
	var bulkhead_light := OmniLight3D.new()
	bulkhead_light.name = "BulkheadLight"
	bulkhead_light.position = lamp_pos + Vector3(0.0, -0.04, -0.22)
	bulkhead_light.light_color = Color("#ffad56")
	bulkhead_light.light_energy = 0.95
	bulkhead_light.omni_range = 7.2
	bulkhead_light.omni_attenuation = 1.42
	add_child(bulkhead_light)

	box(Vector3(6.14, 2.55, 3.08), Vector3(0.24, 1.10, 0.23), dark)
	box(Vector3(6.14, 3.13, 3.16), Vector3(0.23, 0.23, 0.53), metal)

	# Detailed AC chiller units on vibration rails with fan shrouds, blades, louvers, and copper pipes.
	for z: float in [3.4, 5.65, 7.13]:
		# Steel mounting rails.
		for rail_z: float in [-0.42, 0.42]:
			box(Vector3(-6.22, 0.045, z + rail_z), Vector3(1.36, 0.09, 0.09), dark)
		box(Vector3(-6.22, 0.43, z), Vector3(1.24, 0.69, 1.0), service, true)
		box(Vector3(-6.22, 0.79, z), Vector3(1.28, 0.036, 1.04), metal)
		box(Vector3(-5.59, 0.46, z), Vector3(0.05, 0.48, 0.71), dark)
		for i: int in range(8):
			box(Vector3(-5.55, 0.25 + i * 0.060, z), Vector3(0.032, 0.017, 0.69), metal)
		# Top circular fan shroud, recessed dark well, cross-guard & angled blades.
		cylinder_at(Vector3(-6.22, 0.85, z), 0.38, 0.40, 0.11, metal)
		cylinder_at(Vector3(-6.22, 0.855, z), 0.33, 0.33, 0.095, dark)
		box(Vector3(-6.22, 0.86, z), Vector3(0.58, 0.016, 0.085), metal)
		box(Vector3(-6.22, 0.86, z), Vector3(0.085, 0.016, 0.58), metal)
		box(Vector3(-6.22, 0.905, z), Vector3(0.76, 0.016, 0.022), dark)
		box(Vector3(-6.22, 0.905, z), Vector3(0.022, 0.016, 0.76), dark)
		# Insulated refrigerant lines connecting to manifold trunk.
		pipe_between(Vector3(-6.84, 0.28, z - 0.24), Vector3(-7.29, 0.28, z - 0.24), 0.034, dark)
		pipe_between(Vector3(-6.84, 0.20, z - 0.14), Vector3(-7.29, 0.20, z - 0.14), 0.022, copper)
	# Refrigerant manifold trunk, support brackets, and electrical disconnect box.
	box(Vector3(-7.29, 0.22, 5.15), Vector3(0.16, 0.18, 6.20), metal)
	pipe_between(Vector3(-7.29, 0.34, 2.15), Vector3(-7.29, 0.34, 8.20), 0.026, copper)
	box(Vector3(-6.22, 0.52, 2.86), Vector3(0.28, 0.34, 0.11), metal)
	box(Vector3(-6.14, 0.52, 2.80), Vector3(0.05, 0.14, 0.04), dark)

	box(Vector3(5.55, 0.48, -4.55), Vector3(1.20, 0.92, 1.08), render_wall, true)
	box(Vector3(5.55, 0.98, -4.55), Vector3(1.3, 0.13, 1.16), metal)
	for i: int in range(4):
		box(Vector3(5.55, 0.33 + 0.123 * i, -5.10), Vector3(0.75, 0.055, 0.04), dark)


func build_ladder(hatch: Rect2, surround: StandardMaterial3D) -> void:
	var ladder := finish(Color("#6e2424"), 0.72)
	var rubbed := finish(Color("#886352"), 0.85)
	var z: float = hatch.get_center().y
	var wall: float = hatch.end.x
	var ladder_x: float = wall - 0.25
	box(Vector3(hatch.get_center().x, -2.88, z), Vector3(hatch.size.x, 0.13, hatch.size.y), surround, true)
	for side: float in [-1.0, 1.0]:
		box(Vector3(ladder_x, -1.17, z + side * 0.30), Vector3(0.069, 3.00, 0.073), ladder)
		for y: float in [-2.43, -1.39, -0.36]:
			box(Vector3((wall + ladder_x) * 0.5, y, z + side * 0.30), Vector3(0.33, 0.061, 0.080), rubbed)
		box(Vector3(hatch.position.x + hatch.size.x * 0.5, 0.30, z + side * (hatch.size.y * 0.5 + 0.03)),
			Vector3(hatch.size.x + 0.09, 0.60, 0.13), surround, true)
	for i: int in range(10):
		box(Vector3(ladder_x, -2.67 + i * 0.286, z), Vector3(0.063, 0.049, 0.61), ladder if i % 4 != 1 else rubbed)
	# A low coping reveals the rungs. Collision keeps the open shaft out of the walkable area.
	var guard_x: float = hatch.position.x - 0.03
	box(Vector3(guard_x, 0.087, z), Vector3(0.16, 0.174, hatch.size.y + 0.16), surround)
	box(Vector3(hatch.end.x + 0.06, 0.085, z), Vector3(0.12, 0.17, hatch.size.y), surround, true)
	box(Vector3(hatch.end.x + 0.06, 0.52, z), Vector3(0.15, 1.04, hatch.size.y + 0.11),
		null, true)
	var guard := StaticBody3D.new()
	guard.name = "LadderGuard"
	guard.position = Vector3(guard_x, 0.51, z)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.15, 1.04, hatch.size.y + 0.16)
	collider.shape = shape
	guard.add_child(collider)
	add_child(guard)


func finish(tint: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic = metallic
	return material


func cylinder_at(at: Vector3, top_radius: float, bottom_radius: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)


func pipe_between(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	add_child(node)


func build_parapet_mist() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float sim_time = 0.0;
uniform float mist_strength = 0.0;
uniform float wind = 0.68;

float h2(vec2 p) {
	vec3 m = fract(vec3(p.xyx) * 0.1031);
	m += dot(m, m.yzx + 33.33);
	return fract((m.x + m.y) * m.z);
}

float n2(vec2 p) {
	vec2 c = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(h2(c), h2(c + vec2(1.0, 0.0)), u.x),
		mix(h2(c + vec2(0.0, 1.0)), h2(c + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float speed = 0.9 + wind * 1.4;
	vec2 uv_a = vec2(UV.x * 5.2 + sin(UV.y * 3.1 + sim_time * 1.6) * 0.18,
		UV.y * 2.4 - sim_time * speed * 1.45);
	vec2 uv_b = vec2(UV.x * 11.5 - sim_time * 0.55, UV.y * 5.6 - sim_time * speed * 2.35);
	float sheet = n2(uv_a) * 0.62 + n2(uv_b) * 0.38;
	float streaks = smoothstep(0.36, 0.86, sheet);
	float edge_x = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	float edge_y = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	float alpha = streaks * edge_x * edge_y * mist_strength * 0.44;
	ALBEDO = mix(vec3(0.46, 0.54, 0.58), vec3(0.76, 0.82, 0.84), streaks);
	ALPHA = clamp(alpha, 0.0, 0.52);
}
"""
	mist_material = ShaderMaterial.new()
	mist_material.shader = shader
	var sheet_mesh := QuadMesh.new()
	sheet_mesh.size = Vector2(HALF_SIZE.x * 2.0 - 0.5, 2.35)
	parapet_mist = MeshInstance3D.new()
	parapet_mist.name = "ParapetMistCurtain"
	parapet_mist.mesh = sheet_mesh
	parapet_mist.material_override = mist_material
	parapet_mist.position = Vector3(0.0, 1.65, -HALF_SIZE.y + 0.72)
	parapet_mist.rotation.x = deg_to_rad(32.0)
	parapet_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parapet_mist.visible = false
	add_child(parapet_mist)


func box(at: Vector3, size: Vector3, material: Material, solid: bool = false) -> void:
	if material != null:
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		var furniture := MeshInstance3D.new()
		furniture.mesh = mesh
		furniture.position = at
		add_child(furniture)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)


func configure(world: OceanState, water: ShaderMaterial) -> void:
	state = world
	spray = DROPLETS.new()
	add_child(spray)
	spray.initialize(Vector2(15.5, 0.51), 1.75, 2.46, 580.0)
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	water.set_shader_parameter("roof_shape", Vector4(site.x, site.y, DECK_Y, 1.0))
	water.set_shader_parameter("roof_footprint", HALF_SIZE)
	water.set_shader_parameter("roof_blend", Vector2(DRY_MARGIN, BLEND_LIMIT))
	state.time_changed.connect(sync_surface)
	sync_surface()


func set_quality(tier: int) -> void:
	deck_material.set_shader_parameter("quality", tier)
	spray.set_quality(tier)


func spawn_pose() -> Transform3D:
	# Look obliquely towards the planted opening in the opposite city skyline.
	return Transform3D(Basis(Vector3.UP, 0.19), position + Vector3(-0.9, 0.91, 0.4))


func sync_surface() -> void:
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	var time: float = state.sim_time
	local_height = state.elevation_at(site, time)
	contact = 0.0
	overflow = 0.0
	wetness = 0.0
	var mist_level: float = 0.0
	if state.tsunami.active:
		var direction: Vector2 = state.tsunami.direction()
		var along: float = minf(HALF_SIZE.x / maxf(0.001, absf(direction.x)),
			HALF_SIZE.y / maxf(0.001, absf(direction.y)))
		var lip: Vector2 = site - direction * (along + 1.2)
		var sample: Vector4 = state.surface_and_velocity_at(lip, time)
		var signed_dist: float = state.tsunami.signed_distance(lip, time)
		var at_crest: float = time + signed_dist / state.tsunami.speed
		var peak: float = state.elevation_at(lip, at_crest)
		var since_crest: float = time - at_crest
		var stored_water: float = smoothstep(DECK_Y - 0.23, DECK_Y + 1.0, peak)
		var hold_end: float = state.tsunami.surge_duration + state.tsunami.width / state.tsunami.speed
		var residual: float = smoothstep(-0.5, 4.0, since_crest) 			* (1.0 - smoothstep(hold_end + 8.0, hold_end + 42.0, since_crest))
		contact = smoothstep(DECK_Y - 0.23, DECK_Y + 1.8, sample.x) * smoothstep(-0.5, 4.0, sample.w)
		overflow = smoothstep(DECK_Y - 0.28, DECK_Y + 1.6, sample.x) * 0.83
		wetness = maxf(overflow, residual * stored_water * 0.79)
		var approach_mist: float = (1.0 - smoothstep(240.0, 620.0, absf(signed_dist))) * (0.45 + 0.55 * state.rain)
		mist_level = clampf(maxf(approach_mist * 0.65, maxf(contact, overflow * 0.85)), 0.0, 1.0)
		var flow: Vector2 = state.horizontal_flow_at(lip, time)
		var film_direction: Vector2 = direction if flow.length_squared() < 0.09 else flow.normalized()
		deck_material.set_shader_parameter("flow", film_direction)
		film_material.set_shader_parameter("flow", film_direction)
		spray.position = Vector3(-direction.x * along, 0.40, -direction.y * along)
		spray.rotation.y = atan2(direction.x, direction.y)
	spray.update_impact(time, contact)
	if parapet_mist != null:
		parapet_mist.visible = mist_level > 0.03
		if parapet_mist.visible:
			mist_material.set_shader_parameter("sim_time", time)
			mist_material.set_shader_parameter("mist_strength", mist_level)
			mist_material.set_shader_parameter("wind", state.wind)
	deck_material.set_shader_parameter("simulation_time", time)
	deck_material.set_shader_parameter("wash", Vector3(overflow, contact, wetness))
	film.visible = overflow > 0.035
	if film.visible:
		film_material.set_shader_parameter("simulation_time", time)
		film_material.set_shader_parameter("overflow", overflow)
		film_material.set_shader_parameter("contact", contact)
