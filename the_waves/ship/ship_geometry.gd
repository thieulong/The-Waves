extends RefCounted

const WOOD := preload("res://the_waves/shaders/ship_timber.gdshader")
const SHIP_FILM := preload("res://the_waves/shaders/ship_film.gdshader")
const DROPLETS := preload("res://the_waves/water/impact_droplets.gd")

# 2K CC0 PBR materials from shared_assets/materials/
const BROWN_PLANKS_DIFF := preload("res://shared_assets/materials/brown_planks_07/brown_planks_07_diff_2k.jpg")
const BROWN_PLANKS_NOR := preload("res://shared_assets/materials/brown_planks_07/brown_planks_07_nor_gl_2k.jpg")
const BROWN_PLANKS_ROUGH := preload("res://shared_assets/materials/brown_planks_07/brown_planks_07_rough_2k.jpg")
const BROWN_PLANKS_AO := preload("res://shared_assets/materials/brown_planks_07/brown_planks_07_ao_2k.jpg")

const DARK_PLANKS_DIFF := preload("res://shared_assets/materials/dark_wooden_planks/dark_wooden_planks_diff_2k.jpg")
const DARK_PLANKS_NOR := preload("res://shared_assets/materials/dark_wooden_planks/dark_wooden_planks_nor_gl_2k.jpg")
const DARK_PLANKS_ROUGH := preload("res://shared_assets/materials/dark_wooden_planks/dark_wooden_planks_rough_2k.jpg")
const DARK_PLANKS_AO := preload("res://shared_assets/materials/dark_wooden_planks/dark_wooden_planks_ao_2k.jpg")

const HESSIAN_DIFF := preload("res://shared_assets/materials/hessian_230/hessian_230_diff_2k.jpg")
const HESSIAN_NOR := preload("res://shared_assets/materials/hessian_230/hessian_230_nor_gl_2k.jpg")

# Real CC0 historic sailing ship & maritime props from shared_assets/maritime/
const SHIP_GLTF := "res://shared_assets/maritime/ship_pinnace/ship_pinnace_2k.gltf"
const PROP_CANNON := "res://shared_assets/maritime/cannon_01/cannon_01_2k.gltf"
const PROP_WINE_BARREL := "res://shared_assets/maritime/wine_barrel_01/wine_barrel_01_2k.gltf"
const PROP_BARREL_CLUSTER := "res://shared_assets/maritime/wooden_barrels_01/wooden_barrels_01_1k.gltf"
const PROP_CRATE := "res://shared_assets/maritime/wooden_crate_02/wooden_crate_02_1k.gltf"
const PROP_CHEST := "res://shared_assets/maritime/treasure_chest/treasure_chest_2k.gltf"
const PROP_LANTERN := "res://shared_assets/maritime/Lantern_01/Lantern_01_2k.gltf"
const PROP_WOOD_LANTERN := "res://shared_assets/maritime/wooden_lantern_01/wooden_lantern_01_2k.gltf"
const PROP_OIL_LAMP := "res://shared_assets/maritime/vintage_oil_lamp/vintage_oil_lamp_2k.gltf"
const PROP_BUCKET := "res://shared_assets/maritime/wooden_bucket_01/wooden_bucket_01_1k.gltf"
const PROP_TABLE := "res://shared_assets/maritime/WoodenTable_01/WoodenTable_01_2k.gltf"
const PROP_CHAIR := "res://shared_assets/maritime/WoodenChair_01/WoodenChair_01_1k.gltf"
const PROP_STOOL := "res://shared_assets/maritime/wooden_stool_01/wooden_stool_01_1k.gltf"
const PROP_LIFEBUOY := "res://shared_assets/maritime/lifebuoy/lifebuoy_2k.gltf"
const PROP_COMPASS := "res://shared_assets/maritime/seadogs_compass/seadogs_compass_2k.gltf"
const PROP_OCEAN_BUOY := "res://shared_assets/maritime/ocean_buoy/ocean_buoy_1k.gltf"
const PROP_LADDER := "res://shared_assets/maritime/wooden_ladder/wooden_ladder_1k.gltf"

const DECK_LAYER := 2

# Ship pinnace glTF alignment: rotated 180 deg around Y (-Z = bow, +Z = stern),
# scaled 1.65x (~54.7 m hull, ~7.47 m midship half-beam) and seated so waist gunwale
# sits ~1.23 m above main deck y = 0.0 and keel extends deep to y = -9.56 m.
const PINNACE_SCALE := 1.65
const PINNACE_Y_OFFSET := -5.58

# z, half beam. Negative z is the bow.
const SECTIONS := [
	Vector2(-27.2, 0.35), Vector2(-24.8, 3.15), Vector2(-21.6, 5.45), Vector2(-18.2, 6.55),
	Vector2(-12.0, 7.18), Vector2(0.0, 7.36), Vector2(10.0, 6.85), Vector2(18.0, 6.22),
	Vector2(24.0, 5.45), Vector2(27.6, 4.55), Vector2(28.8, 0.35),
]

