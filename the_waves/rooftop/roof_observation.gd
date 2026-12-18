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
var submersion: float = 0.0
var emerge_wetness: float = 0.0
var spray: MultiMeshInstance3D
var parapet_mist: MeshInstance3D
var mist_material: ShaderMaterial
var submersion_layer: CanvasLayer
var submersion_rect: ColorRect
var submersion_material: ShaderMaterial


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
	var render_wall := finish(Color("#6b6961"), 0.94)
	var coping := finish(Color("#585550"), 0.85)
	var flashing := finish(Color("#474d4f"), 0.48, 0.62)
	var conduit := finish(Color("#636b6a"), 0.52, 0.55)
	var grate := finish(Color("#424239"), 0.88)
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
	build_kowloon_fence()
	build_water_tank()
	build_antennas_and_dish()
	build_kowloon_clutter()
	build_ladder(hatch, coping)
	build_parapet_mist()
	build_submersion_overlay()
	_optimize_detail_meshes()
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


func _optimize_detail_meshes() -> void:
	var stack: Array[Node] = []
	stack.append(self)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node
			if mi.mesh != null:
				var sz: Vector3 = mi.mesh.get_aabb().size
				var max_ext: float = maxf(sz.x, maxf(sz.y, sz.z))
				if max_ext < 2.4:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 260.0
		for child: Node in node.get_children():
			stack.append(child)


