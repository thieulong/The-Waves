extends RefCounted

const WOOD := preload("res://the_waves/shaders/ship_timber.gdshader")
const SHIP_FILM := preload("res://the_waves/shaders/ship_film.gdshader")
const DROPLETS := preload("res://the_waves/water/impact_droplets.gd")
const FABRIC_COLOR := preload("res://the_waves/assets/pbr/Fabric030_Color.jpg")
const FABRIC_NORMAL := preload("res://the_waves/assets/pbr/Fabric030_NormalGL.jpg")
const DECK_LAYER := 2

# z, half beam. Negative z is the bow.
const SECTIONS := [
	Vector2(-30.4, 0.18), Vector2(-27.9, 2.4), Vector2(-24.0, 4.58), Vector2(-19.5, 6.53),
	Vector2(-12.0, 7.29), Vector2(0.0, 7.48), Vector2(12.0, 7.31), Vector2(20.0, 6.65),
	Vector2(25.9, 5.47), Vector2(29.1, 4.34), Vector2(29.7, 0.14),
]
const STRAKES := [Vector2(-7.95, 0.21), Vector2(-7.1, 0.63), Vector2(-5.55, 0.86),
	Vector2(-3.60, 0.97), Vector2(-1.75, 1.04), Vector2(-0.34, 1.02), Vector2(0.0, 1.0)]

const FORECASTLE_Y := 1.45
const FORECASTLE_Z := -21.2
const QUARTERDECK_Y := 2.45
const QUARTERDECK_Z := 15.8
const CABIN_FRONT_Z := 16.65
const CABIN_BACK_Z := 27.4

const SAIL_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 sail_tint : source_color = vec4(0.86, 0.81, 0.71, 1.0);
uniform sampler2D cloth_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float voyage_time = 0.0;
uniform float storm_wind = 0.25;
uniform float wet_amount = 0.0;
varying vec2 sail_uv;
varying float billow_shade;