const FORECASTLE_Y := 1.45
const FORECASTLE_Z := -21.2
const QUARTERDECK_Y := 2.45
const QUARTERDECK_Z := 15.8
const CABIN_FRONT_Z := 16.65
const CABIN_BACK_Z := 26.8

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
	float panel = fract(sail_uv.x * 9.0);
	float seam = 1.0 - smoothstep(0.015, 0.045, min(panel, 1.0 - panel));
	float reef_band = 1.0 - smoothstep(0.012, 0.032, abs(fract(sail_uv.y * 3.0 + 0.15) - 0.5));
	float edge_wear = smoothstep(0.68, 1.0, sail_uv.y) * 0.18 + (1.0 - smoothstep(0.0, 0.10, min(sail_uv.x, 1.0 - sail_uv.x))) * 0.14;
	vec3 tone = sail_tint.rgb * (0.68 + 0.56 * cloth_val) * (1.0 - seam * 0.16 - reef_band * 0.10 - edge_wear);
	tone = mix(tone, tone * 0.66, wet_amount * 0.65);
	ALBEDO = tone;
	ROUGHNESS = mix(0.88, 0.58, wet_amount * 0.55);
	SPECULAR = mix(0.12, 0.28, wet_amount * 0.5);
	BACKLIGHT = tone * 0.34;
	NORMAL_MAP = texture(cloth_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.52;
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
var _scene_cache: Dictionary = {}
var _aabb_cache: Dictionary = {}


func build(root: Node3D) -> void:
	vessel = root
	deck_finish = wood(Color("#8d735c"), 1, false)
	var dark_hull := wood(Color("#543d2f"), 2, true)
	var beam := wood(Color("#563e30"), 0, true)
	var trim := wood(Color("#775943"), 0, false)
	var cabin_wood := wood(Color("#6a4c39"), 1, true)
	var bulwark_inner := wood(Color("#6f4935"), 0, true)
	var steel := solid(Color("#3a3934"), 0.56, 0.72)
	var brass := solid(Color("#b58c44"), 0.34, 0.82)
	var rope_mat := solid(Color("#7d6d54"), 0.92)
	var lamp_glass := solid(Color("#f4c274"), 0.26)
	lamp_glass.emission_enabled = true
	lamp_glass.emission = Color("#ffac4c")
	lamp_glass.emission_energy_multiplier = 3.2

	sail_finish = make_sail_material(Color("#dfd6c3"))
	ensign_finish = make_sail_material(Color("#8c2d28"))

	build_cc0_vessel_shell()
	build_perimeter_collision()
	build_main_deck()
	build_forecastle(beam, trim, bulwark_inner, rope_mat, brass)
	build_stern_cabin(beam, trim, cabin_wood, brass, lamp_glass)
	build_quarterdeck(beam, trim, bulwark_inner, brass, lamp_glass)
	build_mast_colliders_and_lanterns(beam)
	build_berth_fittings(dark_hull, steel)
	build_deck_fittings(beam, trim, brass, rope_mat)
	build_quay_pilings_and_buoys(dark_hull, beam)
	build_water_effects()
	_optimize_detail_meshes()


func build_cc0_vessel_shell() -> void:
	# Real CC0 1.0 Poly Haven historic wooden sailing ship (ship_pinnace_2k.gltf):
	# Modular hull, ornate stern gallery, carved details, towering masts/rigging & 2K PBR sails.
	var ps: PackedScene = _load_scene(SHIP_GLTF)
	if ps == null:
		return
	var shell := Node3D.new()
	shell.name = "CC0HistoricShipShell"
	shell.position = Vector3(0.0, PINNACE_Y_OFFSET, 0.0)
	shell.rotation = Vector3(0.0, PI, 0.0)
	shell.scale = Vector3.ONE * PINNACE_SCALE
	var inst: Node = ps.instantiate()
	shell.add_child(inst)
	vessel.add_child(shell)

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mname: String = mi.name
			# Hide the glTF's internal deck, interior bulkheads, and internal deck clutter (rowboat/gallows)
			# so our smooth walkable multi-level deck, stairways, and enterable Captain's Cabin have
			# zero z-fighting, zero camera clipping, and clean sightlines down the deck.
			if mname == "ship_pinnace_deck" or mname == "ship_pinnace_interior" or mname == "ship_pinnace_details":
				mi.visible = false
			elif mname == "ship_pinnace_sails" or mname == "ship_pinnace_rigging":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for c: Node in node.get_children():
			stack.append(c)


func build_perimeter_collision() -> void:
	# Invisible smooth perimeter bulwark collision matching the CC0 hull curve so the player
	# can walk freely along the gunwales without falling overboard.
	var bulwark_zs: Array[float] = [-27.0, -24.8, -21.2, -18.0, -14.0, -8.0, 0.0, 8.0, 14.0, 15.8, 20.0, 24.0, 27.2]
	for side: float in [-1.0, 1.0]:
		for i: int in range(bulwark_zs.size() - 1):
			var z0: float = bulwark_zs[i]
			var z1: float = bulwark_zs[i + 1]
			var h0: float = bulwark_top_y(z0)
			var h1: float = bulwark_top_y(z1)
			var w0_in: float = maxf(half_beam_at(z0) - 0.34, 0.22)
			var w1_in: float = maxf(half_beam_at(z1) - 0.34, 0.22)
			var mid_x: float = side * (w0_in + w1_in) * 0.5
			var mid_z: float = (z0 + z1) * 0.5
			var top_mid: float = maxf(h0, h1)
			var seg_vec := Vector3(side * (w1_in - w0_in), 0.0, z1 - z0)
			var seg_len: float = seg_vec.length()
			if seg_len > 0.05:
				var col_height: float = top_mid + 0.35
				var col_shape := BoxShape3D.new()
				col_shape.size = Vector3(0.30, col_height, seg_len + 0.14)
				collision(Transform3D(Basis.looking_at(seg_vec.normalized()),
					Vector3(mid_x, col_height * 0.5 - 0.1, mid_z)), col_shape)


func _optimize_detail_meshes() -> void:
	var stack: Array[Node] = [vessel]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node
			if mi.mesh != null and not _is_in_shell(mi):
				var sz: Vector3 = mi.mesh.get_aabb().size
				var max_ext: float = maxf(sz.x, maxf(sz.y, sz.z))
				if max_ext < 2.8 or _is_in_quay(mi):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if max_ext < 2.4:
					mi.visibility_range_end = 360.0
		for child: Node in node.get_children():
			stack.append(child)


func _is_in_shell(node: Node) -> bool:
	var cur: Node = node
	while cur != null:
		if cur.name == "CC0HistoricShipShell":
			return true
		cur = cur.get_parent()
	return false


func _is_in_quay(node: Node) -> bool:
	var cur: Node = node
	while cur != null:
		if cur.name == "WestBankQuayPilings":
			return true
		cur = cur.get_parent()
	return false


func make_sail_material(tint: Color) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SAIL_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("sail_tint", tint)
	mat.set_shader_parameter("cloth_color", HESSIAN_DIFF)
	mat.set_shader_parameter("cloth_normal", HESSIAN_NOR)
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
	return 7.2


func bulwark_top_y(z: float) -> float:
	if z <= FORECASTLE_Z:
		return FORECASTLE_Y + 1.05 + 0.18 * smoothstep(-23.5, -27.2, z)
	if z >= QUARTERDECK_Z:
		return QUARTERDECK_Y + 1.10 + 0.14 * smoothstep(23.0, 27.5, z)
	return 1.24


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
		rope_mat: StandardMaterial3D, brass: StandardMaterial3D) -> void:
	# Raised wooden forecastle deck at y = FORECASTLE_Y (1.45 m), from z = -21.2 to -27.0.
	var fc_zs: Array[float] = [-27.0, -25.4, -23.6, FORECASTLE_Z]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(fc_zs.size() - 1):
		var z0: float = fc_zs[i]
		var z1: float = fc_zs[i + 1]
		var w0: float = maxf(half_beam_at(z0) - 0.12, 0.28)
		var w1: float = maxf(half_beam_at(z1) - 0.12, 0.28)
		quad(surface, Vector3(-w0, FORECASTLE_Y, z0), Vector3(w0, FORECASTLE_Y, z0),
			Vector3(w1, FORECASTLE_Y, z1), Vector3(-w1, FORECASTLE_Y, z1), false)
	surface.generate_normals()
	var fc_mesh: ArrayMesh = surface.commit()
	mesh_node(fc_mesh)
	var fc_shape: ConcavePolygonShape3D = fc_mesh.create_trimesh_shape()
	fc_shape.backface_collision = true
	collision(Transform3D.IDENTITY, fc_shape)

	# Break of the forecastle bulkhead at z = -21.2 (leave stair openings at x = +/-3.15 wide open).
	var fc_w: float = half_beam_at(FORECASTLE_Z) - 0.18
	box(Vector3(0.0, FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18), Vector3(fc_w * 2.0, FORECASTLE_Y, 0.24), bulwark_inner, false)
	box(Vector3(0.0, FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18), Vector3(4.1, FORECASTLE_Y, 0.24), bulwark_inner, true, false)
	for side: float in [-1.0, 1.0]:
		var outer_w: float = maxf(fc_w - 4.35, 0.3)
		box(Vector3(side * (4.35 + outer_w * 0.5), FORECASTLE_Y * 0.5, FORECASTLE_Z - 0.18),
			Vector3(outer_w, FORECASTLE_Y, 0.24), bulwark_inner, true, false)
	# Cap rail along the break of the forecastle (open at twin stair landings x = +/-3.15).
	box(Vector3(0.0, FORECASTLE_Y + 0.52, FORECASTLE_Z + 0.08), Vector3(4.1, 0.12, 0.16), beam)
	box(Vector3(0.0, FORECASTLE_Y + 0.96, FORECASTLE_Z + 0.08), Vector3(4.1, 0.14, 0.18), trim, true)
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
		build_stairway(side * 3.15, -18.0, FORECASTLE_Z, 0.0, FORECASTLE_Y, 1.62, 7, beam, trim)

	# Bow safety collision barrier near the narrow stempost tip.
	box(Vector3(0.0, FORECASTLE_Y + 0.65, -26.5), Vector3(3.4, 1.30, 0.26), beam, true, false)

	# Wooden anchor windlass on the forecastle deck + CC0 wine barrel & wooden bucket.
	timber_between(Vector3(-1.25, FORECASTLE_Y + 0.58, -23.8), Vector3(1.25, FORECASTLE_Y + 0.58, -23.8), 0.24, 0.24, trim)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 1.35, FORECASTLE_Y + 0.46, -23.8), Vector3(0.24, 0.92, 0.48), beam, true)
		for wrap_i: int in range(3):
			var wrap := TorusMesh.new()
			wrap.inner_radius = 0.23
			wrap.outer_radius = 0.29
			wrap.rings = 14
			wrap.ring_segments = 8
			wrap.material = rope_mat
			var wn := mesh_node(wrap)
			wn.position = Vector3(side * (0.42 + wrap_i * 0.14), FORECASTLE_Y + 0.58, -23.8)
			wn.rotation.z = PI * 0.5
	place_gltf(vessel, PROP_WINE_BARREL, Vector3(-2.45, FORECASTLE_Y, -22.8), 0.90, 0.4, false)
	place_gltf(vessel, PROP_BUCKET, Vector3(2.10, FORECASTLE_Y, -22.5), 0.46, 1.1, false)