func build_services(render_wall: StandardMaterial3D, coping: StandardMaterial3D) -> void:
	var metal := finish(Color("#6b7470"), 0.58, 0.45)
	var dark := finish(Color("#39403c"), 0.70, 0.35)
	var rust := finish(Color("#6b4430"), 0.84, 0.25)
	var tin := finish(Color("#6d7576"), 0.56, 0.58)
	var tin_rust := finish(Color("#6d5949"), 0.74, 0.42)
	var weathered_door := finish(Color("#4f5753"), 0.74, 0.30)
	var service := finish(Color("#847e70"), 0.84)
	var copper := finish(Color("#7a5139"), 0.48, 0.65)
	var caution := finish(Color("#9e7a34"), 0.78)
	var amber_glass := finish(Color("#f2b666"), 0.28)
	amber_glass.emission_enabled = true
	amber_glass.emission = Color("#ffaa48")
	amber_glass.emission_energy_multiplier = 2.4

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

	# Corrugated tin stairwell shed roof overhang with rusted angle-iron rafters and downspout.
	var roof_tilt := Vector3(deg_to_rad(-6.5), 0.0, deg_to_rad(-3.5))
	var shed_center := Vector3(4.82, 2.88, 5.15)
	# Rusted steel support posts on top of the bulkhead coping.
	for sx: float in [2.68, 4.82, 6.94]:
		box(Vector3(sx, 2.79, 2.86), Vector3(0.07, 0.42, 0.07), rust)
		box(Vector3(sx, 2.66, 7.62), Vector3(0.07, 0.18, 0.07), rust)
	# Longitudinal purlins under the corrugated sheets.
	for pz: float in [2.62, 4.28, 5.96, 7.62]:
		var py: float = 2.94 - (pz - 2.62) * 0.068
		box_rotated(Vector3(4.82, py, pz), Vector3(4.86, 0.055, 0.065), Vector3(0.0, 0.0, deg_to_rad(-3.5)), rust)
	# Diagonal knee braces supporting the front rain overhang over the bulkhead door.
	for bx: float in [2.75, 6.86]:
		pipe_between(Vector3(bx, 2.38, 2.84), Vector3(bx, 2.92, 2.28), 0.022, rust)
	# Ribbed corrugated tin sheets spanning the stairwell shed roof.
	var sheet_count: int = 16
	for s_i: int in range(sheet_count):
		var sx: float = lerpf(2.42, 7.22, float(s_i) / float(sheet_count - 1))
		var sy: float = shed_center.y + (4.82 - sx) * 0.061
		var sheet_mat: StandardMaterial3D = tin_rust if (s_i % 5 == 1 or s_i == 0 or s_i == 13) else tin
		box_rotated(Vector3(sx, sy, 5.05), Vector3(0.32, 0.028, 5.65), roof_tilt, sheet_mat)
		# Raised corrugation rib along each panel seam.
		box_rotated(Vector3(sx + 0.15, sy + 0.020, 5.05), Vector3(0.045, 0.026, 5.64), roof_tilt, rust if s_i % 3 == 0 else metal)
	# Front eave fascia & rain gutter with galvanized downspout on bulkhead west face.
	box_rotated(Vector3(4.82, 2.58, 7.88), Vector3(4.92, 0.09, 0.10), Vector3(0.0, 0.0, deg_to_rad(-3.5)), rust)
	pipe_between(Vector3(2.48, 2.66, 7.82), Vector3(2.48, 0.12, 7.82), 0.038, metal)
	pipe_between(Vector3(2.48, 0.12, 7.82), Vector3(2.26, 0.06, 7.82), 0.036, metal)
	# Weathered electrical breaker cabinet on the bulkhead west wall.
	box(Vector3(2.50, 1.48, 4.35), Vector3(0.18, 0.56, 0.42), metal)
	box(Vector3(2.40, 1.50, 4.35), Vector3(0.03, 0.46, 0.34), rust)
	pipe_between(Vector3(2.50, 1.76, 4.24), Vector3(2.50, 2.62, 4.24), 0.018, dark)
	pipe_between(Vector3(2.50, 1.76, 4.46), Vector3(2.50, 2.62, 4.46), 0.015, copper)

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

	# Detailed AC chiller units on vibration rails with fan shrouds, blades, louvers, drip pan & copper pipes.
	box(Vector3(-6.22, 0.012, 5.30), Vector3(1.56, 0.024, 5.10), rust)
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
		# Insulated refrigerant lines & exposed oxidized copper loops connecting to manifold trunk.
		pipe_between(Vector3(-6.84, 0.28, z - 0.24), Vector3(-7.29, 0.28, z - 0.24), 0.034, dark)
		pipe_between(Vector3(-6.84, 0.20, z - 0.14), Vector3(-7.29, 0.20, z - 0.14), 0.022, copper)
		pipe_between(Vector3(-6.84, 0.42, z + 0.22), Vector3(-7.32, 0.42, z + 0.22), 0.018, copper)
	# Refrigerant manifold trunk, support brackets, copper riser to parapet, and electrical disconnect box.
	box(Vector3(-7.29, 0.22, 5.15), Vector3(0.16, 0.18, 6.20), metal)
	pipe_between(Vector3(-7.29, 0.34, 2.15), Vector3(-7.29, 0.34, 8.20), 0.026, copper)
	pipe_between(Vector3(-7.36, 0.42, 2.45), Vector3(-7.36, 0.42, 7.65), 0.020, copper)
	pipe_between(Vector3(-7.29, 0.34, 2.15), Vector3(-7.82, 0.72, 2.15), 0.022, copper)
	box(Vector3(-6.22, 0.52, 2.86), Vector3(0.28, 0.34, 0.11), metal)
	box(Vector3(-6.14, 0.52, 2.80), Vector3(0.05, 0.14, 0.04), dark)

	# North-East mechanical exhaust shaft with weathered louver & galvanized duct elbow.
	box(Vector3(5.55, 0.48, -4.55), Vector3(1.20, 0.92, 1.08), render_wall, true)
	box(Vector3(5.55, 0.98, -4.55), Vector3(1.3, 0.13, 1.16), metal)
	for i: int in range(4):
		box(Vector3(5.55, 0.33 + 0.123 * i, -5.10), Vector3(0.75, 0.055, 0.04), dark)
	cylinder_at(Vector3(5.55, 1.32, -4.45), 0.24, 0.26, 0.58, tin)
	box(Vector3(5.55, 1.66, -4.60), Vector3(0.58, 0.24, 0.68), tin_rust)
	box(Vector3(5.55, 1.64, -4.95), Vector3(0.50, 0.18, 0.03), dark)