void vertex() {
	sail_uv = UV;
	// UV.y = 0 at top yardarm (anchored), UV.y = 1 at bottom clew/foot.
	// UV.x = 0..1 across width.
	float flex_y = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265);
	float flex_x = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	float edge_flutter = smoothstep(0.15, 1.0, UV.y) * (0.28 + 0.72 * flex_x);
	float wind_strength = 0.35 + storm_wind * 1.45;
	float gust = sin(voyage_time * (1.7 + storm_wind * 2.2) + VERTEX.x * 0.42 + VERTEX.y * 0.28);
	float ripple = sin(voyage_time * (4.1 + storm_wind * 3.6) - UV.y * 7.5 + UV.x * 5.2);
	float luff = cos(voyage_time * (2.6 + storm_wind * 2.8) + UV.x * 9.0 - UV.y * 4.0);
	float belly = flex_y * (0.35 + 0.65 * flex_x) * (0.24 + storm_wind * 0.52);
	float displace = belly + edge_flutter * (gust * 0.16 + ripple * 0.065 + luff * 0.045) * wind_strength;
	VERTEX += NORMAL * displace;
	billow_shade = clamp(flex_y * flex_x * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 uv = sail_uv * vec2(4.5, 3.2);
	vec3 cloth = texture(cloth_color, uv).rgb;
	float cloth_val = dot(cloth, vec3(0.213, 0.715, 0.072));
	// Vertical stitched canvas cloth panels + horizontal reef-point bands.
	float panel = fract(sail_uv.x * 9.0);
	float seam = 1.0 - smoothstep(0.015, 0.045, min(panel, 1.0 - panel));
	float reef_band = 1.0 - smoothstep(0.012, 0.032, abs(fract(sail_uv.y * 3.0 + 0.15) - 0.5));
	float edge_wear = smoothstep(0.68, 1.0, sail_uv.y) * 0.18 + (1.0 - smoothstep(0.0, 0.10, min(sail_uv.x, 1.0 - sail_uv.x))) * 0.14;
	vec3 tone = sail_tint.rgb * (0.68 + 0.56 * cloth_val) * (1.0 - seam * 0.16 - reef_band * 0.10 - edge_wear);
	// Subtle darkening when soaked by storm rain/spray.
	tone = mix(tone, tone * 0.66, wet_amount * 0.65);
	ALBEDO = tone;
	ROUGHNESS = mix(0.88, 0.58, wet_amount * 0.55);
	SPECULAR = mix(0.12, 0.28, wet_amount * 0.5);
	BACKLIGHT = tone * 0.34;
	NORMAL_MAP = texture(cloth_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.48;
}
"""

var vessel: Node3D
var deck_finish: ShaderMaterial
var film_finish: ShaderMaterial
var sail_finish: ShaderMaterial
var ensign_finish: ShaderMaterial
var deck_film: MeshInstance3D
var spray: Array[MultiMeshInstance3D] = []
var lantern_pivots: Array[Node3D] = []
var lantern_phases: PackedFloat32Array = PackedFloat32Array()
var quay_root: Node3D


func build(root: Node3D) -> void:
	vessel = root
	deck_finish = wood(Color("#7c5d45"), 1)
	var dark_hull := wood(Color("#4a3326"), 2)
	var beam := wood(Color("#4c3325"))
	var trim := wood(Color("#694a38"))
	var cabin_wood := wood(Color("#5c3d2c"), 1)
	var bulwark_inner := wood(Color("#6f4430"))
	var steel := solid(Color("#3a3934"), 0.56, 0.72)
	var brass := solid(Color("#b58c44"), 0.34, 0.82)
	var gold_trim := solid(Color("#c49a4c"), 0.44, 0.55)
	var rope_mat := solid(Color("#7d6d54"), 0.92)
	var cord_mat := solid(Color("#463d33"), 0.94)
	var lamp_glass := solid(Color("#f4c274"), 0.26)
	lamp_glass.emission_enabled = true
	lamp_glass.emission = Color("#ffac4c")
	lamp_glass.emission_energy_multiplier = 3.2

	sail_finish = make_sail_material(Color("#dfd6c3"))
	ensign_finish = make_sail_material(Color("#8c2d28"))

	build_hull_and_bulwarks(dark_hull, beam, trim, bulwark_inner, gold_trim)
	build_main_deck()
	build_forecastle(beam, trim, bulwark_inner, steel, rope_mat, brass)
	build_stern_cabin(beam, trim, cabin_wood, steel, brass, lamp_glass)
	build_quarterdeck(beam, trim, bulwark_inner, steel, brass, lamp_glass)
	build_bowsprit(beam, trim, gold_trim, cord_mat)
	build_rigging_and_sails(beam, trim, steel, cord_mat, lamp_glass)
	build_berth_fittings(beam, steel)
	build_deck_fittings(beam, trim, steel, brass, rope_mat)
	build_quay_pilings(dark_hull, beam, steel)
	build_water_effects()
	_optimize_detail_meshes()


func _optimize_detail_meshes() -> void:
	var stack: Array[Node] = []
	stack.append(vessel)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node
			if mi.mesh != null:
				var sz: Vector3 = mi.mesh.get_aabb().size
				var max_ext: float = maxf(sz.x, maxf(sz.y, sz.z))
				if max_ext < 2.8 or (mi.get_parent() != null and mi.get_parent().name == "WestBankQuayPilings"):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if max_ext < 2.2:
					mi.visibility_range_end = 360.0
		for child: Node in node.get_children():
			stack.append(child)


func make_sail_material(tint: Color) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SAIL_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("sail_tint", tint)
	mat.set_shader_parameter("cloth_color", FABRIC_COLOR)
	mat.set_shader_parameter("cloth_normal", FABRIC_NORMAL)
	return mat


func half_beam_at(z: float) -> float:
	if z <= SECTIONS[0].x:
		return SECTIONS[0].y
	if z >= SECTIONS[SECTIONS.size() - 1].x:
		return SECTIONS[SECTIONS.size() - 1].y
	for i: int in range(SECTIONS.size() - 1):
		var a: Vector2 = SECTIONS[i]
		var b: Vector2 = SECTIONS[i + 1]
		if z >= a.x and z <= b.x:
			var t: float = (z - a.x) / maxf(b.x - a.x, 0.001)
			return lerpf(a.y, b.y, t)
	return 7.4


func hull_point(section: int, strake: int, side: float) -> Vector3:
	var cross: Vector2 = SECTIONS[section]
	var level: Vector2 = STRAKES[strake]
	var sheer: float = 0.36 * smoothstep(15.0, 26.5, absf(cross.x))
	var draft_length: float = cross.x * lerpf(0.78, 1.0, (level.x + 7.95) / 7.95)
	return Vector3(side * cross.y * level.y, level.x + sheer, draft_length)


func build_hull_and_bulwarks(dark_hull: ShaderMaterial, beam: ShaderMaterial, trim: ShaderMaterial,
		bulwark_inner: ShaderMaterial, gold_trim: StandardMaterial3D) -> void:
	# Main curved wooden hull loft.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(dark_hull)
	for side: float in [-1.0, 1.0]:
		for ring: int in range(STRAKES.size() - 1):
			for index: int in range(SECTIONS.size() - 1):
				var a: Vector3 = hull_point(index, ring, side)
				var b: Vector3 = hull_point(index + 1, ring, side)
				var c: Vector3 = hull_point(index + 1, ring + 1, side)
				var d: Vector3 = hull_point(index, ring + 1, side)
				var previous: int = maxi(0, index - 1)
				var next: int = mini(SECTIONS.size() - 1, index + 2)
				for segment: int in range(4):
					var start: float = segment * 0.25
					var end: float = start + 0.25
					var bottom_before: Vector3 = hull_point(previous, ring, side)
					var bottom_after: Vector3 = hull_point(next, ring, side)
					var top_before: Vector3 = hull_point(previous, ring + 1, side)
					var top_after: Vector3 = hull_point(next, ring + 1, side)
					quad(surface, a.cubic_interpolate(b, bottom_before, bottom_after, start),
						a.cubic_interpolate(b, bottom_before, bottom_after, end),
						d.cubic_interpolate(c, top_before, top_after, end),
						d.cubic_interpolate(c, top_before, top_after, start), side < 0.0)
	for end_idx: int in [0, SECTIONS.size() - 1]:
		for ring: int in range(STRAKES.size() - 1):
			var a: Vector3 = hull_point(end_idx, ring, -1.0)
			var b: Vector3 = hull_point(end_idx, ring, 1.0)
			var c: Vector3 = hull_point(end_idx, ring + 1, 1.0)
			var d: Vector3 = hull_point(end_idx, ring + 1, -1.0)
			quad(surface, a, b, c, d, end_idx == 0)
	surface.generate_normals()
	mesh_node(surface.commit())

	# Raised timber wales (rubbing strakes) along the hull exterior.
	var wales := SurfaceTool.new()
	wales.begin(Mesh.PRIMITIVE_TRIANGLES)
	wales.set_material(trim)
	for side: float in [-1.0, 1.0]:
		for i: int in range(SECTIONS.size() - 1):
			for strake: int in [3, 5, 6]:
				var a: Vector3 = hull_point(i, strake, side) + Vector3.RIGHT * side * 0.04
				var b: Vector3 = hull_point(i + 1, strake, side) + Vector3.RIGHT * side * 0.04
				add_beam_to_surface(wales, a, b, Vector2(0.22, 0.14))
	wales.generate_normals()
	mesh_node(wales.commit())

	# Solid curved wooden waist bulwarks (port & starboard) + gunwale rail + inner stanchions.
	var outer_bulwark := SurfaceTool.new()
	outer_bulwark.begin(Mesh.PRIMITIVE_TRIANGLES)
	outer_bulwark.set_material(dark_hull)
	var inner_bulwark := SurfaceTool.new()
	inner_bulwark.begin(Mesh.PRIMITIVE_TRIANGLES)
	inner_bulwark.set_material(bulwark_inner)
	var rail_surf := SurfaceTool.new()
	rail_surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	rail_surf.set_material(beam)

	var bulwark_zs: Array[float] = [-29.0, -26.5, -24.0, -21.2, -18.5, -14.0, -8.0, 0.0, 8.0, 14.0, 15.8, 20.0, 24.5, 27.8]
	for side: float in [-1.0, 1.0]:
		for i: int in range(bulwark_zs.size() - 1):
			var z0: float = bulwark_zs[i]
			var z1: float = bulwark_zs[i + 1]
			var h0: float = bulwark_top_y(z0)
			var h1: float = bulwark_top_y(z1)
			var w0_out: float = maxf(half_beam_at(z0) - 0.02, 0.35)
			var w1_out: float = maxf(half_beam_at(z1) - 0.02, 0.35)
			var w0_in: float = maxf(w0_out - 0.24, 0.18)
			var w1_in: float = maxf(w1_out - 0.24, 0.18)
			var y0_bot: float = -0.15
			var y1_bot: float = -0.15
			# Outer bulwark face.
			quad(outer_bulwark,
				Vector3(side * w0_out, y0_bot, z0), Vector3(side * w1_out, y1_bot, z1),
				Vector3(side * w1_out, h1, z1), Vector3(side * w0_out, h0, z0), side < 0.0)
			# Inner bulwark face.
			quad(inner_bulwark,
				Vector3(side * w0_in, y0_bot, z0), Vector3(side * w1_in, y1_bot, z1),
				Vector3(side * w1_in, h1, z1), Vector3(side * w0_in, h0, z0), side > 0.0)
			# Cap rail along the top of the bulwark.
			var rail_a := Vector3(side * (w0_out - 0.12), h0 + 0.05, z0)
			var rail_b := Vector3(side * (w1_out - 0.12), h1 + 0.05, z1)
			add_beam_to_surface(rail_surf, rail_a, rail_b, Vector2(0.32, 0.13))

			# Solid waist/forecastle/quarterdeck perimeter collision.
			var mid_x: float = side * (w0_in + w1_in) * 0.5
			var mid_z: float = (z0 + z1) * 0.5
			var top_mid: float = maxf(h0, h1)
			var seg_vec := Vector3(side * (w1_in - w0_in), 0.0, z1 - z0)
			var seg_len: float = seg_vec.length()
			if seg_len > 0.05:
				var col_height: float = top_mid + 0.25
				var col_shape := BoxShape3D.new()
				col_shape.size = Vector3(0.28, col_height, seg_len + 0.14)
				collision(Transform3D(Basis.looking_at(seg_vec.normalized()),
					Vector3(mid_x, col_height * 0.5 - 0.1, mid_z)), col_shape)

		# Inner bulwark timber stanchions / knees along the waist.
		for sz: float in [-16.5, -13.5, -10.5, -7.5, -4.5, -1.5, 1.5, 4.5, 7.5, 10.5, 13.5]:
			var sx: float = side * (half_beam_at(sz) - 0.30)
			add_beam_to_surface(rail_surf, Vector3(sx, 0.0, sz), Vector3(sx, 1.12, sz), Vector2(0.14, 0.16))

		# Exterior wooden channels (chainplate ledges) for fore, main, and mizzen shrouds.
		for ch_cfg: Array in [[-15.0, 4.6, 0.05], [2.3, 5.4, 0.05], [18.0, 3.6, 1.85]]:
			var cz: float = ch_cfg[0]
			var clen: float = ch_cfg[1]
			var cy: float = ch_cfg[2]
			var cx: float = side * (half_beam_at(cz) + 0.32)
			box(Vector3(cx, cy, cz), Vector3(0.68, 0.16, clen), beam)

	outer_bulwark.generate_normals()
	mesh_node(outer_bulwark.commit())
	inner_bulwark.generate_normals()
	mesh_node(inner_bulwark.commit())
	rail_surf.generate_normals()
	mesh_node(rail_surf.commit())

	# Decorative gold sheer molding line beneath the gunwale (Image 6 & 7).
	for side: float in [-1.0, 1.0]:
		for i: int in range(2, SECTIONS.size() - 2):
			var a: Vector2 = SECTIONS[i]
			var b: Vector2 = SECTIONS[i + 1]
			var p0 := Vector3(side * (a.y + 0.03), bulwark_top_y(a.x) - 0.10, a.x)
			var p1 := Vector3(side * (b.y + 0.03), bulwark_top_y(b.x) - 0.10, b.x)
			beam_between(p0, p1, Vector2(0.08, 0.08), gold_trim)


func bulwark_top_y(z: float) -> float:
	if z <= FORECASTLE_Z:
		return FORECASTLE_Y + 1.02 + 0.18 * smoothstep(-24.0, -29.0, z)
	if z >= QUARTERDECK_Z:
		return QUARTERDECK_Y + 1.08 + 0.14 * smoothstep(23.0, 28.0, z)
	return 1.14


func build_main_deck() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(SECTIONS.size() - 1):
		var a: Vector2 = SECTIONS[i]
		var b: Vector2 = SECTIONS[i + 1]
		quad(surface, Vector3(-a.y, 0.0, a.x), Vector3(a.y, 0.0, a.x),
			Vector3(b.y, 0.0, b.x), Vector3(-b.y, 0.0, b.x), false)
	surface.generate_normals()
	var deck: ArrayMesh = surface.commit()
	mesh_node(deck)
	var floor_shape: ConcavePolygonShape3D = deck.create_trimesh_shape()
	floor_shape.backface_collision = true
	collision(Transform3D.IDENTITY, floor_shape)


func build_forecastle(beam: ShaderMaterial, trim: ShaderMaterial, bulwark_inner: ShaderMaterial,
		steel: StandardMaterial3D, rope_mat: StandardMaterial3D, brass: StandardMaterial3D) -> void:
	# Raised wooden forecastle deck at y = FORECASTLE_Y (1.45 m), from z = -21.2 to -29.4.
	var fc_zs: Array[float] = [-29.4, -27.9, -25.8, -24.0, FORECASTLE_Z]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(fc_zs.size() - 1):
		var z0: float = fc_zs[i]
		var z1: float = fc_zs[i + 1]
		var w0: float = maxf(half_beam_at(z0) - 0.10, 0.22)
		var w1: float = maxf(half_beam_at(z1) - 0.10, 0.22)
		quad(surface, Vector3(-w0, FORECASTLE_Y, z0), Vector3(w0, FORECASTLE_Y, z0),
			Vector3(w1, FORECASTLE_Y, z1), Vector3(-w1, FORECASTLE_Y, z1), false)
	surface.generate_normals()
	var fc_mesh: ArrayMesh = surface.commit()
	mesh_node(fc_mesh)
	var fc_shape: ConcavePolygonShape3D = fc_mesh.create_trimesh_shape()
	fc_shape.backface_collision = true
	collision(Transform3D.IDENTITY, fc_shape)

	# Break of the forecastle bulkhead at z = -21.2 (leave stair openings at x = +/-3.15 clear of collision).
	var fc_w: float = half_beam_at(FORECASTLE_Z) - 0.18
	box(Vector3(0.0, FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18), Vector3(fc_w * 2.0, FORECASTLE_Y, 0.24), bulwark_inner, false)
	box(Vector3(0.0, FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18), Vector3(4.5, FORECASTLE_Y, 0.24), bulwark_inner, true, false)
	for side: float in [-1.0, 1.0]:
		var outer_w: float = maxf(fc_w - 4.05, 0.3)
		box(Vector3(side * (4.05 + outer_w * 0.5), FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18),
			Vector3(outer_w, FORECASTLE_Y, 0.24), bulwark_inner, true, false)
	# Decorative cap rail along the break of the forecastle (open at twin stair landings x = +/-3.15).
	box(Vector3(0.0, FORECASTLE_Y + 0.52, FORECASTLE_Z + 0.08), Vector3(4.3, 0.12, 0.16), beam)
	box(Vector3(0.0, FORECASTLE_Y + 0.96, FORECASTLE_Z + 0.08), Vector3(4.3, 0.14, 0.18), trim, true)
	for bx: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		box(Vector3(bx, FORECASTLE_Y + 0.48, FORECASTLE_Z + 0.08), Vector3(0.11, 0.96, 0.11), beam)

	# Ship's brass bell in a carved wooden belfry at center of the forecastle break.
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 0.42, FORECASTLE_Y + 1.42, FORECASTLE_Z + 0.08), Vector3(0.11, 0.92, 0.11), beam)
	box(Vector3(0.0, FORECASTLE_Y + 1.92, FORECASTLE_Z + 0.08), Vector3(1.12, 0.14, 0.42), trim)
	timber_between(Vector3(0.0, FORECASTLE_Y + 1.40, FORECASTLE_Z + 0.08),
		Vector3(0.0, FORECASTLE_Y + 1.82, FORECASTLE_Z + 0.08), 0.20, 0.08, brass)

	# Twin walkable wooden companionway stairs up to the forecastle (port & starboard).
	for side: float in [-1.0, 1.0]:
		build_stairway(side * 3.15, -18.0, FORECASTLE_Z, 0.0, FORECASTLE_Y, 1.38, 7, beam, trim)
		# Anchor catheads projecting forward-outward from the forecastle bow.
		var cat_a := Vector3(side * 3.1, FORECASTLE_Y + 0.48, -25.2)
		var cat_b := Vector3(side * 5.2, FORECASTLE_Y + 0.95, -27.2)
		beam_between(cat_a, cat_b, Vector2(0.28, 0.28), beam)

	# Bow safety collision barrier near the narrow stempost tip.
	box(Vector3(0.0, FORECASTLE_Y + 0.65, -28.6), Vector3(3.6, 1.30, 0.26), beam, true, false)

	# Wooden anchor windlass on the forecastle deck.
	timber_between(Vector3(-1.35, FORECASTLE_Y + 0.58, -24.2), Vector3(1.35, FORECASTLE_Y + 0.58, -24.2), 0.26, 0.26, trim)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 1.45, FORECASTLE_Y + 0.46, -24.2), Vector3(0.24, 0.92, 0.48), beam, true)
		for wrap_i: int in range(3):
			var wrap := TorusMesh.new()
			wrap.inner_radius = 0.24
			wrap.outer_radius = 0.30
			wrap.rings = 14
			wrap.ring_segments = 8
			wrap.material = rope_mat
			var wn := mesh_node(wrap)
			wn.position = Vector3(side * (0.45 + wrap_i * 0.14), FORECASTLE_Y + 0.58, -24.2)
			wn.rotation.z = PI * 0.5


func build_stern_cabin(beam: ShaderMaterial, trim: ShaderMaterial, cabin_wood: ShaderMaterial,
		steel: StandardMaterial3D, brass: StandardMaterial3D, lamp_glass: StandardMaterial3D) -> void:
	# Enterable cozy Captain's Cabin tucked directly beneath the raised stern quarterdeck!
	# Floor is main deck y = 0.0, ceiling is underside of quarterdeck y = QUARTERDECK_Y (2.45 m).
	var glass_pane := StandardMaterial3D.new()
	glass_pane.albedo_color = Color(0.76, 0.85, 0.88, 0.24)
	glass_pane.roughness = 0.14
	glass_pane.metallic = 0.08
	glass_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var parchment := solid(Color("#d8c8a2"), 0.88)
	var wool_blanket := solid(Color("#54322e"), 0.92)
	var pillow_mat := solid(Color("#cfc4ae"), 0.90)

	# Forward cabin bulkhead at z = CABIN_FRONT_Z (16.2) with WIDE OPEN CENTRAL DOORWAY (x = -1.18..+1.18).
	var front_half: float = half_beam_at(CABIN_FRONT_Z) - 0.18
	for side: float in [-1.0, 1.0]:
		# Left & right bulkhead walls flanking the open doorway.
		var wall_inner: float = 1.18
		var wall_w: float = front_half - wall_inner
		var wall_cx: float = side * (wall_inner + wall_w * 0.5)
		# Lower wall below cabin window (y = 0..0.95).
		box(Vector3(wall_cx, 0.475, CABIN_FRONT_Z), Vector3(wall_w, 0.95, 0.24), cabin_wood, true)
		# Upper wall above cabin window (y = 1.92..2.45).
		box(Vector3(wall_cx, 2.185, CABIN_FRONT_Z), Vector3(wall_w, 0.53, 0.24), cabin_wood, true)
		# Outer & inner window piers around window at x = side * 2.65 (width 1.35 m).
		box(Vector3(side * 1.58, 1.435, CABIN_FRONT_Z), Vector3(0.80, 0.97, 0.24), cabin_wood, true)
		var outer_pier_start: float = 3.32
		var outer_pier_w: float = maxf(front_half - outer_pier_start, 0.4)
		box(Vector3(side * (outer_pier_start + outer_pier_w * 0.5), 1.435, CABIN_FRONT_Z),
			Vector3(outer_pier_w, 0.97, 0.24), cabin_wood, true)
		# Mullioned cabin bulkhead window pane + crossbars.
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(1.34, 0.96, 0.04), glass_pane)
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(1.36, 0.055, 0.09), trim)
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(0.055, 0.96, 0.09), trim)
		# Doorframe jambs + open paneled wooden doors swung inward (105 deg) so player walks straight in!
		box(Vector3(side * 1.18, 1.12, CABIN_FRONT_Z), Vector3(0.14, 2.24, 0.30), beam)
		var door_pivot := Vector3(side * 1.12, 1.06, CABIN_FRONT_Z + 0.14)
		var door_angle: float = side * deg_to_rad(72.0)
		var door_basis := Basis(Vector3.UP, door_angle)
		box(door_pivot + door_basis * Vector3(-side * 0.52, 0.0, 0.0), Vector3(1.04, 2.08, 0.08), trim, false, true, door_basis)
		box(door_pivot + door_basis * Vector3(-side * 0.88, 0.0, -0.05), Vector3(0.07, 0.07, 0.09), brass, false, true, door_basis)

	# Doorway header lintel (y = 2.18..2.45) — plenty of headroom for standing player (eye 1.65m, capsule 1.8m).
	box(Vector3(0.0, 2.315, CABIN_FRONT_Z), Vector3(2.50, 0.27, 0.30), beam)

	# Cabin ceiling (underside of quarterdeck) + warm overhead oak deckhead beams & knees.
	var ceil_zs: Array[float] = [CABIN_FRONT_Z, 19.5, 22.8, 25.6, CABIN_BACK_Z]
	for z_beam: float in [17.4, 19.4, 21.4, 23.4, 25.4]:
		var bw: float = (half_beam_at(z_beam) - 0.35) * 2.0
		box(Vector3(0.0, QUARTERDECK_Y - 0.13, z_beam), Vector3(bw, 0.22, 0.22), beam)
		for side: float in [-1.0, 1.0]:
			var kx: float = side * (bw * 0.5 - 0.15)
			beam_between(Vector3(kx, QUARTERDECK_Y - 0.85, z_beam), Vector3(kx - side * 0.65, QUARTERDECK_Y - 0.18, z_beam),
				Vector2(0.14, 0.16), trim)

	# Port & starboard interior cabin walls with rear quarter gallery windows (z = 23.2..26.8).
	for side: float in [-1.0, 1.0]:
		for i: int in range(ceil_zs.size() - 1):
			var z0: float = ceil_zs[i]
			var z1: float = ceil_zs[i + 1]
			var x0: float = side * (half_beam_at(z0) - 0.30)
			var x1: float = side * (half_beam_at(z1) - 0.30)
			var mid := Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
			var dir := Vector3(x1 - x0, 0.0, z1 - z0)
			var seg_len: float = dir.length()
			var rot := Basis.looking_at(dir.normalized())
			# Wainscoting lower wall (always solid) + upper wall (windowed in aft bay).
			if z0 >= 22.7:
				box(mid + Vector3(0, 0.48, 0), Vector3(0.18, 0.96, seg_len + 0.08), cabin_wood, true, true, rot)
				box(mid + Vector3(0, 2.22, 0), Vector3(0.18, 0.46, seg_len + 0.08), cabin_wood, true, true, rot)
				box(mid + Vector3(0, 1.48, 0), Vector3(0.05, 1.04, seg_len), glass_pane, false, true, rot)
				box(mid + Vector3(0, 1.48, 0), Vector3(0.09, 0.05, seg_len), trim, false, true, rot)
			else:
				box(mid + Vector3(0, 1.22, 0), Vector3(0.18, 2.44, seg_len + 0.08), cabin_wood, true, true, rot)

	# Aft Panoramic Stern Gallery Windows (z = CABIN_BACK_Z = 27.4) looking out over the river & wave!
	var stern_w: float = (half_beam_at(CABIN_BACK_Z) - 0.25) * 2.0
	# Lower transom woodwork + built-in stern window seat.
	box(Vector3(0.0, 0.46, CABIN_BACK_Z), Vector3(stern_w, 0.92, 0.28), cabin_wood, true)
	box(Vector3(0.0, 0.48, CABIN_BACK_Z - 0.42), Vector3(stern_w - 0.8, 0.10, 0.62), trim, true)
	box(Vector3(0.0, 2.26, CABIN_BACK_Z), Vector3(stern_w, 0.38, 0.28), beam, true)
	# 5 panoramic stern gallery glass panes with carved wooden mullions (Image 7).
	box(Vector3(0.0, 1.50, CABIN_BACK_Z), Vector3(stern_w - 0.4, 1.16, 0.05), glass_pane)
	box(Vector3(0.0, 1.50, CABIN_BACK_Z), Vector3(stern_w - 0.2, 0.06, 0.14), trim)
	for m_i: int in range(6):
		var mx: float = lerpf(-stern_w * 0.48, stern_w * 0.48, float(m_i) / 5.0)
		box(Vector3(mx, 1.50, CABIN_BACK_Z), Vector3(0.11, 1.20, 0.18), beam)
	# Solid collision across the stern gallery glass so player can stand right at the window safely.
	box(Vector3(0.0, 1.30, CABIN_BACK_Z - 0.05), Vector3(stern_w, 2.40, 0.20), beam, true, false)

	# Cozy Captain's Cabin Interior Furnishings:
	# 1) Warm swinging brass lantern hanging from central overhead beam.
	add_swinging_lantern(Vector3(0.0, QUARTERDECK_Y - 0.16, 21.4), brass, lamp_glass, true, 0.85)

	# 2) Wooden Chart Table (center-aft, leaving wide side walkways to the stern windows).
	var tbl := Vector3(0.0, 0.0, 23.0)
	box(tbl + Vector3(0.0, 0.82, 0.0), Vector3(1.88, 0.09, 1.12), trim, true)
	for lx: float in [-0.82, 0.82]:
		for lz: float in [-0.44, 0.44]:
			box(tbl + Vector3(lx, 0.40, lz), Vector3(0.10, 0.80, 0.10), beam)
	# Unrolled parchment sea chart + rolled scroll + brass dividers + warm brass desk lamp.
	box(tbl + Vector3(-0.08, 0.875, 0.02), Vector3(1.18, 0.014, 0.78), parchment)
	timber_between(tbl + Vector3(0.56, 0.90, -0.34), tbl + Vector3(0.56, 0.90, 0.36), 0.042, 0.042, parchment)
	timber_between(tbl + Vector3(-0.62, 0.87, -0.32), tbl + Vector3(-0.62, 1.16, -0.32), 0.065, 0.045, brass)
	timber_between(tbl + Vector3(-0.62, 1.00, -0.32), tbl + Vector3(-0.62, 1.13, -0.32), 0.052, 0.048, lamp_glass)

	# 3) Captain's wooden chair tucked neatly behind the chart table.
	var ch := Vector3(0.0, 0.0, 24.05)
	box(ch + Vector3(0.0, 0.46, 0.0), Vector3(0.58, 0.07, 0.54), trim, true)
	box(ch + Vector3(0.0, 0.82, 0.24), Vector3(0.58, 0.68, 0.07), beam)
	for cx: float in [-0.24, 0.24]:
		for cz: float in [-0.22, 0.22]:
			box(ch + Vector3(cx, 0.23, cz), Vector3(0.06, 0.46, 0.06), beam)

	# 4) Iron-bound oak sea chest on port side.
	var chest := Vector3(-3.55, 0.0, 19.6)
	box(chest + Vector3(0.0, 0.36, 0.0), Vector3(1.12, 0.72, 0.78), beam, true)
	for band_x: float in [-0.38, 0.38]:
		box(chest + Vector3(band_x, 0.37, 0.0), Vector3(0.06, 0.75, 0.81), steel)
	box(chest + Vector3(0.0, 0.46, 0.40), Vector3(0.14, 0.16, 0.04), brass)

	# 5) Built-in captain's wooden bunk / settee on starboard side.
	var bunk := Vector3(3.65, 0.0, 20.3)
	box(bunk + Vector3(0.0, 0.28, 0.0), Vector3(1.18, 0.56, 2.25), beam, true)
	box(bunk + Vector3(0.0, 0.62, 0.0), Vector3(1.10, 0.16, 2.12), wool_blanket)
	box(bunk + Vector3(0.0, 0.74, -0.78), Vector3(0.84, 0.15, 0.44), pillow_mat)

	# 6) Navigation cabinet / bookshelf against port forward bulkhead.
	var cab := Vector3(-3.75, 0.0, 16.72)
	box(cab + Vector3(0.0, 0.92, 0.0), Vector3(1.42, 1.84, 0.48), beam, true)
	for shelf_y: float in [0.55, 1.05, 1.50]:
		box(cab + Vector3(0.0, shelf_y, 0.04), Vector3(1.30, 0.06, 0.44), trim)


func build_quarterdeck(beam: ShaderMaterial, trim: ShaderMaterial, bulwark_inner: ShaderMaterial,
		steel: StandardMaterial3D, brass: StandardMaterial3D, lamp_glass: StandardMaterial3D) -> void:
	# Raised Stern Quarterdeck / Poop Deck at y = QUARTERDECK_Y (2.45 m), from z = 15.8 to 28.4.
	var qd_zs: Array[float] = [QUARTERDECK_Z, 19.0, 22.5, 25.9, 28.4]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(qd_zs.size() - 1):
		var z0: float = qd_zs[i]
		var z1: float = qd_zs[i + 1]
		var w0: float = maxf(half_beam_at(z0) - 0.10, 0.4)
		var w1: float = maxf(half_beam_at(z1) - 0.10, 0.4)
		quad(surface, Vector3(-w0, QUARTERDECK_Y, z0), Vector3(w0, QUARTERDECK_Y, z0),
			Vector3(w1, QUARTERDECK_Y, z1), Vector3(-w1, QUARTERDECK_Y, z1), false)
	surface.generate_normals()
	var qd_mesh: ArrayMesh = surface.commit()
	mesh_node(qd_mesh)
	var qd_shape: ConcavePolygonShape3D = qd_mesh.create_trimesh_shape()
	qd_shape.backface_collision = true
	collision(Transform3D.IDENTITY, qd_shape)

	# Forward quarterdeck safety balustrade (x = -3.3..+3.3), leaving twin stair landings at x = +/-4.25 wide open!
	box(Vector3(0.0, QUARTERDECK_Y + 0.96, QUARTERDECK_Z + 0.12), Vector3(6.6, 0.14, 0.18), trim, true)
	box(Vector3(0.0, QUARTERDECK_Y + 0.50, QUARTERDECK_Z + 0.12), Vector3(6.6, 0.09, 0.12), beam)
	for bx: float in [-3.2, -2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4, 3.2]:
		box(Vector3(bx, QUARTERDECK_Y + 0.48, QUARTERDECK_Z + 0.12), Vector3(0.10, 0.96, 0.10), beam)

	# Aft Stern Taffrail wrapping the back of the quarterdeck (z = 28.2).
	var aft_w: float = (half_beam_at(28.2) - 0.22) * 2.0
	box(Vector3(0.0, QUARTERDECK_Y + 0.52, 28.2), Vector3(aft_w, 1.04, 0.26), bulwark_inner, true)
	box(Vector3(0.0, QUARTERDECK_Y + 1.08, 28.2), Vector3(aft_w + 0.22, 0.15, 0.34), trim)

	# Twin walkable wooden stairways up to the raised stern quarterdeck (port & starboard).
	for side: float in [-1.0, 1.0]:
		build_stairway(side * 4.25, 10.6, QUARTERDECK_Z, 0.0, QUARTERDECK_Y, 1.42, 10, beam, trim)
		# Swinging warm brass lanterns hanging from the quarterdeck overhang framing the cabin doorway!
		add_swinging_lantern(Vector3(side * 2.25, QUARTERDECK_Y - 0.06, QUARTERDECK_Z + 0.15),
			steel, lamp_glass, side > 0.0, 0.72)

	# Ornate Wooden Ship's Wheel at the helm (z = 22.8, x = 0.0).
	var wheel_base := Vector3(0.0, QUARTERDECK_Y, 22.8)
	for wz: float in [-0.36, 0.36]:
		box(wheel_base + Vector3(0.0, 0.58, wz), Vector3(0.24, 1.16, 0.16), beam, true)
	timber_between(wheel_base + Vector3(0.0, 1.06, -0.44), wheel_base + Vector3(0.0, 1.06, 0.44), 0.15, 0.15, trim)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.64
	rim.outer_radius = 0.72
	rim.rings = 20
	rim.ring_segments = 10
	rim.material = trim
	var rim_node := mesh_node(rim)
	rim_node.position = wheel_base + Vector3(0.0, 1.06, 0.44)
	rim_node.rotation.x = PI * 0.5
	for spoke: int in range(8):
		var ang: float = float(spoke) * PI * 0.25
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		timber_between(wheel_base + Vector3(0.0, 1.06, 0.44) + dir * 0.10,
			wheel_base + Vector3(0.0, 1.06, 0.44) + dir * 0.88, 0.026, 0.022, trim)
	# Brass hub cap on wheel.
	timber_between(wheel_base + Vector3(0.0, 1.06, 0.42), wheel_base + Vector3(0.0, 1.06, 0.54), 0.11, 0.09, brass)

	# Brass & Oak Binnacle compass stand directly ahead of the ship's wheel (z = 21.4).
	var bin := Vector3(0.0, QUARTERDECK_Y, 21.4)
	box(bin + Vector3(0.0, 0.50, 0.0), Vector3(0.46, 1.00, 0.42), beam, true)
	timber_between(bin + Vector3(0.0, 1.00, 0.0), bin + Vector3(0.0, 1.24, 0.0), 0.18, 0.14, brass)
	box(bin + Vector3(0.0, 1.12, 0.14), Vector3(0.14, 0.11, 0.05), lamp_glass)

	# Stern Ensign Flagstaff + gently fluttering maritime ensign.
	var flag_base := Vector3(0.0, QUARTERDECK_Y + 0.95, 28.2)
	var flag_top := Vector3(0.0, QUARTERDECK_Y + 5.2, 31.8)
	timber_between(flag_base, flag_top, 0.07, 0.035, trim)
	build_sail_quad(flag_top - Vector3(0.0, 0.15, 0.0), flag_top - Vector3(0.0, 0.15, -2.5),
		flag_top - Vector3(0.0, 1.55, -2.5), flag_top - Vector3(0.0, 1.55, 0.0),
		Vector3.RIGHT, 0.18, 6, 4, ensign_finish)


func build_stairway(center_x: float, z_start: float, z_end: float, y_start: float, y_end: float,
		width: float, steps: int, beam: Material, trim: Material) -> void:
	# Smooth invisible ramp collider for effortless CharacterBody3D climbing/descending!
	var dz: float = z_end - z_start
	var dy: float = y_end - y_start
	var ramp_len: float = sqrt(dz * dz + dy * dy)
	var ramp_mid := Vector3(center_x, (y_start + y_end) * 0.5 - 0.08, (z_start + z_end) * 0.5)
	var ramp_dir := Vector3(0.0, dy, dz).normalized()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(width, 0.12, ramp_len + 0.10)
	collision(Transform3D(Basis.looking_at(ramp_dir), ramp_mid), ramp_shape)

	# Visual timber treads, stringers, and handrails batched cleanly.
	var treads := SurfaceTool.new()
	treads.begin(Mesh.PRIMITIVE_TRIANGLES)
	treads.set_material(trim)
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	rails.set_material(beam)

	var step_dz: float = dz / float(steps)
	var step_dy: float = dy / float(steps)
	for i: int in range(steps):
		var ty: float = y_start + (float(i) + 0.75) * step_dy
		var tz: float = z_start + (float(i) + 0.5) * step_dz
		add_box_to_surface(treads, Vector3(center_x, ty, tz), Vector3(width - 0.12, 0.08, absf(step_dz) + 0.08))

	for side: float in [-1.0, 1.0]:
		var sx: float = center_x + side * (width * 0.5)
		add_beam_to_surface(rails, Vector3(sx, y_start + 0.06, z_start), Vector3(sx, y_end + 0.06, z_end), Vector2(0.11, 0.22))
		add_beam_to_surface(rails, Vector3(sx, y_start + 0.96, z_start), Vector3(sx, y_end + 0.96, z_end), Vector2(0.09, 0.09))
		for post_t: float in [0.0, 0.5, 1.0]:
			var py: float = lerpf(y_start, y_end, post_t)
			var pz: float = lerpf(z_start, z_end, post_t)
			add_beam_to_surface(rails, Vector3(sx, py, pz), Vector3(sx, py + 0.96, pz), Vector2(0.08, 0.08))

	treads.generate_normals()
	mesh_node(treads.commit())
	rails.generate_normals()
	mesh_node(rails.commit())


func build_bowsprit(beam: ShaderMaterial, trim: ShaderMaterial, gold_trim: StandardMaterial3D, cord: StandardMaterial3D) -> void:
	# Ornate angled bowsprit & stepped jib-boom (Images 6 & 7).
	var base := Vector3(0.0, 2.05, -24.5)
	var cap := Vector3(0.0, 5.55, -34.2)
	var tip := Vector3(0.0, 8.85, -42.6)
	timber_between(base, cap, 0.34, 0.22, beam)
	timber_between(cap - Vector3(0.0, 0.18, -1.0), tip, 0.18, 0.09, trim)
	# Bowsprit cap & vertical dolphin striker (martingale).
	box(cap, Vector3(0.46, 0.58, 0.42), beam)
	var striker_tip := Vector3(0.0, 2.45, -33.5)
	timber_between(cap - Vector3(0.0, 0.20, 0.0), striker_tip, 0.09, 0.05, trim)
	# Spritsail yardarm across bowsprit.
	timber_between(Vector3(-4.1, 5.15, -33.6), Vector3(4.1, 5.15, -33.6), 0.11, 0.07, trim)
	# Bobstay & martingale stays.
	timber_between(Vector3(0.0, -1.5, -29.8), cap - Vector3(0.0, 0.2, 0.0), 0.045, 0.045, cord)
	timber_between(Vector3(0.0, -0.4, -30.1), striker_tip, 0.032, 0.032, cord)
	timber_between(striker_tip, tip, 0.028, 0.028, cord)
	# Carved golden-ochre figurehead & curved scroll trailboards at the prow (Image 6).
	timber_between(Vector3(0.0, 0.15, -30.0), Vector3(0.0, 2.25, -31.8), 0.34, 0.22, gold_trim)
	box(Vector3(0.0, 2.38, -32.0), Vector3(0.44, 0.52, 0.56), gold_trim)
	for side: float in [-1.0, 1.0]:
		beam_between(Vector3(side * 1.45, 1.35, -27.8), Vector3(side * 0.26, 1.75, -30.9), Vector2(0.14, 0.26), gold_trim)
		beam_between(Vector3(side * 1.35, 0.72, -28.0), Vector3(side * 0.24, 1.12, -30.7), Vector2(0.10, 0.16), beam)


func build_rigging_and_sails(beam: ShaderMaterial, trim: ShaderMaterial, steel: StandardMaterial3D,
		cord: StandardMaterial3D, lamp_glass: StandardMaterial3D) -> void:
	# 3 Towering Masts: Fore (z=-15.5), Main (z=+1.8), Mizzen (z=+17.5 rising from quarterdeck).
	# Format: [z, base_y, total_height, top_y, course_y, topsail_y, topgallant_y, base_span]
	var masts: Array = [
		[-15.5, 0.0, 25.0, 11.4, 9.6, 15.8, 21.0, 7.6],
		[1.8, 0.0, 29.8, 13.2, 11.0, 18.4, 24.6, 9.2],
		[17.5, QUARTERDECK_Y, 24.2, 12.2, 10.6, 16.4, 20.8, 6.2],
	]

	var rig_surf := SurfaceTool.new()
	rig_surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	rig_surf.set_material(cord)

	for m_idx: int in range(masts.size()):
		var cfg: Array = masts[m_idx]
		var mz: float = cfg[0]
		var base_y: float = cfg[1]
		var top_h: float = cfg[2]
		var platform_y: float = cfg[3]
		var course_y: float = cfg[4]
		var topsail_y: float = cfg[5]
		var tgallant_y: float = cfg[6]
		var span0: float = cfg[7]
		var rake_z: float = 0.75 + float(m_idx) * 0.22

		# Lower mast + topmast + topgallant mast (slight historic aft rake).
		var p_base := Vector3(0.0, base_y, mz)
		var p_plat := Vector3(0.0, platform_y, mz + rake_z * 0.45)
		var p_top := Vector3(0.0, top_h, mz + rake_z)
		timber_between(p_base, p_plat + Vector3(0.0, 1.2, 0.0), 0.36 - m_idx * 0.04, 0.26 - m_idx * 0.03, beam)
		timber_between(p_plat + Vector3(0.0, 0.6, 0.0), p_top, 0.21 - m_idx * 0.02, 0.09, trim)

		# Mast base collision so player walks cleanly around each mast.
		var mast_col := CylinderShape3D.new()
		mast_col.radius = 0.42
		mast_col.height = 3.2
		collision(Transform3D(Basis.IDENTITY, Vector3(0.0, base_y + 1.6, mz)), mast_col)

		# Fighting top / crow's nest platform + trestletrees + upper crosstrees.
		var plat_w: float = 2.6 - m_idx * 0.3
		box(p_plat, Vector3(plat_w, 0.16, 1.85 - m_idx * 0.18), beam)
		box(p_plat + Vector3(0.0, 0.42, 0.85), Vector3(plat_w, 0.72, 0.10), trim)
		box(Vector3(0.0, topsail_y + 1.1, mz + rake_z * 0.68), Vector3(plat_w * 0.72, 0.12, 0.95), beam)

		# Iron mast hoops along lower mast.
		for hoop_y: float in [base_y + 2.2, base_y + 5.0, base_y + 7.8]:
			if hoop_y < platform_y - 0.6:
				var hz: float = lerpf(mz, p_plat.z, (hoop_y - base_y) / maxf(platform_y - base_y, 1.0))
				timber_between(Vector3(0.0, hoop_y - 0.05, hz), Vector3(0.0, hoop_y + 0.05, hz), 0.38, 0.38, steel)

		# Horizontal Yardarms + Billowing Weathered Canvas Square Sails!
		var yards: Array = [
			# [y, half_span, sail_drop, belly_depth, is_course]
			[course_y, span0, 3.25, 1.15, true],       # Storm-reefed / partially brailed course (keeps deck view clear!)
			[topsail_y, span0 * 0.78, (topsail_y - course_y) * 0.80, 1.55, false],  # Grand billowing topsail!
			[tgallant_y, span0 * 0.54, (tgallant_y - topsail_y) * 0.76, 1.10, false], # Topgallant sail!
		]
		# Mizzen uses topsail + topgallant + aft spanker gaff (historic frigate rig, Image 7).
		var start_yard: int = 1 if m_idx == 2 else 0
		for y_idx: int in range(start_yard, yards.size()):
			var yc: Array = yards[y_idx]
			var yy: float = yc[0]
			var yspan: float = yc[1]
			var sdrop: float = yc[2]
			var belly: float = yc[3]
			var yz: float = lerpf(mz, p_top.z, (yy - base_y) / maxf(top_h - base_y, 1.0)) - 0.34
			# Yardarm spar (slightly braced at 12 deg for dynamic tall-ship silhouette!).
			var brace: float = deg_to_rad(11.0)
			var left_tip := Vector3(-yspan * cos(brace), yy, yz - yspan * sin(brace))
			var right_tip := Vector3(yspan * cos(brace), yy, yz + yspan * sin(brace))
			timber_between(left_tip, right_tip, 0.13 - y_idx * 0.02, 0.13 - y_idx * 0.02, trim)
			# Yard lifts to masthead.
			var lift_top := Vector3(0.0, minf(yy + 4.8, top_h - 0.4), lerpf(mz, p_top.z, minf(yy + 4.8, top_h) / top_h))
			add_rope_to_surface(rig_surf, left_tip * 0.92 + Vector3(0, yy * 0.08, yz * 0.08), lift_top, 0.022)
			add_rope_to_surface(rig_surf, right_tip * 0.92 + Vector3(0, yy * 0.08, yz * 0.08), lift_top, 0.022)

			# Billowing weathered canvas square sail suspended beneath the yardarm!
			var foot_span: float = yspan * (1.06 if y_idx > 0 else 0.96)
			var tl := left_tip.lerp(right_tip, 0.05) + Vector3(0.0, -0.10, 0.0)
			var tr := left_tip.lerp(right_tip, 0.95) + Vector3(0.0, -0.10, 0.0)
			var bl := Vector3(-foot_span * cos(brace) * 0.92, yy - sdrop, yz - foot_span * sin(brace) * 0.92 - 0.25)
			var br := Vector3(foot_span * cos(brace) * 0.92, yy - sdrop, yz + foot_span * sin(brace) * 0.92 - 0.25)
			var sail_normal := Vector3(sin(brace), 0.0, -cos(brace)).normalized()
			build_sail_quad(tl, tr, br, bl, sail_normal, belly, 10, 7, sail_finish)

		# Standing Rigging: Port & Starboard Shroud Fans + Ratline Rungs!
		var ch_y: float = 0.08 if m_idx < 2 else 1.88
		for side: float in [-1.0, 1.0]:
			var shroud_offsets: Array[float] = [-1.8, -0.9, 0.0, 0.9, 1.8]
			var shroud_bots: Array[Vector3] = []
			var shroud_tops: Array[Vector3] = []
			for s_off: float in shroud_offsets:
				var sz: float = mz + 0.5 + s_off
				var sx: float = side * (half_beam_at(sz) + 0.36)
				var sb := Vector3(sx, ch_y, sz)
				var st := Vector3(side * 0.35, platform_y - 0.15, p_plat.z + s_off * 0.14)
				shroud_bots.append(sb)
				shroud_tops.append(st)
				add_rope_to_surface(rig_surf, sb, st, 0.030)
			# Horizontal ratline rungs across the lower shrouds (batched into rig_surf!).
			var rung_count: int = 16
			for r: int in range(1, rung_count):
				var rt: float = float(r) / float(rung_count)
				var ra: Vector3 = shroud_bots[0].lerp(shroud_tops[0], rt)
				var rb: Vector3 = shroud_bots[shroud_bots.size() - 1].lerp(shroud_tops[shroud_tops.size() - 1], rt)
				add_rope_to_surface(rig_surf, ra, rb, 0.015)
			# Upper topmast shrouds from fighting top edge to upper crosstrees.
			for u_off: float in [-0.55, 0.0, 0.55]:
				add_rope_to_surface(rig_surf,
					Vector3(side * (plat_w * 0.48), platform_y, p_plat.z + u_off),
					Vector3(side * 0.18, topsail_y + 1.1, lerpf(mz, p_top.z, topsail_y / top_h)), 0.022)
			# Backstays from hull channel to topgallant masthead.
			add_rope_to_surface(rig_surf,
				Vector3(side * (half_beam_at(mz + 2.8) + 0.34), ch_y, mz + 2.8),
				Vector3(side * 0.12, tgallant_y + 1.2, p_top.z - 0.1), 0.024)

	# Mizzen Spanker Boom, Gaff & Aft Spanker Sail (Image 7).
	var miz_z: float = 17.5
	var boom_a := Vector3(0.0, QUARTERDECK_Y + 2.8, miz_z + 0.4)
	var boom_b := Vector3(0.55, QUARTERDECK_Y + 3.4, 29.5)
	var gaff_a := Vector3(0.0, 10.6, miz_z + 0.6)
	var gaff_b := Vector3(0.65, 13.8, 27.6)
	timber_between(boom_a, boom_b, 0.12, 0.08, trim)
	timber_between(gaff_a, gaff_b, 0.11, 0.07, trim)
	build_sail_quad(gaff_a, gaff_b, boom_b + Vector3(0, 0.4, 0), boom_a + Vector3(0, 0.4, 0),
		Vector3(1.0, 0.0, -0.15).normalized(), 0.72, 8, 6, sail_finish)

	# Longitudinal Forestays, Jib Stays, Mainstays & Mizzen Stays.
	var bow_cap := Vector3(0.0, 5.55, -34.2)
	var bow_tip := Vector3(0.0, 8.85, -42.6)
	var fore_top := Vector3(0.0, 21.6, -14.8)
	var fore_mid := Vector3(0.0, 16.5, -15.0)
	var fore_low := Vector3(0.0, 11.4, -15.2)
	var main_top := Vector3(0.0, 26.2, 2.7)
	var main_mid := Vector3(0.0, 19.2, 2.4)
	var main_low := Vector3(0.0, 13.2, 2.2)
	var miz_top := Vector3(0.0, 21.8, 18.6)
	var miz_low := Vector3(0.0, 12.2, 18.0)

	add_rope_to_surface(rig_surf, bow_tip, fore_top, 0.032)
	add_rope_to_surface(rig_surf, bow_cap, fore_mid, 0.035)
	add_rope_to_surface(rig_surf, Vector3(0.0, 3.6, -29.0), fore_low, 0.042)
	add_rope_to_surface(rig_surf, Vector3(0.0, 2.2, -15.4), main_low, 0.042)
	add_rope_to_surface(rig_surf, fore_low, main_mid, 0.034)
	add_rope_to_surface(rig_surf, fore_top, main_top, 0.030)
	add_rope_to_surface(rig_surf, Vector3(0.0, 3.2, 2.0), miz_low, 0.036)
	add_rope_to_surface(rig_surf, main_mid, miz_top, 0.028)

	# 2 Triangular Billowing Jib Sails flying between the foremast and bowsprit (Image 6)!
	build_triangular_sail(fore_top - Vector3(0, 0.6, 0), bow_tip + Vector3(0, 0.2, 0.4),
		Vector3(0.6, 6.2, -26.5), Vector3(0.85, 0.0, -0.45).normalized(), 0.95, sail_finish)
	build_triangular_sail(fore_mid - Vector3(0, 0.4, 0), bow_cap + Vector3(0, 0.2, 0.4),
		Vector3(0.5, 4.6, -22.5), Vector3(0.85, 0.0, -0.45).normalized(), 0.78, sail_finish)

	rig_surf.generate_normals()
	mesh_node(rig_surf.commit())

	# Warm Swinging Ship Lanterns on Mainmast & Foremast!
	box(Vector3(0.0, 4.78, 1.15), Vector3(0.14, 0.14, 0.92), beam)
	add_swinging_lantern(Vector3(0.0, 4.72, 0.76), steel, lamp_glass, true, 0.95)
	box(Vector3(0.0, 4.45, -14.85), Vector3(0.14, 0.14, 0.85), beam)
	add_swinging_lantern(Vector3(0.0, 4.40, -14.48), steel, lamp_glass, false, 0.85)


func build_sail_quad(tl: Vector3, tr: Vector3, br: Vector3, bl: Vector3,
		billow_dir: Vector3, belly_depth: float, seg_x: int, seg_y: int, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var grid: Array = []
	for iy: int in range(seg_y + 1):
		var v: float = float(iy) / float(seg_y)
		var row: Array = []
		var left_p: Vector3 = tl.lerp(bl, v)
		var right_p: Vector3 = tr.lerp(br, v)
		for ix: int in range(seg_x + 1):
			var u: float = float(ix) / float(seg_x)
			var p: Vector3 = left_p.lerp(right_p, u)
			# Natural wind-filled sail curvature (belly strongest near middle-lower section).
			var arch_y: float = sin(v * PI)
			var arch_x: float = 0.35 + 0.65 * sin(u * PI)
			var droop: float = -sin(u * PI) * v * 0.28
			p += billow_dir * (arch_y * arch_x * belly_depth) + Vector3(0.0, droop, 0.0)
			row.append([p, Vector2(u, v)])
		grid.append(row)
	for iy: int in range(seg_y):
		for ix: int in range(seg_x):
			var p00: Array = grid[iy][ix]
			var p10: Array = grid[iy][ix + 1]
			var p11: Array = grid[iy + 1][ix + 1]
			var p01: Array = grid[iy + 1][ix]
			st.set_uv(p00[1]); st.add_vertex(p00[0])
			st.set_uv(p10[1]); st.add_vertex(p10[0])
			st.set_uv(p11[1]); st.add_vertex(p11[0])
			st.set_uv(p00[1]); st.add_vertex(p00[0])
			st.set_uv(p11[1]); st.add_vertex(p11[0])
			st.set_uv(p01[1]); st.add_vertex(p01[0])
	st.generate_normals()
	mesh_node(st.commit())


func build_triangular_sail(head: Vector3, tack: Vector3, clew: Vector3,
		billow_dir: Vector3, belly_depth: float, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var segs: int = 6
	var grid: Array = []
	for iy: int in range(segs + 1):
		var v: float = float(iy) / float(segs)
		var row: Array = []
		var luff_p: Vector3 = head.lerp(tack, v)
		var leech_p: Vector3 = head.lerp(clew, v)
		for ix: int in range(segs + 1):
			var u: float = float(ix) / float(segs)
			var p: Vector3 = luff_p.lerp(leech_p, u)
			var belly: float = sin(v * PI) * sin(u * PI) * belly_depth
			p += billow_dir * belly
			row.append([p, Vector2(u, v)])
		grid.append(row)
	for iy: int in range(segs):
		for ix: int in range(segs):
			var p00: Array = grid[iy][ix]
			var p10: Array = grid[iy][ix + 1]
			var p11: Array = grid[iy + 1][ix + 1]
			var p01: Array = grid[iy + 1][ix]
			st.set_uv(p00[1]); st.add_vertex(p00[0])
			st.set_uv(p10[1]); st.add_vertex(p10[0])
			st.set_uv(p11[1]); st.add_vertex(p11[0])
			st.set_uv(p00[1]); st.add_vertex(p00[0])
			st.set_uv(p11[1]); st.add_vertex(p11[0])
			st.set_uv(p01[1]); st.add_vertex(p01[0])
	st.generate_normals()
	mesh_node(st.commit())


func add_swinging_lantern(anchor: Vector3, iron: Material, glass: Material,
		emit_light: bool, light_scale: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.name = "SwingingLantern%d" % lantern_pivots.size()
	pivot.position = anchor
	vessel.add_child(pivot)
	lantern_pivots.append(pivot)
	lantern_phases.append(float(lantern_pivots.size()) * 1.37 + anchor.z * 0.21)
	# Suspension chain/rod, hood, glowing amber core, 4 iron corner ribs, and base finial.
	child_cylinder(pivot, Vector3(0.0, -0.20, 0.0), 0.014, 0.014, 0.40, iron)
	child_cylinder(pivot, Vector3(0.0, -0.42, 0.0), 0.075, 0.165, 0.085, iron)
	child_cylinder(pivot, Vector3(0.0, -0.60, 0.0), 0.115, 0.100, 0.28, glass)
	child_cylinder(pivot, Vector3(0.0, -0.77, 0.0), 0.145, 0.085, 0.065, iron)
	for corner: int in range(4):
		var angle: float = float(corner) * PI * 0.5 + PI * 0.25
		child_box(pivot, Vector3(cos(angle) * 0.125, -0.60, sin(angle) * 0.125), Vector3(0.018, 0.30, 0.018), iron)
	if emit_light:
		var light := OmniLight3D.new()
		light.name = "LanternGlow"
		light.position = Vector3(0.0, -0.62, 0.0)
		light.light_color = Color("#ffad54")
		light.light_energy = 1.55 * light_scale
		light.omni_range = 11.5 * light_scale
		light.omni_attenuation = 1.35
		pivot.add_child(light)


func update_lanterns(seconds: float, ship_pitch: float, ship_roll: float, lift_speed: float, side_impact: Vector2) -> void:
	var storm_force: float = maxf(side_impact.x, side_impact.y)
	var impact_energy: float = clampf(storm_force * 0.85 + absf(lift_speed) * 0.06, 0.0, 1.35)
	for index: int in range(lantern_pivots.size()):
		var phase: float = lantern_phases[index]
		var wind_sway_x: float = sin(seconds * 2.15 + phase) * (0.045 + impact_energy * 0.22) \
			+ sin(seconds * 4.4 + phase * 1.7) * impact_energy * 0.08
		var wind_sway_z: float = cos(seconds * 1.85 + phase * 0.8) * (0.055 + impact_energy * 0.26) \
			+ sin(seconds * 3.9 - phase) * impact_energy * 0.09
		var swing_x: float = clampf(-ship_pitch * 1.15 + wind_sway_x, -0.58, 0.58)
		var swing_z: float = clampf(-ship_roll * 1.25 + wind_sway_z, -0.62, 0.62)
		lantern_pivots[index].rotation = Vector3(swing_x, 0.0, swing_z)


func build_berth_fittings(wooden: ShaderMaterial, steel: StandardMaterial3D) -> void:
	var side: float = CoastalLayout.MOORING_SIDE
	for z: float in [-13.8, 14.1]:
		box(Vector3(side * 4.89, 0.31, z), Vector3(0.32, 0.63, 0.31), steel, true)
		box(Vector3(side * 4.89, 0.59, z), Vector3(0.55, 0.18, 0.17), steel)
		# Buoyant guide floats follow the vessel. Their connection lives at the waterline.
		box(Vector3(side * 9.28, -4.45, z), Vector3(2.20, 1.48, 4.85), wooden)
		box(Vector3(side * 9.30, -3.63, z), Vector3(1.99, 0.16, 4.57), steel)
		beam_between(Vector3(side * 5.90, -3.28, z), Vector3(side * 9.0, -3.28, z), Vector2(0.23, 0.24), steel)
		box(Vector3(side * 8.83, -3.14, z), Vector3(0.34, 1.23, 0.34), steel)


func build_deck_fittings(beam: Material, trim: Material, steel: Material, brass: Material, rope: Material) -> void:
	var iron := solid(Color("#2e302c"), 0.52, 0.74)

	# 1) Central Main Cargo Hatch Grating (z = -8.4, low coaming so deck feels authentic & open).
	var hatch := Vector3(0.0, 0.0, -8.4)
	box(hatch + Vector3(0.0, 0.10, 0.0), Vector3(3.15, 0.20, 3.65), beam)
	box(hatch + Vector3(0.0, 0.16, 0.0), Vector3(2.85, 0.10, 3.35), trim)
	for gx: float in [-1.1, -0.55, 0.0, 0.55, 1.1]:
		box(hatch + Vector3(gx, 0.22, 0.0), Vector3(0.07, 0.04, 3.25), beam)
	for gz: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
		box(hatch + Vector3(0.0, 0.22, gz), Vector3(2.75, 0.04, 0.07), beam)

	# 2) Classic Wooden Capstan on the waist deck (x = -2.35, z = -4.8).
	var cap := Vector3(-2.35, 0.0, -4.8)
	timber_between(cap, cap + Vector3(0.0, 0.14, 0.0), 0.74, 0.68, beam)
	timber_between(cap + Vector3(0.0, 0.14, 0.0), cap + Vector3(0.0, 0.88, 0.0), 0.42, 0.36, trim)
	timber_between(cap + Vector3(0.0, 0.88, 0.0), cap + Vector3(0.0, 1.14, 0.0), 0.52, 0.54, beam)
	timber_between(cap + Vector3(0.0, 1.14, 0.0), cap + Vector3(0.0, 1.19, 0.0), 0.44, 0.40, brass)
	var cap_col := CylinderShape3D.new()
	cap_col.radius = 0.64
	cap_col.height = 1.2
	collision(Transform3D(Basis.IDENTITY, cap + Vector3(0.0, 0.6, 0.0)), cap_col)

	# 3) Mast Fife Rails with turned wooden belaying pins around Mainmast & Foremast.
	for mz: float in [-15.5, 1.8]:
		for side: float in [-1.0, 1.0]:
			box(Vector3(side * 0.92, 0.46, mz - 0.88), Vector3(0.14, 0.92, 0.14), beam)
		box(Vector3(0.0, 0.88, mz - 0.88), Vector3(1.98, 0.12, 0.22), trim)
		for px: float in [-0.66, -0.33, 0.0, 0.33, 0.66]:
			timber_between(Vector3(px, 0.82, mz - 0.88), Vector3(px, 1.16, mz - 0.88), 0.025, 0.042, trim)

	# 4) Weathered Oak Barrels & Wooden Cargo Crates clustered naturally near the bulwarks.
	for barrel_pos: Vector3 in [
		Vector3(-5.65, 0.44, -12.4), Vector3(-5.15, 0.44, -11.55), Vector3(-5.78, 0.44, -10.9),
		Vector3(5.65, 0.44, 6.2), Vector3(5.25, 0.44, 7.05), Vector3(-5.45, 0.44, 7.6),
	]:
		timber_between(barrel_pos - Vector3.UP * 0.42, barrel_pos + Vector3.UP * 0.42, 0.36, 0.36, trim)
		for hoop: float in [-0.26, 0.0, 0.26]:
			timber_between(barrel_pos + Vector3.UP * (hoop - 0.03), barrel_pos + Vector3.UP * (hoop + 0.03), 0.375, 0.375, iron)
	# Lashed wooden cargo crates.
	for crate_cfg: Array in [
		[Vector3(-5.4, 0.40, 2.8), Vector3(1.05, 0.80, 1.18)],
		[Vector3(-5.3, 0.34, 4.0), Vector3(0.92, 0.68, 0.96)],
		[Vector3(5.45, 0.38, -11.6), Vector3(0.98, 0.76, 1.14)],
	]:
		var cp: Vector3 = crate_cfg[0]
		var cs: Vector3 = crate_cfg[1]
		box(cp, cs, beam, true)
		box(cp + Vector3(0.0, cs.y * 0.5 + 0.02, 0.0), Vector3(cs.x + 0.04, 0.06, cs.z + 0.04), trim)

	# 5) Period Naval Deck Cannons tucked along the waist gunports (out of central walkway).
	for side: float in [-1.0, 1.0]:
		for cz: float in [-11.0, 4.6]:
			var cx: float = side * 5.75
			# Wooden gun carriage + wheels + cast-iron barrel pointing outward.
			box(Vector3(cx, 0.30, cz), Vector3(1.12, 0.42, 0.62), beam, true)
			timber_between(Vector3(cx - side * 0.45, 0.62, cz), Vector3(cx + side * 0.85, 0.68, cz), 0.18, 0.12, iron)

	# 6) Flemish Rope Coils, Cast-Iron Twin-Horn Bollards, & Bulwark Belaying Pin Racks.
	for side: float in [-1.0, 1.0]:
		for coil_cfg: Array in [
			[Vector3(side * 5.65, 0.055, -7.2 + side * 0.35), 4, 2],
			[Vector3(side * 5.45, 0.055, -14.2), 3, 2],
			[Vector3(side * 5.55, 0.055, 8.8), 3, 1],
		]:
			var at: Vector3 = coil_cfg[0]
			var turns: int = coil_cfg[1]
			var layers: int = coil_cfg[2]
			for layer: int in range(layers):
				for turn: int in range(turns - layer):
					var coil := TorusMesh.new()
					coil.inner_radius = 0.12 + turn * 0.086 + layer * 0.03
					coil.outer_radius = coil.inner_radius + 0.058
					coil.rings = 16
					coil.ring_segments = 8
					coil.material = rope
					mesh_node(coil).position = at + Vector3(0, layer * 0.062 + turn * 0.011, 0)

		# Heavy cast-iron twin-horn bollards along both gunwales.
		for bz: float in [-13.8, -4.4, 4.4, 13.6]:
			var bx: float = side * (half_beam_at(bz) - 0.85)
			box(Vector3(bx, 0.055, bz), Vector3(0.46, 0.11, 1.02), iron)
			for post_z: float in [-0.26, 0.26]:
				timber_between(Vector3(bx, 0.10, bz + post_z), Vector3(bx, 0.56, bz + post_z), 0.125, 0.115, iron)
				timber_between(Vector3(bx, 0.54, bz + post_z), Vector3(bx, 0.62, bz + post_z), 0.155, 0.145, iron)

		# Bulwark belaying pin rails near Fore & Main shrouds.
		for rack_z: float in [-14.8, 1.8]:
			var rx: float = side * (half_beam_at(rack_z) - 0.42)
			box(Vector3(rx, 0.92, rack_z), Vector3(0.24, 0.09, 1.65), beam)
			for p_off: float in [-0.62, -0.31, 0.0, 0.31, 0.62]:
				timber_between(Vector3(rx, 0.82, rack_z + p_off), Vector3(rx, 1.14, rack_z + p_off), 0.028, 0.046, trim)


func build_quay_pilings(dark_hull: Material, beam: Material, steel: Material) -> void:
	# Static world-anchored weathered wooden quay pilings along the west-bank berth.
	quay_root = Node3D.new()
	quay_root.name = "WestBankQuayPilings"
	quay_root.top_level = true
	vessel.add_child(quay_root)
	var rope := solid(Color("#776a54"), 0.94)
	var iron := solid(Color("#3a342e"), 0.74, 0.52)
	var piling_zs: Array[float] = [-656.0, -650.5, -645.0, -639.5, -634.0, -628.5, -623.0, -617.5, -612.0, -606.5, -601.0, -595.5, -590.0]
	var prev_top := Vector3.ZERO
	var has_prev := false
	for idx: int in range(piling_zs.size()):
		var z: float = piling_zs[idx]
		var bank_x: float = CoastalLayout.river_bank(z, -1.0)
		var px: float = bank_x + 0.55
		var top_y: float = CoastalLayout.GROUND_Y + 2.25 + sin(float(idx) * 2.1) * 0.22
		var lean_x: float = sin(float(idx) * 3.7) * 0.08
		var base := Vector3(px, -6.5, z)
		var top := Vector3(px + lean_x, top_y, z)
		quay_cylinder(base, top, 0.27, 0.24, dark_hull)
		quay_cylinder(top - Vector3.UP * 0.26, top - Vector3.UP * 0.14, 0.255, 0.255, iron)
		if idx in [3, 6, 9]:
			for off: Vector2 in [Vector2(-0.55, -0.45), Vector2(-0.55, 0.45), Vector2(0.42, 0.0)]:
				var d_base := Vector3(px + off.x, -6.5, z + off.y)
				var d_top := Vector3(px + off.x * 0.65, top_y + 0.78, z + off.y * 0.65)
				quay_cylinder(d_base, d_top, 0.24, 0.21, dark_hull)
			for r_y: float in [top_y - 0.15, top_y + 0.02, top_y + 0.19]:
				var lash := TorusMesh.new()
				lash.inner_radius = 0.42
				lash.outer_radius = 0.52
				lash.rings = 14
				lash.ring_segments = 8
				lash.material = rope
				var lash_node := MeshInstance3D.new()
				lash_node.mesh = lash
				lash_node.position = Vector3(px - 0.14, r_y, z)
				quay_root.add_child(lash_node)
		if has_prev:
			for waler_y: float in [CoastalLayout.GROUND_Y + 0.35, CoastalLayout.GROUND_Y + 1.45]:
				var wa := Vector3(prev_top.x + 0.24, waler_y, prev_top.z)
				var wb := Vector3(top.x + 0.24, waler_y, top.z)
				quay_beam(wa, wb, Vector2(0.18, 0.24), beam)
			if idx % 2 == 1:
				var da := Vector3(prev_top.x + 0.22, CoastalLayout.GROUND_Y + 0.40, prev_top.z)
				var db := Vector3(top.x + 0.22, CoastalLayout.GROUND_Y + 1.42, top.z)
				quay_beam(da, db, Vector2(0.12, 0.16), beam)
		prev_top = top
		has_prev = true


func quay_cylinder(a: Vector3, b: Vector3, start: float, end: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 10
	cylinder.rings = 1
	cylinder.height = a.distance_to(b)
	cylinder.bottom_radius = start
	cylinder.top_radius = end
	cylinder.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = cylinder
	instance.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	quay_root.add_child(instance)


func quay_beam(a: Vector3, b: Vector3, width: Vector2, material: Material) -> void:
	var primitive := BoxMesh.new()
	primitive.size = Vector3(width.x, width.y, a.distance_to(b) + 0.12)
	primitive.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = primitive
	instance.transform = Transform3D(Basis.looking_at((b - a).normalized()), (a + b) * 0.5)
	quay_root.add_child(instance)


func child_cylinder(parent: Node3D, at: Vector3, top_radius: float, bottom_radius: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)


func child_box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)


func timber_between(a: Vector3, b: Vector3, start: float, end: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 1
	cylinder.height = a.distance_to(b)
	cylinder.bottom_radius = start
	cylinder.top_radius = end
	cylinder.material = material
	var frame := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	mesh_node(cylinder).transform = Transform3D(frame, (a + b) * 0.5)


func build_water_effects() -> void:
	film_finish = ShaderMaterial.new()
	film_finish.shader = SHIP_FILM
	for side: float in [-1.0, 1.0]:
		var emitter := DROPLETS.new()
		vessel.add_child(emitter)
		emitter.position = Vector3(side * 7.58, -2.4, -0.4)
		emitter.rotation.y = side * PI * 0.5
		emitter.initialize(Vector2(36.0, 0.70), 3.1, 6.2, 187.0 + side * 57.0)
		spray.append(emitter)
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.55, 30.6)
	plane.subdivide_width = 16
	plane.subdivide_depth = 30
	deck_film = mesh_node(plane)
	deck_film.position.y = 0.018
	deck_film.material_override = film_finish
	deck_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck_film.visible = false


func update_water(seconds: float, side_impact: Vector2, wash: float, wet: float, flow: Vector2) -> void:
	deck_finish.set_shader_parameter("spray", wet)
	deck_finish.set_shader_parameter("voyage_time", seconds)
	for index: int in range(spray.size()):
		spray[index].update_impact(seconds, smoothstep(0.24, 0.81, side_impact[index]))
	deck_film.visible = wash > 0.035
	film_finish.set_shader_parameter("event_time", seconds)
	film_finish.set_shader_parameter("deck_wash", wash)
	film_finish.set_shader_parameter("deck_current", flow)


func update_sails(seconds: float, wind: float, storm_intensity: float, wet: float) -> void:
	var storm_wind: float = clampf(wind * 0.45 + storm_intensity * 0.95, 0.15, 1.65)
	if sail_finish != null:
		sail_finish.set_shader_parameter("voyage_time", seconds)
		sail_finish.set_shader_parameter("storm_wind", storm_wind)
		sail_finish.set_shader_parameter("wet_amount", wet)
	if ensign_finish != null:
		ensign_finish.set_shader_parameter("voyage_time", seconds * 1.45)
		ensign_finish.set_shader_parameter("storm_wind", storm_wind * 1.15)
		ensign_finish.set_shader_parameter("wet_amount", wet)


func add_beam_to_surface(st: SurfaceTool, a: Vector3, b: Vector3, width: Vector2) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.001:
		return
	var z_axis: Vector3 = dir / length
	var up_ref: Vector3 = Vector3.UP if absf(z_axis.y) < 0.95 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(z_axis).normalized() * (width.x * 0.5)
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized() * (width.y * 0.5)
	var a0 := a - x_axis - y_axis
	var a1 := a + x_axis - y_axis
	var a2 := a + x_axis + y_axis
	var a3 := a - x_axis + y_axis
	var b0 := b - x_axis - y_axis
	var b1 := b + x_axis - y_axis
	var b2 := b + x_axis + y_axis
	var b3 := b - x_axis + y_axis
	quad(st, a0, b0, b1, a1, false)
	quad(st, a1, b1, b2, a2, false)
	quad(st, a2, b2, b3, a3, false)
	quad(st, a3, b3, b0, a0, false)


func add_rope_to_surface(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var w: float = radius * 2.0
	add_beam_to_surface(st, a, b, Vector2(w, w))


func add_box_to_surface(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var p0 := center + Vector3(-h.x, -h.y, -h.z)
	var p1 := center + Vector3(h.x, -h.y, -h.z)
	var p2 := center + Vector3(h.x, h.y, -h.z)
	var p3 := center + Vector3(-h.x, h.y, -h.z)
	var p4 := center + Vector3(-h.x, -h.y, h.z)
	var p5 := center + Vector3(h.x, -h.y, h.z)
	var p6 := center + Vector3(h.x, h.y, h.z)
	var p7 := center + Vector3(-h.x, h.y, h.z)
	quad(st, p3, p2, p6, p7, false) # Top
	quad(st, p0, p4, p5, p1, false) # Bottom
	quad(st, p0, p1, p2, p3, false) # Front
	quad(st, p5, p4, p7, p6, false) # Back
	quad(st, p4, p0, p3, p7, false) # Left
	quad(st, p1, p5, p6, p2, false) # Right


func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, reverse: bool) -> void:
	for point: Vector3 in ([a, d, c, a, c, b] if reverse else [a, b, c, a, c, d]):
		surface.add_vertex(point)


func mesh_node(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	vessel.add_child(instance)
	return instance


func box(at: Vector3, size: Vector3, material: Material, collidable: bool = false,
		visible_mesh: bool = true, frame: Basis = Basis.IDENTITY) -> void:
	if visible_mesh:
		var primitive := BoxMesh.new()
		primitive.size = size
		primitive.material = material
		mesh_node(primitive).transform = Transform3D(frame, at)
	if collidable:
		var shape := BoxShape3D.new()
		shape.size = size
		collision(Transform3D(frame, at), shape)


func collision(frame: Transform3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DECK_LAYER
	body.collision_mask = 0
	body.transform = frame
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	vessel.add_child(body)


func beam_between(a: Vector3, b: Vector3, width: Vector2, material: Material) -> void:
	box((a + b) * 0.5, Vector3(width.x, width.y, (b - a).length() + 0.04), material,
		false, true, Basis.looking_at((b - a).normalized()))


func wood(tint: Color, boards: int = 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WOOD
	material.set_shader_parameter("timber", tint)
	material.set_shader_parameter("boards", boards)
	material.set_shader_parameter("wood_color", preload("res://the_waves/assets/pbr/Planks009_Color.jpg"))
	material.set_shader_parameter("wood_normal", preload("res://the_waves/assets/pbr/Planks009_NormalGL.jpg"))
	material.set_shader_parameter("wood_roughness", preload("res://the_waves/assets/pbr/Planks009_Roughness.jpg"))
	return material


func solid(tint: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic = metallic
	return material