func build_stern_cabin(beam: ShaderMaterial, trim: ShaderMaterial, cabin_wood: ShaderMaterial,
		brass: StandardMaterial3D, lamp_glass: StandardMaterial3D) -> void:
	# Enterable cozy Captain's Cabin tucked directly beneath the raised stern quarterdeck!
	var glass_pane := StandardMaterial3D.new()
	glass_pane.albedo_color = Color(0.76, 0.85, 0.88, 0.24)
	glass_pane.roughness = 0.14
	glass_pane.metallic = 0.08
	glass_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var parchment := solid(Color("#d8c8a2"), 0.88)
	var wool_blanket := solid(Color("#54322e"), 0.92)
	var pillow_mat := solid(Color("#cfc4ae"), 0.90)

	# Forward cabin bulkhead at z = CABIN_FRONT_Z (16.65) with WIDE OPEN CENTRAL DOORWAY (x = -1.18..+1.18).
	var front_half: float = half_beam_at(CABIN_FRONT_Z) - 0.22
	for side: float in [-1.0, 1.0]:
		var wall_inner: float = 1.18
		var wall_w: float = front_half - wall_inner
		var wall_cx: float = side * (wall_inner + wall_w * 0.5)
		box(Vector3(wall_cx, 0.475, CABIN_FRONT_Z), Vector3(wall_w, 0.95, 0.24), cabin_wood, true)
		box(Vector3(wall_cx, 2.185, CABIN_FRONT_Z), Vector3(wall_w, 0.53, 0.24), cabin_wood, true)
		box(Vector3(side * 1.58, 1.435, CABIN_FRONT_Z), Vector3(0.80, 0.97, 0.24), cabin_wood, true)
		var outer_pier_start: float = 3.32
		var outer_pier_w: float = maxf(front_half - outer_pier_start, 0.4)
		box(Vector3(side * (outer_pier_start + outer_pier_w * 0.5), 1.435, CABIN_FRONT_Z),
			Vector3(outer_pier_w, 0.97, 0.24), cabin_wood, true)
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(1.34, 0.96, 0.04), glass_pane)
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(1.36, 0.055, 0.09), trim)
		box(Vector3(side * 2.65, 1.435, CABIN_FRONT_Z), Vector3(0.055, 0.96, 0.09), trim)
		box(Vector3(side * 1.18, 1.12, CABIN_FRONT_Z), Vector3(0.14, 2.24, 0.30), beam)
		var door_pivot := Vector3(side * 1.12, 1.06, CABIN_FRONT_Z + 0.14)
		var door_angle: float = side * deg_to_rad(72.0)
		var door_basis := Basis(Vector3.UP, door_angle)
		box(door_pivot + door_basis * Vector3(-side * 0.52, 0.0, 0.0), Vector3(1.04, 2.08, 0.08), trim, false, true, door_basis)
		box(door_pivot + door_basis * Vector3(-side * 0.88, 0.0, -0.05), Vector3(0.07, 0.07, 0.09), brass, false, true, door_basis)

	# Doorway header lintel.
	box(Vector3(0.0, 2.315, CABIN_FRONT_Z), Vector3(2.50, 0.27, 0.30), beam)

	# Cabin ceiling beams & hanging knees.
	var ceil_zs: Array[float] = [CABIN_FRONT_Z, 19.5, 22.8, 25.0, CABIN_BACK_Z]
	for z_beam: float in [17.4, 19.4, 21.4, 23.4, 25.4]:
		var bw: float = (half_beam_at(z_beam) - 0.35) * 2.0
		box(Vector3(0.0, QUARTERDECK_Y - 0.13, z_beam), Vector3(bw, 0.22, 0.22), beam)
		for side: float in [-1.0, 1.0]:
			var kx: float = side * (bw * 0.5 - 0.15)
			beam_between(Vector3(kx, QUARTERDECK_Y - 0.85, z_beam), Vector3(kx - side * 0.65, QUARTERDECK_Y - 0.18, z_beam),
				Vector2(0.14, 0.16), trim)

	# Port & starboard interior cabin walls with rear quarter gallery windows.
	for side: float in [-1.0, 1.0]:
		for i: int in range(ceil_zs.size() - 1):
			var z0: float = ceil_zs[i]
			var z1: float = ceil_zs[i + 1]
			var x0: float = side * (half_beam_at(z0) - 0.32)
			var x1: float = side * (half_beam_at(z1) - 0.32)
			var mid := Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
			var dir := Vector3(x1 - x0, 0.0, z1 - z0)
			var seg_len: float = dir.length()
			var rot := Basis.looking_at(dir.normalized())
			if z0 >= 22.7:
				box(mid + Vector3(0, 0.48, 0), Vector3(0.18, 0.96, seg_len + 0.08), cabin_wood, true, true, rot)
				box(mid + Vector3(0, 2.22, 0), Vector3(0.18, 0.46, seg_len + 0.08), cabin_wood, true, true, rot)
				box(mid + Vector3(0, 1.48, 0), Vector3(0.05, 1.04, seg_len), glass_pane, false, true, rot)
				box(mid + Vector3(0, 1.48, 0), Vector3(0.09, 0.05, seg_len), trim, false, true, rot)
			else:
				box(mid + Vector3(0, 1.22, 0), Vector3(0.18, 2.44, seg_len + 0.08), cabin_wood, true, true, rot)

	# Aft Panoramic Stern Gallery Windows.
	var stern_w: float = (half_beam_at(CABIN_BACK_Z) - 0.28) * 2.0
	box(Vector3(0.0, 0.46, CABIN_BACK_Z), Vector3(stern_w, 0.92, 0.28), cabin_wood, true)
	box(Vector3(0.0, 0.48, CABIN_BACK_Z - 0.42), Vector3(stern_w - 0.8, 0.10, 0.62), trim, true)
	box(Vector3(0.0, 2.26, CABIN_BACK_Z), Vector3(stern_w, 0.38, 0.28), beam, true)
	box(Vector3(0.0, 1.50, CABIN_BACK_Z), Vector3(stern_w - 0.4, 1.16, 0.05), glass_pane)
	box(Vector3(0.0, 1.50, CABIN_BACK_Z), Vector3(stern_w - 0.2, 0.06, 0.14), trim)
	for m_i: int in range(6):
		var mx: float = lerpf(-stern_w * 0.48, stern_w * 0.48, float(m_i) / 5.0)
		box(Vector3(mx, 1.50, CABIN_BACK_Z), Vector3(0.11, 1.20, 0.18), beam)
	box(Vector3(0.0, 1.30, CABIN_BACK_Z - 0.05), Vector3(stern_w, 2.40, 0.20), beam, true, false)

	# Real CC0 Captain's Cabin Furnishings (all AABB-grounded cleanly!):
	# 1) Warm swinging CC0 wooden lantern hanging from central overhead beam.
	add_swinging_lantern(Vector3(0.0, QUARTERDECK_Y - 0.16, 21.4), PROP_WOOD_LANTERN, 0.46, true, 0.95)

	# 2) Real CC0 WoodenTable_01 as Captain's Chart Table (center-aft, leaving wide side walkways).
	var tbl := Vector3(0.0, 0.0, 23.0)
	place_gltf(vessel, PROP_TABLE, tbl, 0.80, 0.0, true)
	# Parchment chart + real CC0 vintage_oil_lamp + real CC0 seadogs_compass on tabletop (y = 0.80).
	box(tbl + Vector3(-0.04, 0.808, 0.02), Vector3(1.05, 0.014, 0.62), parchment)
	place_gltf(vessel, PROP_OIL_LAMP, tbl + Vector3(-0.62, 0.80, -0.18), 0.42, 0.4, false)
	place_gltf(vessel, PROP_COMPASS, tbl + Vector3(0.32, 0.80, 0.08), 0.12, -0.5, false)

	# 3) Real CC0 WoodenChair_01 behind the chart table + Wooden Stool beside table.
	place_gltf(vessel, PROP_CHAIR, Vector3(0.0, 0.0, 24.05), 1.02, PI, true)
	place_gltf(vessel, PROP_STOOL, Vector3(-1.35, 0.0, 22.85), 0.48, 0.5, false)

	# 4) Real CC0 treasure_chest on port side of Captain's Cabin.
	place_gltf(vessel, PROP_CHEST, Vector3(-3.35, 0.0, 19.6), 0.72, PI * 0.5, true)

	# 5) Built-in captain's wooden bunk on starboard side + wooden bucket.
	var bunk := Vector3(3.45, 0.0, 20.3)
	box(bunk + Vector3(0.0, 0.28, 0.0), Vector3(1.18, 0.56, 2.25), beam, true)
	box(bunk + Vector3(0.0, 0.62, 0.0), Vector3(1.10, 0.16, 2.12), wool_blanket)
	box(bunk + Vector3(0.0, 0.74, -0.78), Vector3(0.84, 0.15, 0.44), pillow_mat)
	place_gltf(vessel, PROP_BUCKET, Vector3(2.55, 0.0, 22.6), 0.44, 0.3, false)

	# 6) Navigation cabinet against port forward bulkhead + spare oil lamp.
	var cab := Vector3(-3.55, 0.0, 17.05)
	box(cab + Vector3(0.0, 0.92, 0.0), Vector3(1.42, 1.84, 0.48), beam, true)
	for shelf_y: float in [0.55, 1.05, 1.50]:
		box(cab + Vector3(0.0, shelf_y, 0.04), Vector3(1.30, 0.06, 0.44), trim)
	# Subtle warm ambient glow inside the cabin from the oil lamp.
	var lamp_glow := OmniLight3D.new()
	lamp_glow.position = tbl + Vector3(-0.62, 1.12, -0.18)
	lamp_glow.light_color = Color("#ffb45c")
	lamp_glow.light_energy = 0.85
	lamp_glow.omni_range = 6.5
	vessel.add_child(lamp_glow)
	# Keep lamp_glass parameter used cleanly for subtle binnacle/accent if needed.
	var _unused_glass := lamp_glass