func build_kowloon_fence() -> void:
	# Rusted chain-link / wire-mesh parapet fence sections framing the Kowloon rooftop perimeter
	# while keeping the central ocean-facing north sightline unobstructed.
	var rust_post := finish(Color("#5b4132"), 0.82, 0.38)
	var wire_shader := Shader.new()
	wire_shader.code = """
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_prepass_alpha;

uniform vec2 repeat_scale = vec2(14.0, 6.0);

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * repeat_scale;
	vec2 diag = vec2(uv.x + uv.y, uv.x - uv.y);
	vec2 g = abs(fract(diag) - 0.5);
	float wire = 1.0 - smoothstep(0.055, 0.115, min(g.x, g.y));
	if (wire < 0.25) {
		discard;
	}
	float rust_var = h1(floor(uv * 0.45));
	ALBEDO = mix(vec3(0.24, 0.23, 0.21), vec3(0.36, 0.21, 0.14), rust_var * 0.72);
	ROUGHNESS = 0.80;
	METALLIC = 0.42;
	ALPHA = wire * 0.92;
}
"""
	# West parapet fence: z = -9.65 to 1.85 (4 bays).
	var west_posts := [-9.65, -6.78, -3.90, -1.02, 1.85]
	_build_fence_run(west_posts, true, -HALF_SIZE.x + 0.18, rust_post, wire_shader)
	# East parapet fence: z = -9.65 to 1.85 (4 bays).
	var east_posts := [-9.65, -6.78, -3.90, -1.02, 1.85]
	_build_fence_run(east_posts, true, HALF_SIZE.x - 0.18, rust_post, wire_shader)
	# Short corner wings along North parapet (leaving x in [-4.5, 4.5] clear for ocean viewing).
	_build_fence_run([-7.95, -4.65], false, -HALF_SIZE.y + 0.18, rust_post, wire_shader)
	_build_fence_run([4.65, 7.95], false, -HALF_SIZE.y + 0.18, rust_post, wire_shader)


func _build_fence_run(stops: Array, along_z: bool, fixed_coord: float, post_mat: Material, wire_shader: Shader) -> void:
	var base_y: float = 1.04
	var fence_h: float = 1.32
	for s_i: int in range(stops.size()):
		var c: float = float(stops[s_i])
		var pos := Vector3(fixed_coord, base_y + fence_h * 0.5, c) if along_z else Vector3(c, base_y + fence_h * 0.5, fixed_coord)
		cylinder_at(pos, 0.024, 0.026, fence_h, post_mat)
		if s_i + 1 < stops.size():
			var c_next: float = float(stops[s_i + 1])
			var span: float = absf(c_next - c)
			var mid: float = (c + c_next) * 0.5
			var a_top := Vector3(fixed_coord, base_y + fence_h - 0.04, c) if along_z else Vector3(c, base_y + fence_h - 0.04, fixed_coord)
			var b_top := Vector3(fixed_coord, base_y + fence_h - 0.04, c_next) if along_z else Vector3(c_next, base_y + fence_h - 0.04, fixed_coord)
			pipe_between(a_top, b_top, 0.017, post_mat)
			pipe_between(a_top - Vector3(0.0, 0.62, 0.0), b_top - Vector3(0.0, 0.62, 0.0), 0.013, post_mat)
			var mesh := QuadMesh.new()
			mesh.size = Vector2(span, fence_h - 0.08)
			var mat := ShaderMaterial.new()
			mat.shader = wire_shader
			mat.set_shader_parameter("repeat_scale", Vector2(span * 5.2, fence_h * 5.0))
			var panel := MeshInstance3D.new()
			panel.mesh = mesh
			panel.material_override = mat
			panel.position = Vector3(fixed_coord, base_y + fence_h * 0.5, mid) if along_z else Vector3(mid, base_y + fence_h * 0.5, fixed_coord)
			if along_z:
				panel.rotation.y = PI * 0.5
			panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(panel)


func build_water_tank() -> void:
	# Iconic Hong Kong / Kowloon ribbed teal-green rooftop water storage tank on a rusted steel stand.
	var tank_pos := Vector3(-6.35, 0.0, -4.2)
	var stand_h: float = 0.68
	var rust := finish(Color("#5d3f2e"), 0.84, 0.34)
	var tank_teal := finish(Color("#1f6b61"), 0.52, 0.08)
	var tank_cap := finish(Color("#18544c"), 0.58, 0.08)
	var pvc := finish(Color("#767e82"), 0.62, 0.12)
	var copper := finish(Color("#795038"), 0.48, 0.62)
	var valve_red := finish(Color("#8c2d27"), 0.65, 0.25)

	# Rusted angle-iron support frame + single collider enclosing stand & tank.
	for lx: float in [-0.72, 0.72]:
		for lz: float in [-0.72, 0.72]:
			box(tank_pos + Vector3(lx, stand_h * 0.5, lz), Vector3(0.08, stand_h, 0.08), rust)
	box(tank_pos + Vector3(0.0, stand_h, 0.0), Vector3(1.62, 0.075, 1.62), rust)
	# Cross-bracing struts on the steel stand.
	pipe_between(tank_pos + Vector3(-0.72, 0.12, -0.72), tank_pos + Vector3(0.72, stand_h - 0.06, -0.72), 0.018, rust)
	pipe_between(tank_pos + Vector3(-0.72, 0.12, 0.72), tank_pos + Vector3(0.72, stand_h - 0.06, 0.72), 0.018, rust)
	box(tank_pos + Vector3(0.0, 1.25, 0.0), Vector3(1.88, 2.50, 1.88), null, true)

	# Main cylindrical ribbed tank body + tapered dome shoulder + top hatch lid.
	var body_base: float = stand_h + 0.04
	cylinder_at(tank_pos + Vector3(0.0, body_base + 0.78, 0.0), 0.88, 0.90, 1.56, tank_teal)
	for rib_y: float in [0.28, 0.64, 1.00, 1.34]:
		cylinder_at(tank_pos + Vector3(0.0, body_base + rib_y, 0.0), 0.925, 0.925, 0.055, tank_cap)
	cylinder_at(tank_pos + Vector3(0.0, body_base + 1.68, 0.0), 0.48, 0.88, 0.24, tank_teal)
	cylinder_at(tank_pos + Vector3(0.0, body_base + 1.84, 0.0), 0.30, 0.32, 0.10, tank_cap)

	# Inlet/outlet plumbing, overflow elbow, and red shutoff valve wheel.
	pipe_between(tank_pos + Vector3(-0.88, body_base + 1.44, 0.0), Vector3(-7.82, body_base + 1.44, -4.2), 0.028, pvc)
	pipe_between(Vector3(-7.82, body_base + 1.44, -4.2), Vector3(-7.82, 0.72, -4.2), 0.028, pvc)
	pipe_between(tank_pos + Vector3(0.84, body_base + 0.18, 0.28), tank_pos + Vector3(1.18, body_base + 0.18, 0.28), 0.026, copper)
	pipe_between(tank_pos + Vector3(1.18, body_base + 0.18, 0.28), tank_pos + Vector3(1.18, 0.06, 0.28), 0.026, copper)
	cylinder_at(tank_pos + Vector3(1.06, body_base + 0.31, 0.28), 0.085, 0.085, 0.022, valve_red)
	pipe_between(tank_pos + Vector3(0.0, body_base + 1.52, -0.84), tank_pos + Vector3(0.0, body_base + 1.34, -1.06), 0.022, pvc)