func build_quarterdeck(beam: ShaderMaterial, trim: ShaderMaterial, bulwark_inner: ShaderMaterial,
		brass: StandardMaterial3D, lamp_glass: StandardMaterial3D) -> void:
	# Raised Stern Quarterdeck / Poop Deck at y = QUARTERDECK_Y (2.45 m), from z = 15.8 to 27.6.
	var qd_zs: Array[float] = [QUARTERDECK_Z, 19.0, 22.5, 25.4, 27.6]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(deck_finish)
	for i: int in range(qd_zs.size() - 1):
		var z0: float = qd_zs[i]
		var z1: float = qd_zs[i + 1]
		var w0: float = maxf(half_beam_at(z0) - 0.14, 0.4)
		var w1: float = maxf(half_beam_at(z1) - 0.14, 0.4)
		quad(surface, Vector3(-w0, QUARTERDECK_Y, z0), Vector3(w0, QUARTERDECK_Y, z0),
			Vector3(w1, QUARTERDECK_Y, z1), Vector3(-w1, QUARTERDECK_Y, z1), false)
	surface.generate_normals()
	var qd_mesh: ArrayMesh = surface.commit()
	mesh_node(qd_mesh)
	var qd_shape: ConcavePolygonShape3D = qd_mesh.create_trimesh_shape()
	qd_shape.backface_collision = true
	collision(Transform3D.IDENTITY, qd_shape)

	# Forward quarterdeck safety balustrade (leaving twin stair landings at x = +/-4.25 wide open!).
	box(Vector3(0.0, QUARTERDECK_Y + 0.96, QUARTERDECK_Z + 0.12), Vector3(6.6, 0.14, 0.18), trim, true)
	box(Vector3(0.0, QUARTERDECK_Y + 0.50, QUARTERDECK_Z + 0.12), Vector3(6.6, 0.09, 0.12), beam)
	for bx: float in [-3.2, -2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4, 3.2]:
		box(Vector3(bx, QUARTERDECK_Y + 0.48, QUARTERDECK_Z + 0.12), Vector3(0.10, 0.96, 0.10), beam)

	# Aft Stern Taffrail wrapping the back of the quarterdeck (z = 27.4).
	var aft_w: float = (half_beam_at(27.4) - 0.25) * 2.0
	box(Vector3(0.0, QUARTERDECK_Y + 0.52, 27.4), Vector3(aft_w, 1.04, 0.26), bulwark_inner, true)
	box(Vector3(0.0, QUARTERDECK_Y + 1.08, 27.4), Vector3(aft_w + 0.22, 0.15, 0.34), trim)

	# Twin walkable wooden stairways up to the raised stern quarterdeck (port & starboard).
	for side: float in [-1.0, 1.0]:
		build_stairway(side * 4.25, 10.6, QUARTERDECK_Z, 0.0, QUARTERDECK_Y, 1.42, 10, beam, trim)
		# Swinging warm CC0 wooden lanterns hanging from the quarterdeck overhang framing the cabin doorway!
		add_swinging_lantern(Vector3(side * 2.25, QUARTERDECK_Y - 0.06, QUARTERDECK_Z + 0.15),
			PROP_WOOD_LANTERN, 0.44, side > 0.0, 0.72)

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
	timber_between(wheel_base + Vector3(0.0, 1.06, 0.42), wheel_base + Vector3(0.0, 1.06, 0.54), 0.11, 0.09, brass)

	# Brass & Oak Binnacle compass stand ahead of the ship's wheel (z = 21.4) topped with real CC0 seadogs_compass!
	var bin := Vector3(0.0, QUARTERDECK_Y, 21.4)
	box(bin + Vector3(0.0, 0.50, 0.0), Vector3(0.46, 1.00, 0.42), beam, true)
	box(bin + Vector3(0.0, 1.04, 0.14), Vector3(0.14, 0.09, 0.05), lamp_glass)
	place_gltf(vessel, PROP_COMPASS, bin + Vector3(0.0, 1.00, 0.0), 0.16, 0.0, false)

	# Quarterdeck CC0 props: mounted lifebuoy, wooden stool, and wine barrel.
	var lb: Node3D = place_gltf(vessel, PROP_LIFEBUOY, Vector3(-2.1, QUARTERDECK_Y + 0.18, QUARTERDECK_Z + 0.26), 0.74, 0.0, false)
	if lb != null:
		lb.rotation.x = deg_to_rad(8.0)
	place_gltf(vessel, PROP_STOOL, Vector3(2.8, QUARTERDECK_Y, 22.0), 0.48, 0.8, false)
	place_gltf(vessel, PROP_WINE_BARREL, Vector3(-3.6, QUARTERDECK_Y, 24.5), 0.90, 0.2, false)

	# Stern Ensign Flagstaff + storm-billowing CC0 hessian ensign.
	var flag_base := Vector3(0.0, QUARTERDECK_Y + 0.95, 27.4)
	var flag_top := Vector3(0.0, QUARTERDECK_Y + 5.2, 31.0)
	timber_between(flag_base, flag_top, 0.07, 0.035, trim)
	build_sail_quad(flag_top - Vector3(0.0, 0.15, 0.0), flag_top - Vector3(0.0, 0.15, -2.5),
		flag_top - Vector3(0.0, 1.55, -2.5), flag_top - Vector3(0.0, 1.55, 0.0),
		Vector3.RIGHT, 0.18, 6, 4, ensign_finish)