func build_antennas_and_dish() -> void:
	# Kowloon rooftop satellite dish, tangled Yagi TV aerials, and overhead sagging cables.
	var galv := finish(Color("#778082"), 0.50, 0.62)
	var rust := finish(Color("#614332"), 0.82, 0.35)
	var dish_white := finish(Color("#8c918e"), 0.68, 0.12)
	var dark := finish(Color("#2d3234"), 0.78, 0.22)

	# Parabolic satellite dish mounted atop the stairwell bulkhead roof.
	var dish_base := Vector3(3.45, 2.98, 4.35)
	cylinder_at(dish_base + Vector3(0.0, 0.36, 0.0), 0.032, 0.038, 0.72, rust)
	for leg_angle: float in [0.0, 2.09, 4.18]:
		var foot := dish_base + Vector3(cos(leg_angle) * 0.34, 0.0, sin(leg_angle) * 0.34)
		pipe_between(foot, dish_base + Vector3(0.0, 0.42, 0.0), 0.016, rust)
	# Dish reflector (flattened concave-looking dish + rim + feed horn arm aimed up-west).
	var dish_pivot := Node3D.new()
	dish_pivot.position = dish_base + Vector3(0.0, 0.78, 0.0)
	dish_pivot.rotation = Vector3(deg_to_rad(52.0), deg_to_rad(-38.0), 0.0)
	add_child(dish_pivot)
	var dish_mesh := CylinderMesh.new()
	dish_mesh.top_radius = 0.62
	dish_mesh.bottom_radius = 0.26
	dish_mesh.height = 0.14
	dish_mesh.radial_segments = 18
	dish_mesh.material = dish_white
	var dish_node := MeshInstance3D.new()
	dish_node.mesh = dish_mesh
	dish_pivot.add_child(dish_node)
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.64
	rim_mesh.bottom_radius = 0.62
	rim_mesh.height = 0.045
	rim_mesh.radial_segments = 18
	rim_mesh.material = rust
	var rim_node := MeshInstance3D.new()
	rim_node.mesh = rim_mesh
	rim_node.position = Vector3(0.0, 0.06, 0.0)
	dish_pivot.add_child(rim_node)
	# Feed-horn tripod & LNB receiver head.
	var lnb_mesh := CylinderMesh.new()
	lnb_mesh.top_radius = 0.045
	lnb_mesh.bottom_radius = 0.055
	lnb_mesh.height = 0.13
	lnb_mesh.material = dark
	var lnb := MeshInstance3D.new()
	lnb.mesh = lnb_mesh
	lnb.position = Vector3(0.0, 0.44, 0.0)
	dish_pivot.add_child(lnb)
	for arm_ang: float in [0.4, 2.5, 4.6]:
		var a_start := Vector3(cos(arm_ang) * 0.52, 0.06, sin(arm_ang) * 0.52)
		var a_end := Vector3(0.0, 0.42, 0.0)
		var arm_cyl := CylinderMesh.new()
		arm_cyl.top_radius = 0.010
		arm_cyl.bottom_radius = 0.010
		arm_cyl.height = a_start.distance_to(a_end)
		arm_cyl.radial_segments = 6
		arm_cyl.material = galv
		var arm := MeshInstance3D.new()
		arm.mesh = arm_cyl
		arm.transform = Transform3D(Basis(Quaternion(Vector3.UP, (a_end - a_start).normalized())), (a_start + a_end) * 0.5)
		dish_pivot.add_child(arm)

	# Tangled Yagi TV antenna masts around the bulkhead and parapet corners.
	_build_yagi_mast(Vector3(2.85, 2.94, 3.05), 3.35, 0.25, galv, rust)
	_build_yagi_mast(Vector3(6.65, 2.86, 3.25), 2.75, -0.55, galv, rust)
	_build_yagi_mast(Vector3(7.82, 1.04, -8.55), 3.15, 0.85, galv, rust)
	_build_yagi_mast(Vector3(-7.82, 1.04, -7.85), 2.85, -0.35, galv, rust)

	# Sagging overhead utility / coaxial cables (high above head height, y >= 3.05 m).
	_build_sagging_cable(Vector3(2.85, 4.15, 3.05), Vector3(7.82, 3.65, -8.55), 0.48, dark)
	_build_sagging_cable(Vector3(2.85, 3.85, 3.05), Vector3(7.82, 2.32, -3.90), 0.34, dark)
	_build_sagging_cable(Vector3(6.65, 4.10, 3.25), Vector3(7.82, 3.35, -8.55), 0.38, dark)


func _build_yagi_mast(base: Vector3, height: float, yaw: float, metal: Material, rust: Material) -> void:
	var top := base + Vector3(0.0, height, 0.0)
	pipe_between(base, top, 0.020, rust)
	# Two or three crossed Yagi aerial booms at staggered heights.
	for tier: int in range(3):
		var ty: float = base.y + height * (0.58 + tier * 0.18)
		var boom_yaw: float = yaw + tier * 0.62
		var dir := Vector3(sin(boom_yaw), 0.0, cos(boom_yaw))
		var perp := Vector3(dir.z, 0.0, -dir.x)
		var boom_len: float = 1.25 - tier * 0.22
		var b_start := Vector3(base.x, ty, base.z) - dir * (boom_len * 0.45)
		var b_end := Vector3(base.x, ty, base.z) + dir * (boom_len * 0.55)
		pipe_between(b_start, b_end, 0.011, metal)
		for elem_i: int in range(5):
			var frac: float = float(elem_i) / 4.0
			var center: Vector3 = b_start.lerp(b_end, frac)
			var half_w: float = lerpf(0.42, 0.18, frac) * (1.0 - tier * 0.15)
			pipe_between(center - perp * half_w, center + perp * half_w, 0.007, metal)


func _build_sagging_cable(a: Vector3, b: Vector3, sag: float, mat: Material) -> void:
	var steps: int = 8
	var prev: Vector3 = a
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		pipe_between(prev, p, 0.009, mat)
		prev = p


func build_kowloon_clutter() -> void:
	# Weathered Kowloon rooftop crates, spare tin sheets, coiled cables, and pipes tucked along edges.
	var crate_blue := finish(Color("#2d526e"), 0.78)
	var crate_red := finish(Color("#73342c"), 0.80)
	var crate_wood := finish(Color("#695843"), 0.88)
	var tin_spare := finish(Color("#666e6f"), 0.62, 0.52)
	var dark_rubber := finish(Color("#272b2d"), 0.74)
	var concrete_block := finish(Color("#6b6a64"), 0.94)

	# Stacked market crates & wooden pallet near East parapet (well clear of central deck & ladder).
	box(Vector3(6.85, 0.06, -1.65), Vector3(1.12, 0.12, 1.05), crate_wood, true)
	box_rotated(Vector3(6.88, 0.30, -1.78), Vector3(0.54, 0.36, 0.42), Vector3(0.0, 0.14, 0.0), crate_blue)
	box_rotated(Vector3(6.82, 0.65, -1.75), Vector3(0.52, 0.34, 0.40), Vector3(0.0, -0.08, 0.0), crate_red)
	box_rotated(Vector3(6.92, 0.28, -1.28), Vector3(0.48, 0.32, 0.38), Vector3(0.0, 0.26, 0.0), crate_blue)

	# Spare corrugated tin sheets & weathered crate tucked south of the bulkhead/HVAC zone.
	box_rotated(Vector3(-5.05, 0.52, 8.25), Vector3(0.04, 1.05, 1.48), Vector3(0.0, 0.12, deg_to_rad(14.0)), tin_spare)
	box_rotated(Vector3(-4.92, 0.49, 8.32), Vector3(0.04, 0.98, 1.42), Vector3(0.0, 0.05, deg_to_rad(17.0)), crate_wood)

	# Coiled hose/cable & bucket beside the water tank stand (West edge).
	cylinder_at(Vector3(-5.18, 0.07, -3.15), 0.26, 0.28, 0.12, dark_rubber)
	cylinder_at(Vector3(-5.18, 0.08, -3.15), 0.14, 0.14, 0.13, concrete_block)
	cylinder_at(Vector3(-5.35, 0.19, -5.55), 0.17, 0.14, 0.36, crate_blue)

	# Spare conduit pipes & cinderblocks stacked neatly along the West parapet.
	for b_i: int in range(3):
		box(Vector3(-7.42, 0.10, -1.35 + b_i * 0.46), Vector3(0.38, 0.20, 0.20), concrete_block)
	pipe_between(Vector3(-7.45, 0.23, -1.85), Vector3(-7.45, 0.23, 0.45), 0.028, tin_spare)
	pipe_between(Vector3(-7.36, 0.23, -1.75), Vector3(-7.36, 0.23, 0.25), 0.024, tin_spare)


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