func build_mast_colliders_and_lanterns(beam: ShaderMaterial) -> void:
	# Colliders aligned to the real CC0 ship_pinnace mast bases (Fore=-15.68, Main=+2.48, Mizzen=+18.98).
	var mast_bases: Array = [
		[Vector3(0.0, 0.0, -15.68), 0.48],
		[Vector3(0.0, 0.0, 2.48), 0.52],
		[Vector3(0.0, QUARTERDECK_Y, 18.98), 0.42],
	]
	for cfg: Array in mast_bases:
		var pos: Vector3 = cfg[0]
		var rad: float = cfg[1]
		var mast_col := CylinderShape3D.new()
		mast_col.radius = rad
		mast_col.height = 3.2
		collision(Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 1.6, 0.0)), mast_col)

	# Warm Swinging CC0 Ship Lanterns (Lantern_01) on Mainmast & Foremast!
	box(Vector3(0.0, 4.78, 1.85), Vector3(0.14, 0.14, 0.92), beam)
	add_swinging_lantern(Vector3(0.0, 4.72, 1.46), PROP_LANTERN, 0.44, true, 0.95)
	box(Vector3(0.0, 4.45, -15.05), Vector3(0.14, 0.14, 0.85), beam)
	add_swinging_lantern(Vector3(0.0, 4.40, -14.68), PROP_LANTERN, 0.42, false, 0.85)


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


func add_swinging_lantern(anchor: Vector3, gltf_path: String, height_m: float,
		emit_light: bool, light_scale: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.name = "SwingingLantern%d" % lantern_pivots.size()
	pivot.position = anchor
	vessel.add_child(pivot)
	lantern_pivots.append(pivot)
	lantern_phases.append(float(lantern_pivots.size()) * 1.37 + anchor.z * 0.21)
	var iron := solid(Color("#2e2d29"), 0.56, 0.72)
	child_cylinder(pivot, Vector3(0.0, -0.16, 0.0), 0.014, 0.014, 0.32, iron)
	# Hang the real CC0 lantern glTF cleanly below the suspension rod.
	place_gltf(pivot, gltf_path, Vector3(0.0, -0.32 - height_m, 0.0), height_m, 0.0, false)
	if emit_light:
		var light := OmniLight3D.new()
		light.name = "LanternGlow"
		light.position = Vector3(0.0, -0.32 - height_m * 0.5, 0.0)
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
		box(Vector3(side * 9.28, -4.45, z), Vector3(2.20, 1.48, 4.85), wooden)
		box(Vector3(side * 9.30, -3.63, z), Vector3(1.99, 0.16, 4.57), steel)
		beam_between(Vector3(side * 5.90, -3.28, z), Vector3(side * 9.0, -3.28, z), Vector2(0.23, 0.24), steel)
		box(Vector3(side * 8.83, -3.14, z), Vector3(0.34, 1.23, 0.34), steel)


func build_deck_fittings(beam: Material, trim: Material, brass: Material, rope: Material) -> void:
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

	# 3) Mast Fife Rails with turned wooden belaying pins around Foremast & Mainmast.
	for mz: float in [-15.68, 2.48]:
		for side: float in [-1.0, 1.0]:
			box(Vector3(side * 0.92, 0.46, mz - 0.95), Vector3(0.14, 0.92, 0.14), beam)
		box(Vector3(0.0, 0.88, mz - 0.95), Vector3(1.98, 0.12, 0.22), trim)
		for px: float in [-0.66, -0.33, 0.0, 0.33, 0.66]:
			timber_between(Vector3(px, 0.82, mz - 0.95), Vector3(px, 1.16, mz - 0.95), 0.025, 0.042, trim)

	# 4) Real CC0 Naval Deck Cannons (cannon_01) tucked along port & starboard waist gunports!
	# Clear of central walkway and clear of test probes at (1.35,-3.25) and (2.8,-17.8).
	for side: float in [-1.0, 1.0]:
		for cz: float in [-10.8, 4.8]:
			var cx: float = side * 5.25
			var yaw: float = side * PI * 0.5
			place_gltf(vessel, PROP_CANNON, Vector3(cx, 0.0, cz), 0.96, yaw, true)

	# 5) Real CC0 Barrels (wine_barrel_01 + wooden_barrels_01) & Cargo Crates (wooden_crate_02).
	for barrel_cfg: Array in [
		[Vector3(-5.55, 0.0, -13.2), 0.92, 0.2],
		[Vector3(-5.05, 0.0, -12.35), 0.88, 1.4],
		[Vector3(5.55, 0.0, 6.8), 0.92, -0.6],
		[Vector3(5.15, 0.0, 7.65), 0.86, 0.9],
		[Vector3(-5.40, 0.0, 8.2), 0.90, 2.1],
	]:
		place_gltf(vessel, PROP_WINE_BARREL, barrel_cfg[0], barrel_cfg[1], barrel_cfg[2], false)

	# Authentic multi-barrel cluster tucked at starboard-fore & port-aft bulwarks.
	place_gltf(vessel, PROP_BARREL_CLUSTER, Vector3(-5.05, 0.0, 6.4), 0.62, 0.35, false)
	place_gltf(vessel, PROP_BARREL_CLUSTER, Vector3(5.10, 0.0, -13.4), 0.60, -2.5, false)

	# Real CC0 Wooden Cargo Crates (wooden_crate_02).
	for crate_cfg: Array in [
		[Vector3(-5.45, 0.0, 1.6), 0.68, 0.12, true],
		[Vector3(-5.30, 0.0, 3.0), 0.60, -0.22, true],
		[Vector3(-5.45, 0.68, 1.6), 0.56, 0.45, false],
		[Vector3(5.45, 0.0, -8.2), 0.66, 0.18, true],
		[Vector3(5.45, 0.0, -6.9), 0.58, -0.35, false],
	]:
		place_gltf(vessel, PROP_CRATE, crate_cfg[0], crate_cfg[1], crate_cfg[2], crate_cfg[3])

	# 6) Real CC0 Deck Buckets, Wooden Stool, Mounted Lifebuoys & Wooden Ladder.
	place_gltf(vessel, PROP_BUCKET, Vector3(-1.85, 0.0, -6.2), 0.46, 0.4, false)
	place_gltf(vessel, PROP_BUCKET, Vector3(4.95, 0.0, 1.2), 0.45, 1.8, false)
	place_gltf(vessel, PROP_STOOL, Vector3(-4.65, 0.0, -3.4), 0.48, 0.7, false)
	# Lifebuoys mounted along port & starboard waist bulwarks.
	for side: float in [-1.0, 1.0]:
		var lb: Node3D = place_gltf(vessel, PROP_LIFEBUOY, Vector3(side * 6.55, 0.35, -1.8), 0.78, side * PI * 0.5, false)
		if lb != null:
			lb.rotation.z = -side * deg_to_rad(8.0)
	# Wooden ladder leaning neatly against the break of the forecastle (clear of stairs!).
	var lad: Node3D = place_gltf(vessel, PROP_LADDER, Vector3(-1.25, 0.0, FORECASTLE_Z + 0.42), 1.62, 0.0, false)
	if lad != null:
		lad.rotation.x = deg_to_rad(-14.0)

	# 7) Flemish Rope Coils & Cast-Iron Twin-Horn Bollards along both gunwales.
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

		for bz: float in [-13.8, -4.4, 4.4, 13.6]:
			var bx: float = side * (half_beam_at(bz) - 0.85)
			box(Vector3(bx, 0.055, bz), Vector3(0.46, 0.11, 1.02), iron)
			for post_z: float in [-0.26, 0.26]:
				timber_between(Vector3(bx, 0.10, bz + post_z), Vector3(bx, 0.56, bz + post_z), 0.125, 0.115, iron)
				timber_between(Vector3(bx, 0.54, bz + post_z), Vector3(bx, 0.62, bz + post_z), 0.155, 0.145, iron)


func build_quay_pilings_and_buoys(dark_hull: Material, beam: Material) -> void:
	# Static world-anchored weathered wooden quay pilings + CC0 riverfront props & ocean buoys.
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

	# Real CC0 ocean_buoy channel markers along the curved river fairway (well outside the berth).
	for buoy_z: float in [-695.0, -565.0, -755.0]:
		var sec: Vector2 = CoastalLayout.river_section(buoy_z)
		var bx: float = sec.x + sec.y * 0.42
		place_gltf(quay_root, PROP_OCEAN_BUOY, Vector3(bx, -0.85, buoy_z), 3.4, buoy_z * 0.03, false)

	# Real CC0 dockside cargo crates & wine barrels along the west-bank quay edge.
	for dock_z: float in [-642.0, -616.0]:
		var bank_x: float = CoastalLayout.river_bank(dock_z, -1.0)
		place_gltf(quay_root, PROP_CRATE, Vector3(bank_x - 2.4, CoastalLayout.GROUND_Y, dock_z), 0.85, 0.2, false)
		place_gltf(quay_root, PROP_WINE_BARREL, Vector3(bank_x - 2.2, CoastalLayout.GROUND_Y, dock_z + 1.4), 0.96, 0.6, false)


func place_gltf(parent: Node3D, path: String, ground_pos: Vector3, target_height: float,
		yaw_rad: float = 0.0, collidable: bool = false) -> Node3D:
	var ps: PackedScene = _load_scene(path)
	if ps == null:
		return null
	var aabb: AABB = _get_scene_aabb(path, ps)
	var raw_h: float = maxf(aabb.size.y, 0.01)
	var s: float = target_height / raw_h
	var holder := Node3D.new()
	holder.position = ground_pos
	holder.rotation.y = yaw_rad
	var inst: Node = ps.instantiate()
	if inst is Node3D:
		var n3 := inst as Node3D
		var center_xz := Vector2(aabb.position.x + aabb.size.x * 0.5, aabb.position.z + aabb.size.z * 0.5)
		n3.scale = Vector3.ONE * s
		n3.position = Vector3(-center_xz.x * s, -aabb.position.y * s, -center_xz.y * s)
	holder.add_child(inst)
	parent.add_child(holder)
	if collidable and parent == vessel:
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(aabb.size.x * s, 0.25), maxf(aabb.size.y * s, 0.25), maxf(aabb.size.z * s, 0.25))
		collision(Transform3D(Basis(Vector3.UP, yaw_rad), ground_pos + Vector3(0.0, shape.size.y * 0.5, 0.0)), shape)
	return holder