func box_rotated(at: Vector3, size: Vector3, rot: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = rot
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


func build_submersion_overlay() -> void:
	# Immersive full-screen underwater submersion & post-crest streaming wet vision overlay.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float submersion = 0.0;
uniform float emerge_wet = 0.0;
uniform float sim_time = 0.0;

float u_hash(vec2 p) {
	vec3 m = fract(vec3(p.xyx) * 0.1031);
	m += dot(m, m.yzx + 33.33);
	return fract((m.x + m.y) * m.z);
}

float u_noise(vec2 p) {
	vec2 c = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(u_hash(c), u_hash(c + vec2(1.0, 0.0)), u.x),
		mix(u_hash(c + vec2(0.0, 1.0)), u_hash(c + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = sim_time;
	float sub = clamp(submersion, 0.0, 1.0);
	float wet = clamp(emerge_wet, 0.0, 1.0);

	// Turbulent underwater wave refraction + post-crest vertical streaming runoff.
	vec2 warp = vec2(
		sin(uv.y * 11.0 + t * 4.8 + cos(uv.x * 6.5 - t * 2.1)) * 0.0095,
		cos(uv.x * 9.5 - t * 4.1 + sin(uv.y * 5.5 + t * 2.6)) * 0.0080
	) * sub;

	float streak_col = u_noise(vec2(uv.x * 26.0, uv.y * 3.8 - t * 2.9));
	float drip_mask = smoothstep(0.56, 0.86, streak_col) * wet * (1.0 - sub);
	vec2 drip_warp = vec2((u_noise(vec2(uv.x * 32.0, uv.y * 9.0 - t * 3.6)) - 0.5) * 0.012,
		drip_mask * 0.018);

	vec2 sample_uv = clamp(uv + warp + drip_warp, vec2(0.002), vec2(0.998));
	vec3 scene = texture(screen_tex, sample_uv).rgb;

	// Deep turbulent blue-green underwater tint with overhead filtered daylight & edge vignette.
	float overhead = 1.0 - smoothstep(0.0, 0.88, uv.y);
	float vignette = smoothstep(0.24, 1.08, length((uv - 0.5) * vec2(1.18, 1.05)));
	vec3 deep_tint = mix(vec3(0.018, 0.095, 0.122), vec3(0.052, 0.215, 0.232), overhead * 0.88);
	vec3 graded = mix(scene * vec3(0.52, 0.86, 0.89), deep_tint, 0.54 + vignette * 0.30);

	// Moving caustic shimmer bands filtering down through the surging crest overhead.
	vec2 c_warp = vec2(u_noise(uv * 3.8 + t * 0.65), u_noise(uv * 3.8 - t * 0.55 + 5.2)) - 0.5;
	float caust_a = u_noise((uv + c_warp * 0.16) * vec2(6.5, 4.8) + vec2(t * 0.9, -t * 1.4));
	float caust_b = u_noise((uv - c_warp * 0.14) * vec2(11.5, 8.2) + vec2(-t * 1.3, t * 1.1));
	float caustic = pow(clamp(caust_a * caust_b * 2.5, 0.0, 1.0), 2.6) * overhead * 0.46;
	graded += vec3(0.14, 0.38, 0.36) * caustic;

	// Organic domain-warped aerated bubble plumes & fine rushing micro-bubbles (no grid dots).
	vec2 flow_p = vec2(uv.x * 1.77, uv.y) + c_warp * 0.14;
	vec2 swirl_a = vec2(flow_p.x * 3.4 - t * 1.65, flow_p.y * 5.2 + t * 0.85);
	vec2 swirl_b = vec2(flow_p.x * 7.8 - t * 2.85 + u_noise(swirl_a) * 1.3, flow_p.y * 10.5 + t * 1.45);
	float plume_body = u_noise(swirl_a) * 0.55 + u_noise(swirl_b) * 0.45;
	float foam_wisps = smoothstep(0.56, 0.86, plume_body);
	float fine_effervescence = smoothstep(0.68, 0.93, u_noise(flow_p * 34.0 + vec2(-t * 5.2, t * 2.9) + c_warp * 4.0))
		* smoothstep(0.38, 0.78, plume_body);
	float micro_specks = smoothstep(0.80, 0.96, u_noise(flow_p * 72.0 + vec2(-t * 7.4, t * 4.1) + c_warp * 6.5))
		* (0.35 + 0.65 * foam_wisps);
	float aerated = clamp(foam_wisps * 0.24 + fine_effervescence * 0.30 + micro_specks * 0.42, 0.0, 0.68);
	graded = mix(graded, vec3(0.60, 0.77, 0.79), aerated * sub);

	// Waterline meniscus ripple band right around the submersion transition.
	float meniscus_wave = 0.5 + 0.06 * sin(uv.x * 9.0 + t * 4.5) + 0.03 * cos(uv.x * 19.0 - t * 6.2);
	float meniscus_vis = sin(sub * 3.14159265) * smoothstep(0.02, 0.15, sub);
	float meniscus = (1.0 - smoothstep(0.0, 0.045, abs(uv.y - meniscus_wave))) * meniscus_vis;
	graded = mix(graded, vec3(0.70, 0.84, 0.86), meniscus * 0.58);

	// Post-crest streaming wet lens sheen as the player emerges back into air.
	vec3 emerged = mix(scene, scene * vec3(0.90, 0.96, 0.98) + vec3(0.06, 0.09, 0.10) * drip_mask, drip_mask * 0.72);
	vec3 final_col = mix(emerged, graded, sub);
	float effect_alpha = max(sub, wet * 0.85);
	COLOR = vec4(final_col, effect_alpha);
}
"""
	submersion_material = ShaderMaterial.new()
	submersion_material.shader = shader
	submersion_layer = CanvasLayer.new()
	submersion_layer.name = "RooftopSubmersionOverlay"
	submersion_layer.layer = 1
	submersion_rect = ColorRect.new()
	submersion_rect.name = "SubmersionRect"
	submersion_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	submersion_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	submersion_rect.material = submersion_material
	submersion_rect.visible = false
	submersion_layer.add_child(submersion_rect)
	add_child(submersion_layer)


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
	# Keep w=0.0 so the tsunami crest washes naturally across the rooftop deck instead of forming an invisible dry shield.
	water.set_shader_parameter("roof_shape", Vector4(site.x, site.y, DECK_Y, 0.0))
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


func _process(_delta: float) -> void:
	if state != null:
		_sync_submersion_overlay(state.sim_time)


func _sync_submersion_overlay(time: float, since_crest: float = -100.0, stored_water: float = 0.0) -> void:
	var host: Node = get_parent()
	var on_rooftop: bool = host != null and "current_view" in host and host.current_view == 1
	var diagnostic_cam: bool = false
	var eye_pos: Vector3 = global_position + Vector3(0.0, 1.60, 0.0)
	if host != null and "observer" in host and host.observer != null and host.observer.camera != null:
		var cam: Camera3D = host.observer.camera
		diagnostic_cam = cam.projection == Camera3D.PROJECTION_ORTHOGONAL
		if on_rooftop:
			eye_pos = cam.global_position
	var new_submersion: float = 0.0
	var new_emerge: float = 0.0
	if state != null and state.tsunami.active and on_rooftop and not diagnostic_cam:
		var water_at_eye: float = state.elevation_at(Vector2(eye_pos.x, eye_pos.z), time)
		var depth_above_eye: float = water_at_eye - eye_pos.y
		new_submersion = clampf(smoothstep(-0.18, 0.42, depth_above_eye), 0.0, 1.0)
		if since_crest < -50.0:
			var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
			var signed_dist: float = state.tsunami.signed_distance(site, time)
			var at_crest: float = time + signed_dist / state.tsunami.speed
			since_crest = time - at_crest
			var peak: float = state.elevation_at(site, at_crest)
			stored_water = smoothstep(DECK_Y - 0.23, DECK_Y + 1.0, peak)
		new_emerge = smoothstep(-0.2, 2.5, since_crest) \
			* (1.0 - smoothstep(4.5, 22.0, since_crest)) * (1.0 - new_submersion) * stored_water
	submersion = new_submersion
	emerge_wetness = new_emerge
	if submersion_rect != null:
		var show_overlay: bool = submersion > 0.005 or emerge_wetness > 0.01
		submersion_rect.visible = show_overlay
		if show_overlay:
			submersion_material.set_shader_parameter("submersion", submersion)
			submersion_material.set_shader_parameter("emerge_wet", emerge_wetness)
			submersion_material.set_shader_parameter("sim_time", time)


func sync_surface() -> void:
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	var time: float = state.sim_time
	local_height = state.elevation_at(site, time)
	contact = 0.0
	overflow = 0.0
	wetness = 0.0
	var mist_level: float = 0.0
	var since_crest: float = -100.0
	var stored_water: float = 0.0
	if state.tsunami.active:
		var direction: Vector2 = state.tsunami.direction()
		var along: float = minf(HALF_SIZE.x / maxf(0.001, absf(direction.x)),
			HALF_SIZE.y / maxf(0.001, absf(direction.y)))
		var lip: Vector2 = site - direction * (along + 1.2)
		var sample: Vector4 = state.surface_and_velocity_at(lip, time)
		var signed_dist: float = state.tsunami.signed_distance(lip, time)
		var at_crest: float = time + signed_dist / state.tsunami.speed
		var peak: float = state.elevation_at(lip, at_crest)
		since_crest = time - at_crest
		stored_water = smoothstep(DECK_Y - 0.23, DECK_Y + 1.0, peak)
		var hold_end: float = state.tsunami.surge_duration + state.tsunami.width / state.tsunami.speed
		var residual: float = smoothstep(-0.5, 4.0, since_crest) \
			* (1.0 - smoothstep(hold_end + 8.0, hold_end + 42.0, since_crest))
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
	_sync_submersion_overlay(time, since_crest, stored_water)