func _load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps: PackedScene = load(path) as PackedScene
	_scene_cache[path] = ps
	return ps


func _get_scene_aabb(path: String, ps: PackedScene) -> AABB:
	if _aabb_cache.has(path):
		return _aabb_cache[path] as AABB
	var temp: Node = ps.instantiate()
	var b: AABB = _compute_node_aabb(temp, Transform3D.IDENTITY)
	temp.free()
	_aabb_cache[path] = b
	return b


func _compute_node_aabb(node: Node, parent_xf: Transform3D) -> AABB:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	var merged := AABB()
	var has := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			merged = xf * mi.mesh.get_aabb()
			has = true
	for c: Node in node.get_children():
		var cb: AABB = _compute_node_aabb(c, xf)
		if cb.size != Vector3.ZERO:
			merged = merged.merge(cb) if has else cb
			has = true
	return merged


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
	plane.size = Vector2(14.2, 30.0)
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
	quad(st, p3, p2, p6, p7, false)
	quad(st, p0, p4, p5, p1, false)
	quad(st, p0, p1, p2, p3, false)
	quad(st, p5, p4, p7, p6, false)
	quad(st, p4, p0, p3, p7, false)
	quad(st, p1, p5, p6, p2, false)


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


func wood(tint: Color, boards: int = 0, use_dark: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WOOD
	material.set_shader_parameter("timber", tint)
	material.set_shader_parameter("boards", boards)
	material.set_shader_parameter("wood_color", DARK_PLANKS_DIFF if use_dark else BROWN_PLANKS_DIFF)
	material.set_shader_parameter("wood_normal", DARK_PLANKS_NOR if use_dark else BROWN_PLANKS_NOR)
	material.set_shader_parameter("wood_roughness", DARK_PLANKS_ROUGH if use_dark else BROWN_PLANKS_ROUGH)
	material.set_shader_parameter("wood_ao", DARK_PLANKS_AO if use_dark else BROWN_PLANKS_AO)
	return material


func solid(tint: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic = metallic
	return material
