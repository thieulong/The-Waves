extends RefCounted

## Dry land and streets share stated elevations. The only cut in the mainland
## is the river, well west of the apartment and terminating inland at -381 m.
const WEST := -450.0
const EAST := 413.0
const NORTH := 508.0
const HALF_ROAD := 4.8
const WALK := 1.65
const ARTERIAL_NS := [-113.0, -54.0, 79.0, 159.0]
const ARTERIAL_EW := [-842.0, -515.0, -370.0, 470.0]
const WARM_WINDOWS := [
	Color("#f5ca82"), Color("#e8aa5e"), Color("#dfd2b0"), Color("#f0b86e"),
	Color("#e6e2d0"), Color("#cde0ee"), Color("#f7d996"),
]
const KOWLOON_PAINTS := [
	Color("#8ea498"), Color("#b49f7d"), Color("#b8b2a2"), Color("#7d999b"),
	Color("#959792"), Color("#a88474"), Color("#9da58c"), Color("#aca394"),
]
const BIRD_COUNT := 44
const DEBRIS_COUNT := 54
const PANIC_WARN_DIST := 820.0
const PANIC_STOP_DIST := 180.0

const SEABIRD_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform float sim_time = 0.0;

varying float wing_span;
varying float upper_side;

void vertex() {
	float phase = INSTANCE_CUSTOM.r;
	float flap_rate = INSTANCE_CUSTOM.g;
	float flap_amp = INSTANCE_CUSTOM.b;
	float span = abs(VERTEX.x);
	wing_span = span;
	upper_side = NORMAL.y;
	float stroke = sin(sim_time * flap_rate + phase);
	float wing_bend = pow(max(span - 0.08, 0.0), 1.30) * flap_amp;
	VERTEX.y += stroke * wing_bend - stroke * 0.035;
}

void fragment() {
	vec3 body_col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	vec3 dark_plumage = vec3(0.035, 0.042, 0.052);
	float tip_mask = smoothstep(0.24, 0.68, wing_span);
	vec3 col = mix(body_col * 0.65, dark_plumage, clamp(tip_mask * 0.78 + clamp(upper_side, 0.0, 1.0) * 0.45, 0.0, 0.92));
	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.10;
}
"""

const VEHICLE_SIGNAL_SHADER_CODE := """
shader_type spatial;
render_mode cull_back;

uniform float emission_scale = 4.0;

void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = c * emission_scale;
	ROUGHNESS = 0.18;
	SPECULAR = 0.35;
}
"""

var city: Node3D
var vehicle_hazards: MultiMesh
var vehicle_brake_glows: MultiMesh
var brake_glow_material: ShaderMaterial
var seabird_mesh: MultiMesh
var seabird_material: ShaderMaterial
var seabird_specs: Array[Dictionary] = []
var debris_mesh: MultiMesh
var debris_specs: Array[Dictionary] = []


func build(blockout: Node3D) -> void:
	city = blockout
	build_mainland()
	build_local_network()
	build_street_life()
	build_waterfront()
	build_berth_waterfront()
	build_blocks()
	build_rooftop_host()
	build_seabirds()
	build_flood_debris()


func build_mainland() -> void:
	var mouth: float = CoastalLayout.COAST_Z
	var head: float = CoastalLayout.RIVER_INLAND_Z
	land(WEST, EAST, head, NORTH)
	for i: int in range(45):
		var z0: float = lerpf(mouth, head, float(i) / 45.0)
		var z1: float = lerpf(mouth, head, float(i + 1) / 45.0)
		var first: Vector2 = CoastalLayout.river_section(z0)
		var last: Vector2 = CoastalLayout.river_section(z1)
		bank(WEST, first.x - first.y, last.x - last.y, z0, z1)
		bank(EAST, first.x + first.y, last.x + last.y, z0, z1)
	build_mooring_quay()
	for index: int in range(4):
		var x: float = -180.0 + index * 30.0
		city.cube("promenade", Vector3(x, 1.3, mouth - 12), Vector3(11.0, 1.55, 25.0), Color("#9e9482"))


func build_mooring_quay() -> void:
	var side: float = CoastalLayout.MOORING_SIDE
	for i: int in range(8):
		var z: float = CoastalLayout.SHIP_CENTER.y + (i - 3.5) * 7.0
		var x: float = CoastalLayout.river_bank(z, side)
		var tangent := Vector3(CoastalLayout.river_bank(z + 3.5, side)
			- CoastalLayout.river_bank(z - 3.5, side), 0.0, 7.0)
		var frame := Basis.looking_at(-tangent.normalized())
		city.cube("promenade", Vector3(x + side * 2.5, 1.67, z),
			Vector3(5.9, 0.52, tangent.length() + 0.16), Color("#968674"), frame)
		city.cube("rail", Vector3(x - side * 0.43, 1.90, z),
			Vector3(0.30, 1.16, 0.30), Color("#565951"))
		if i in [1, 6]:
			city.prop_at("barrel", Vector3(x + side * 1.15, 1.93, z), float(i) * 0.9, Vector3.ONE * 1.05)
			city.prop_at("wooden_crate", Vector3(x + side * 1.95, 1.93, z + 0.85), float(i) * 0.6, Vector3.ONE * 1.15)
		if i in [2, 5]:
			city.prop_at("old_tyre", Vector3(x - side * 0.15, 1.72, z), PI * 0.5, Vector3.ONE * 1.15, Basis(Vector3.RIGHT, PI * 0.5))
		if i in [0, 4, 7]:
			streetlight(Vector3(x + side * 4.4, CoastalLayout.GROUND_Y, z), 5.6, -side)


func bank(outer: float, x0: float, x1: float, z0: float, z1: float) -> void:
	var y: float = CoastalLayout.GROUND_Y
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(outer, y, z0)
	var b := Vector3(x0, y, z0)
	var c := Vector3(x1, y, z1)
	var d := Vector3(outer, y, z1)
	var e: Vector3 = b - Vector3.UP * 8.0
	var f: Vector3 = c - Vector3.UP * 8.0
	for point: Vector3 in ([a, b, c, a, c, d, b, e, f, b, f, c] if outer < x0 else
			[a, c, b, a, d, c, b, f, e, b, c, f]):
		surface.set_color(Color("#85877a"))
		surface.add_vertex(point)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = city.configure_finish("seawall")
	city.add_child(mesh)
	var low: float = minf(x0, x1) if outer < x0 else outer
	var high: float = maxf(x0, x1) if outer < x0 else outer
	var origin: float = outer if outer < x0 else high
	var edge: float = low if outer < x0 else maxf(x0, x1)
	city.land_footprints.append(Rect2(minf(origin, edge), z0, absf(origin - edge), z1 - z0))


func build_berth_waterfront() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7418
	for i: int in range(24):
		var z: float = -885.0 + i * 20.5
		if absf(z - (-515.0)) < 16.0 or absf(z - (-438.0)) < 16.0:
			continue
		var section: Vector2 = CoastalLayout.river_section(z)
		var next_sec: Vector2 = CoastalLayout.river_section(z + 10.0)
		var prev_sec: Vector2 = CoastalLayout.river_section(z - 10.0)
		var tangent_yaw: float = atan2(next_sec.x - prev_sec.x, 20.0)
		for side: float in [-1.0, 1.0]:
			# Keep ship mooring quay clear on west bank around SHIP_CENTER.y = -624
			if side < 0.0 and absf(z - CoastalLayout.SHIP_CENTER.y) < 34.0:
				var tree_x_quay: float = section.x + side * (section.y + 10.5)
				city.tree_at(Vector3(tree_x_quay, CoastalLayout.GROUND_Y, z), rng.randf_range(1.45, 1.95))
				continue
			var x: float = section.x + side * (section.y + 14.5 + float(i % 3) * 3.0)
			if x < WEST + 10.0 or x > -130.0:
				continue
			var floors: int = 3 + (i * 7 + int(side + 2.0)) % 6
			var paint: Color = KOWLOON_PAINTS[(i + int(side + 2.0)) % KOWLOON_PAINTS.size()]
			kowloon_tenement(Vector2(x, z), rng.randf_range(11.0, 14.5), rng.randf_range(10.0, 13.0),
				floors, paint, tangent_yaw + rng.randf_range(-0.08, 0.08), rng, false)
			# Lush riverbank tree groves & undergrowth lining both sides of the winding river
			var bank_tree_x: float = section.x + side * (section.y + 4.8)
			city.tree_at(Vector3(bank_tree_x, CoastalLayout.GROUND_Y, z + 6.5), rng.randf_range(1.40, 2.05))
			city.shrub_at(Vector3(bank_tree_x + side * 1.2, CoastalLayout.GROUND_Y, z + 2.2), rng.randf_range(0.95, 1.35))
			if i % 2 == 0:
				city.tree_at(Vector3(bank_tree_x + side * 2.5, CoastalLayout.GROUND_Y, z - 5.5), rng.randf_range(1.25, 1.75))
				var lamp_x: float = section.x + side * (section.y + 2.8)
				streetlight(Vector3(lamp_x, CoastalLayout.GROUND_Y, z + 2.0), 5.6, -side)


func land(x0: float, x1: float, z0: float, z1: float) -> void:
	var bottom := -8.0
	var top: float = CoastalLayout.GROUND_Y
	city.cube("terrain", Vector3((x0 + x1) * 0.5, (bottom + top) * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, top - bottom, z1 - z0), Color("#7d8174"))


func build_local_network() -> void:
	# Connected hierarchy of ONLY major multi-lane arterial avenues (NO disconnected side roads,
	# NO overlapping asphalt!). Every arterial has live moving 3D traffic.
	for x: float in ARTERIAL_NS:
		var stops: Array[float] = [-842.0, -515.0, -370.0, 470.0]
		if is_equal_approx(x, -113.0):
			stops = [-842.0, -515.0, -438.0, -370.0, 470.0]
		for i: int in range(stops.size()):
			var z: float = stops[i]
			paving(Vector2(x, z), Vector2.ONE * HALF_ROAD * 2.0)
			if i > 0:
				var z0: float = stops[i - 1] + HALF_ROAD
				var z1: float = z - HALF_ROAD
				arterial_road_z(z0, z1, x)
				# Sidewalks flanking both sides of the N-S arterial
				pavement(Rect2(x - HALF_ROAD - WALK, z0, WALK, z1 - z0))
				pavement(Rect2(x + HALF_ROAD, z0, WALK, z1 - z0))

	# E-W Major Arterials connecting all N-S arterials cleanly without overlap
	for z: float in ARTERIAL_EW:
		var west_start: float = -438.0 if is_equal_approx(z, -515.0) else -241.0
		if is_equal_approx(z, -515.0):
			var bounds: Vector2 = bridge_span(z)
			arterial_road_x(west_start, bounds.x, z)
			waterfront_crossing_cable_stayed(z, bounds.x, bounds.y)
			arterial_road_x(bounds.y, ARTERIAL_NS[0] - HALF_ROAD, z)
		else:
			arterial_road_x(west_start, ARTERIAL_NS[0] - HALF_ROAD, z)
		for i: int in range(ARTERIAL_NS.size() - 1):
			var x0: float = ARTERIAL_NS[i] + HALF_ROAD
			var x1: float = ARTERIAL_NS[i + 1] - HALF_ROAD
			arterial_road_x(x0, x1, z)
			if not is_equal_approx(z, -515.0) or x0 > -200.0:
				pavement(Rect2(x0, z - HALF_ROAD - WALK, x1 - x0, WALK))
				pavement(Rect2(x0, z + HALF_ROAD, x1 - x0, WALK))
		arterial_road_x(ARTERIAL_NS.back() + HALF_ROAD, 357.0, z)

	# Upper Steel-Arch River Bridge connector at z = -438.0 joining west bank to West Harbour Arterial (-113)
	var arch_bounds: Vector2 = bridge_span(-438.0)
	arterial_road_x(-438.0, arch_bounds.x, -438.0)
	waterfront_crossing_arch(-438.0, arch_bounds.x, arch_bounds.y)
	arterial_road_x(arch_bounds.y, -113.0 - HALF_ROAD, -438.0)

	# Lush linear residential green parks replacing the two untrafficked corridors beside the highway
	build_residential_greens()

	# Highway ramps connecting Midtown Ring (-370) and North Ring (470) to the elevated highway
	main_connector(-370.0 + HALF_ROAD, CoastalLayout.HIGHWAY_START)
	main_connector(CoastalLayout.HIGHWAY_END, 470.0 - HALF_ROAD)
	city.cube("concrete", Vector3(CoastalLayout.HIGHWAY_X, (CoastalLayout.GROUND_Y + CoastalLayout.ROAD_HEIGHT - 0.39) * 0.5,
		(CoastalLayout.HIGHWAY_START + CoastalLayout.HIGHWAY_END) * 0.5),
		Vector3(CoastalLayout.HIGHWAY_WIDTH - 0.4, CoastalLayout.ROAD_HEIGHT - 0.39 - CoastalLayout.GROUND_Y,
			CoastalLayout.HIGHWAY_LENGTH), Color("#8a8576"))

	# Mature boulevard trees lining both sides of the elevated highway
	for idx: int in range(28):
		var z: float = -340.0 + idx * 28.0
		for side: float in [-1.0, 1.0]:
			var x: float = CoastalLayout.HIGHWAY_X + side * 12.25
			planter(Vector2(x, z), Vector2(2.1, 4.8), 1.28 + fposmod(absf(z), 7.0) * 0.08)


func bridge_span(z: float) -> Vector2:
	var section: Vector2 = CoastalLayout.river_section(z)
	return Vector2(section.x - section.y - 10.0, section.x + section.y + 10.0)


func waterfront_crossing_cable_stayed(z: float, west: float, east: float) -> void:
	var center: float = (west + east) * 0.5
	var span: float = east - west
	# Multi-lane asphalt deck aligned cleanly with STREET_Y for live E-W traffic
	paving(Vector2(center, z), Vector2(span, 2.0 * HALF_ROAD))
	# Box girder underside + crash barriers
	city.cube("concrete", Vector3(center, CoastalLayout.STREET_Y - 0.85, z),
		Vector3(span, 1.35, 2.0 * HALF_ROAD + 1.2), Color("#8f8d84"))
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", Vector3(center, CoastalLayout.STREET_Y + 0.48, z + side * (HALF_ROAD + 0.32)),
			Vector3(span, 0.96, 0.56), Color("#aba89e"))
		city.cube("rail", Vector3(center, CoastalLayout.STREET_Y + 1.16, z + side * (HALF_ROAD + 0.52)),
			Vector3(span, 0.24, 0.14), Color("#5a6260"))

	# Twin tall A-frame concrete pylons near both riverbanks with fanned stay cables & beacons
	var pylon_h: float = 34.0
	for p_side: float in [-1.0, 1.0]:
		var px: float = center + p_side * (span * 0.28)
		# Underwater pier footing
		city.cube("concrete", Vector3(px, -1.5, z), Vector3(3.4, 7.2, 2.0 * HALF_ROAD + 2.8), Color("#8a877d"))
		for leg_side: float in [-1.0, 1.0]:
			var leg_z: float = z + leg_side * (HALF_ROAD + 0.85)
			city.cube("concrete", Vector3(px, CoastalLayout.STREET_Y + pylon_h * 0.5, leg_z),
				Vector3(1.65, pylon_h, 1.65), Color("#c6c4bc"))
			# Fanned stay cables anchored from upper pylon down to bridge deck
			for c_idx: int in range(1, 5):
				var anchor_y: float = CoastalLayout.STREET_Y + pylon_h * (0.58 + float(c_idx) * 0.095)
				var deck_dx: float = float(c_idx) * (span * 0.068)
				for dir_x: float in [-1.0, 1.0]:
					var p0 := Vector3(px, anchor_y, leg_z)
					var p1 := Vector3(px + dir_x * deck_dx, CoastalLayout.STREET_Y + 0.75, leg_z)
					var delta: Vector3 = p1 - p0
					var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
					city.cube("rail", (p0 + p1) * 0.5, Vector3(0.10, delta.length(), 0.10), Color("#cfd4d6"), frame)
		# Cross struts linking the twin pylon legs + red aviation beacons on tips
		for h_frac: float in [0.46, 0.88]:
			city.cube("concrete", Vector3(px, CoastalLayout.STREET_Y + pylon_h * h_frac, z),
				Vector3(1.45, 1.55, 2.0 * HALF_ROAD + 2.4), Color("#bab8b0"))
		city.cube("beacon", Vector3(px, CoastalLayout.STREET_Y + pylon_h + 0.6, z + HALF_ROAD + 0.85),
			Vector3(0.45, 0.45, 0.45), Color("#ff3426"))
		city.cube("beacon", Vector3(px, CoastalLayout.STREET_Y + pylon_h + 0.6, z - HALF_ROAD - 0.85),
			Vector3(0.45, 0.45, 0.45), Color("#ff3426"))
	# Warm bridge deck lighting & CC0 concrete bridge approach barriers
	for lx_i: int in range(-3, 4):
		var lx: float = center + float(lx_i) * (span / 7.5)
		streetlight(Vector3(lx, CoastalLayout.STREET_Y, z + HALF_ROAD + 0.5), 5.6, 0.0)
	for side: float in [-1.0, 1.0]:
		city.prop_at("barrier_01", Vector3(west - 2.5, CoastalLayout.STREET_Y, z + side * (HALF_ROAD + 0.55)), 0.0)
		city.prop_at("barrier_01", Vector3(east + 2.5, CoastalLayout.STREET_Y, z + side * (HALF_ROAD + 0.55)), 0.0)


func waterfront_crossing_arch(z: float, west: float, east: float) -> void:
	var center: float = (west + east) * 0.5
	var span: float = east - west
	paving(Vector2(center, z), Vector2(span, 2.0 * HALF_ROAD))
	city.cube("concrete", Vector3(center, CoastalLayout.STREET_Y - 0.75, z),
		Vector3(span, 1.15, 2.0 * HALF_ROAD + 0.8), Color("#8c877c"))
	# Twin steel tied-arch ribs spanning the channel
	var arch_h: float = 15.5
	var segs: int = 10
	for side: float in [-1.0, 1.0]:
		var rz: float = z + side * (HALF_ROAD + 0.45)
		city.cube("rail", Vector3(center, CoastalLayout.STREET_Y + 0.65, rz),
			Vector3(span, 1.0, 0.25), Color("#596365"))
		for i: int in range(segs):
			var u0: float = float(i) / float(segs)
			var u1: float = float(i + 1) / float(segs)
			var x0: float = lerpf(west + 2.0, east - 2.0, u0)
			var x1: float = lerpf(west + 2.0, east - 2.0, u1)
			var y0: float = CoastalLayout.STREET_Y + sin(PI * u0) * arch_h
			var y1: float = CoastalLayout.STREET_Y + sin(PI * u1) * arch_h
			var p0 := Vector3(x0, y0, rz)
			var p1 := Vector3(x1, y1, rz)
			var delta: Vector3 = p1 - p0
			var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
			city.cube("rail", (p0 + p1) * 0.5, Vector3(0.62, delta.length() + 0.2, 0.62), Color("#637278"), frame)
			if i > 0:
				var h_len: float = y0 - CoastalLayout.STREET_Y
				if h_len > 1.2:
					city.cube("rail", Vector3(x0, CoastalLayout.STREET_Y + h_len * 0.5, rz),
						Vector3(0.11, h_len, 0.11), Color("#aeb6b8"))
	for px: float in [west + 4.0, east - 4.0]:
		city.cube("concrete", Vector3(px, -1.2, z), Vector3(2.8, 6.2, 2.0 * HALF_ROAD + 1.8), Color("#948f82"))


func build_street_life() -> void:
	# Crosswalks, traffic signals, warm avenue streetlamps, bus stops, and big boulevard trees
	# along EVERY major connected arterial!
	for x: float in ARTERIAL_NS:
		for z: float in ARTERIAL_EW:
			crosswalk_pair(Vector2(x, z))
			var phase: int = (int(absf(x)) + int(absf(z))) % 2
			traffic_signal(Vector3(x + HALF_ROAD + 0.65, CoastalLayout.GROUND_Y, z + HALF_ROAD + 0.65), -1.0, phase == 0)
			traffic_signal(Vector3(x - HALF_ROAD - 0.65, CoastalLayout.GROUND_Y, z - HALF_ROAD - 0.65), 1.0, phase != 0)
			# Real CC0 sidewalk corner furniture: fire hydrant, utility box, trash can, barriers
			var sy: float = CoastalLayout.STREET_Y + 0.14
			city.prop_at("fire_hydrant", Vector3(x + HALF_ROAD + 1.05, sy, z - HALF_ROAD - 1.15), 0.0)
			city.prop_at("utility_box", Vector3(x - HALF_ROAD - 1.15, sy, z + HALF_ROAD + 1.35), PI * 0.5)
			city.prop_at("trash_can", Vector3(x + HALF_ROAD + 1.15, sy, z + HALF_ROAD + 2.45), 0.4)
		# Streetlamps, lush avenue trees & street furniture lining every N-S arterial
		for i: int in range(30):
			var z: float = -820.0 + i * 42.0
			if absf(z - (-515.0)) < 14.0 or absf(z - (-438.0)) < 14.0 or absf(z - (-370.0)) < 14.0:
				continue
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			streetlight(Vector3(x + side * (HALF_ROAD + 0.75), CoastalLayout.GROUND_Y, z), 5.8, -side)
			# Big lush boulevard trees lining both sides of all major avenues
			city.tree_at(Vector3(x - HALF_ROAD - 2.3, CoastalLayout.GROUND_Y, z + 11.0), 1.35 + float(i % 4) * 0.18)
			city.tree_at(Vector3(x + HALF_ROAD + 2.3, CoastalLayout.GROUND_Y, z - 11.0), 1.30 + float((i + 2) % 4) * 0.18)
			if i % 3 == 0 and z > -260.0 and z < 240.0:
				var sy: float = CoastalLayout.STREET_Y + 0.14
				city.prop_at("trash_can", Vector3(x - side * (HALF_ROAD + 1.05), sy, z + 4.5), float(i) * 0.7)
				if i % 6 == 0:
					city.prop_at("power_box", Vector3(x + side * (HALF_ROAD + 1.30), sy, z - 5.5), -side * PI * 0.5)
					city.prop_at("fire_hydrant", Vector3(x - side * (HALF_ROAD + 0.95), sy, z - 15.0), 0.0)
				else:
					city.prop_at("bench", Vector3(x - side * (HALF_ROAD + 1.10), sy, z - 6.0), side * PI * 0.5, Vector3.ONE * 1.18)

	# Streetlamps, boulevard trees & street furniture along E-W major arterials
	for z: float in [-842.0, -515.0, -370.0]:
		for i: int in range(14):
			var x: float = -220.0 + i * 42.0
			if close_to_axis(x, ARTERIAL_NS, 14.0) or absf(x - CoastalLayout.HIGHWAY_X) < 16.0:
				continue
			streetlight(Vector3(x, CoastalLayout.GROUND_Y, z + HALF_ROAD + 0.75), 5.8, 0.0)
			city.tree_at(Vector3(x + 12.0, CoastalLayout.GROUND_Y, z - HALF_ROAD - 2.4), 1.40 + float(i % 3) * 0.22)
			city.tree_at(Vector3(x - 12.0, CoastalLayout.GROUND_Y, z + HALF_ROAD + 2.4), 1.35 + float((i + 1) % 3) * 0.20)
			if is_equal_approx(z, -842.0) and i % 2 == 0:
				city.prop_at("street_seating", Vector3(x + 6.0, CoastalLayout.STREET_Y + 0.14, z - HALF_ROAD - 1.2), 0.0, Vector3.ONE * 0.90)
				city.prop_at("barrier_01", Vector3(x - 6.0, CoastalLayout.STREET_Y + 0.14, z - HALF_ROAD - 1.0), 0.0)

	# Sheltered HK/SG bus stops on sidewalks near foreground arterials
	var stops := [
		[Vector2(-54.0 + HALF_ROAD + 1.15, -62.0), -1.0],
		[Vector2(-54.0 - HALF_ROAD - 1.15, 52.0), 1.0],
		[Vector2(79.0 + HALF_ROAD + 1.15, -58.0), -1.0],
		[Vector2(79.0 - HALF_ROAD - 1.15, 48.0), 1.0],
		[Vector2(159.0 + HALF_ROAD + 1.15, 56.0), -1.0],
		[Vector2(159.0 - HALF_ROAD - 1.15, 112.0), 1.0],
		[Vector2(-113.0 + HALF_ROAD + 1.15, -140.0), -1.0],
	]
	for stop: Array in stops:
		bus_stop(stop[0], stop[1])

	# Parked CC0 covered cars + old tyres & rusted wheel rims in urban side alleys & parking bays
	var parked_cars := [
		[Vector3(-12.5, CoastalLayout.STREET_Y, -52.0), 0.04],
		[Vector3(-12.5, CoastalLayout.STREET_Y, -34.0), -0.05],
		[Vector3(-12.5, CoastalLayout.STREET_Y, 22.0), 0.06],
		[Vector3(-12.5, CoastalLayout.STREET_Y, 44.0), PI + 0.03],
		[Vector3(44.5, CoastalLayout.STREET_Y, -28.0), -0.04],
		[Vector3(44.5, CoastalLayout.STREET_Y, 32.0), PI - 0.05],
		[Vector3(98.5, CoastalLayout.STREET_Y, 96.0), 0.08],
		[Vector3(115.5, CoastalLayout.STREET_Y, 78.0), PI + 0.04],
		[Vector3(136.2, CoastalLayout.STREET_Y, 64.0), -0.06],
		[Vector3(136.0, CoastalLayout.STREET_Y, 118.0), PI + 0.02],
		[Vector3(-152.0, CoastalLayout.STREET_Y, 112.0), PI * 0.5 + 0.05],
		[Vector3(-136.0, CoastalLayout.STREET_Y, 112.0), -PI * 0.5 - 0.04],
		[Vector3(-66.5, CoastalLayout.STREET_Y, -38.0), 0.05],
		[Vector3(68.5, CoastalLayout.STREET_Y, -72.0), PI - 0.03],
	]
	for idx_c: int in range(parked_cars.size()):
		var pc: Array = parked_cars[idx_c]
		var cpos: Vector3 = pc[0]
		var cyaw: float = pc[1]
		city.prop_at("covered_car", cpos, cyaw, Vector3.ONE * 1.02)
		if idx_c % 2 == 0:
			city.prop_at("old_tyre", cpos + Vector3(1.55, 0.0, 1.85), float(idx_c) * 0.8, Vector3.ONE * 1.05, Basis(Vector3.RIGHT, PI * 0.5))
			city.prop_at("old_tyre", cpos + Vector3(1.55, 0.16, 1.85), float(idx_c) * 1.3, Vector3.ONE * 1.05, Basis(Vector3.RIGHT, PI * 0.5))
			city.prop_at("wheel_rim", cpos + Vector3(2.15, 0.0, 1.65), float(idx_c) * 1.1, Vector3.ONE * 1.05, Basis(Vector3.RIGHT, PI * 0.5))


func crosswalk_pair(center: Vector2) -> void:
	var y: float = CoastalLayout.STREET_Y + 0.013
	for side: float in [-1.0, 1.0]:
		var cz: float = center.y + side * (HALF_ROAD + 1.55)
		for stripe: int in range(-3, 4):
			city.cube("marking", Vector3(center.x + stripe * 1.25, y, cz),
				Vector3(0.54, 0.018, 2.25), Color("#dbd6be"))
		var cx: float = center.x + side * (HALF_ROAD + 1.55)
		for stripe: int in range(-3, 4):
			city.cube("marking", Vector3(cx, y, center.y + stripe * 1.25),
				Vector3(2.25, 0.018, 0.54), Color("#dbd6be"))


func traffic_signal(base: Vector3, reach: float, green_now: bool) -> void:
	city.cube("rail", base + Vector3.UP * 2.25, Vector3(0.11, 4.5, 0.11), Color("#4c5452"))
	city.cube("rail", base + Vector3(reach * 0.72, 4.35, 0.0), Vector3(1.45, 0.09, 0.09), Color("#4c5452"))
	var box_pos: Vector3 = base + Vector3(reach * 1.32, 4.00, 0.0)
	city.cube("dark", box_pos, Vector3(0.28, 0.86, 0.28), Color("#2c3231"))
	var red_col: Color = Color("#4a1c1a") if green_now else Color("#ff3426")
	var grn_col: Color = Color("#28e072") if green_now else Color("#194028")
	city.cube("traffic_light" if not green_now else "dark",
		box_pos + Vector3(0.0, 0.24, reach * 0.16), Vector3(0.16, 0.16, 0.05), red_col)
	city.cube("traffic_light" if green_now else "dark",
		box_pos + Vector3(0.0, -0.24, reach * 0.16), Vector3(0.16, 0.16, 0.05), grn_col)


func bus_stop(at: Vector2, facing: float) -> void:
	var y: float = CoastalLayout.STREET_Y + 0.14
	for dz: float in [-2.1, 2.1]:
		city.cube("rail", Vector3(at.x - facing * 0.55, y + 1.32, at.y + dz),
			Vector3(0.10, 2.64, 0.10), Color("#4e5957"))
	city.cube("awning", Vector3(at.x + facing * 0.12, y + 2.66, at.y),
		Vector3(1.65, 0.10, 4.85), Color("#586865"), Basis(Vector3.FORWARD, facing * 0.06))
	city.cube("balcony_glass", Vector3(at.x - facing * 0.55, y + 1.36, at.y),
		Vector3(0.05, 2.20, 4.05), Color("#7a9596"))
	city.prop_at("bench", Vector3(at.x - facing * 0.10, y, at.y + 0.45),
		PI * 0.5 if facing > 0.0 else -PI * 0.5, Vector3.ONE * 1.25)
	city.prop_at("trash_can", Vector3(at.x - facing * 0.15, y, at.y + 2.55), 0.3)
	city.prop_at("security_camera", Vector3(at.x - facing * 0.45, y + 2.45, at.y - 1.85),
		PI * 0.5 if facing > 0.0 else -PI * 0.5)
	city.cube("dark", Vector3(at.x - facing * 0.08, y + 1.30, at.y - 2.18),
		Vector3(1.05, 1.85, 0.14), Color("#3b4342"))
	city.cube("streetlamp_glow", Vector3(at.x - facing * 0.08, y + 1.32, at.y - 2.10),
		Vector3(0.86, 1.45, 0.05), Color("#ffe4b0"))


func build_residential_greens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 651305
	for x: float in CoastalLayout.RESIDENTIAL_GREENS:
		var z_start: float = -358.0
		var z_end: float = 458.0
		var span: float = z_end - z_start
		var segs: int = 12
		for i: int in range(segs):
			var first: float = lerpf(z_start, z_end, float(i) / float(segs))
			var last: float = lerpf(z_start, z_end, float(i + 1) / float(segs))
			var center: float = (first + last) * 0.5
			var path_x: float = x + (2.35 if i % 2 == 0 else -2.35)
			var plant_x: float = x - (0.95 if i % 2 == 0 else -0.95)
			city.cube("lawn", Vector3(x, 1.81, center), Vector3(7.6, 0.12, last - first - 0.5),
				Color("#5d7548").lightened(rng.randf() * 0.12))
			pavement(Rect2(path_x - 0.72, first, 1.44, last - first))
			# Dense mature tropical trees & real CC0 shrubs lining the linear park corridor
			for j: int in range(5):
				var z: float = lerpf(first + 4.0, last - 4.0, float(j) / 4.0) + rng.randf_range(-1.8, 1.8)
				var at := Vector3(plant_x + rng.randf_range(-1.4, 1.4), 1.88, z)
				city.tree_at(at, rng.randf_range(1.30, 2.05))
				city.shrub_at(at + Vector3(0.95, 0.0, 1.5), rng.randf_range(0.95, 1.35))
			if i % 3 == 1:
				city.prop_at("bench", Vector3(plant_x, 1.88, center + 0.65), PI * 0.5, Vector3.ONE * 1.25)
				city.prop_at("trash_can", Vector3(plant_x, 1.88, center + 2.20), float(i) * 0.5)
			if i % 2 == 0:
				streetlight(Vector3(path_x + 0.75, CoastalLayout.GROUND_Y, center), 4.8, -1.0)


func paving(at: Vector2, size: Vector2) -> void:
	city.cube("road", Vector3(at.x, CoastalLayout.STREET_Y - 0.09, at.y),
		Vector3(size.x, 0.18, size.y), Color("#464d4b"))


func pavement(area: Rect2) -> void:
	var center: Vector2 = area.get_center()
	city.cube("promenade", Vector3(center.x, CoastalLayout.STREET_Y + 0.04, center.y),
		Vector3(area.size.x, 0.20, area.size.y), Color("#9d9685"))


func alley_paving(area: Rect2, yaw: float = 0.0) -> void:
	var center: Vector2 = area.get_center()
	city.cube("promenade", Vector3(center.x, CoastalLayout.STREET_Y - 0.04, center.y),
		Vector3(area.size.x, 0.14, area.size.y), Color("#585b57"), Basis(Vector3.UP, yaw))


func arterial_road_x(from: float, to: float, z: float) -> void:
	if to - from <= 0.1:
		return
	var cx: float = (from + to) * 0.5
	var length: float = to - from
	paving(Vector2(cx, z), Vector2(length, 2.0 * HALF_ROAD))
	# Double-yellow center divider + dashed white lane dividers
	for off: float in [-0.14, 0.14]:
		city.cube("marking", Vector3(cx, CoastalLayout.STREET_Y + 0.012, z + off),
			Vector3(length - 0.4, 0.016, 0.11), Color("#d6be6b"))
	for lane_off: float in [-2.6, 2.6]:
		for index: int in range(1, int(length / 10.5)):
			road_line(Vector2(from + 10.5 * index, z + lane_off), Vector2(3.1, 0.10))


func arterial_road_z(from: float, to: float, x: float) -> void:
	if to - from <= 0.1:
		return
	var cz: float = (from + to) * 0.5
	var length: float = to - from
	paving(Vector2(x, cz), Vector2(2.0 * HALF_ROAD, length))
	for off: float in [-0.14, 0.14]:
		city.cube("marking", Vector3(x + off, CoastalLayout.STREET_Y + 0.012, cz),
			Vector3(0.11, 0.016, length - 0.4), Color("#d6be6b"))
	for lane_off: float in [-2.6, 2.6]:
		for index: int in range(1, int(length / 10.5)):
			road_line(Vector2(x + lane_off, from + 10.5 * index), Vector2(0.10, 3.1))


func road_line(at: Vector2, size: Vector2) -> void:
	city.cube("marking", Vector3(at.x, CoastalLayout.STREET_Y + 0.012, at.y),
		Vector3(size.x, 0.017, size.y), Color("#d2ceba"))


func main_connector(start_z: float, end_z: float) -> void:
	var south: bool = start_z < 0.0
	var start := Vector3(CoastalLayout.HIGHWAY_X, CoastalLayout.STREET_Y if south else CoastalLayout.ROAD_HEIGHT, start_z)
	var end := Vector3(CoastalLayout.HIGHWAY_X, CoastalLayout.ROAD_HEIGHT if south else CoastalLayout.STREET_Y, end_z)
	var delta: Vector3 = end - start
	var axis := Basis.looking_at(delta.normalized())
	var width: float = CoastalLayout.HIGHWAY_WIDTH
	city.cube("road", (start + end) * 0.5 - axis.y * 0.45, Vector3(width, 0.90, delta.length()), Color("#46504c"), axis)
	for offset: float in [-7.0, -3.45, 0.0, 3.45, 7.0]:
		city.cube("marking", (start + end) * 0.5 + axis.y * 0.015 + Vector3.RIGHT * offset,
			Vector3(0.115, 0.02, delta.length() - 0.7), Color("#c3bea3"), axis)


func build_waterfront() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 67011
	# Organic waterfront clusters flanking the low wave approach corridor (x in -100..50 stays low/open)
	for row: int in range(7):
		var z_base: float = -820.0 + row * 68.0
		if absf(z_base - (-515.0)) < 24.0:
			continue
		for index: int in range(26):
			var x: float = -232.0 + index * 22.8 + rng.randf_range(-4.5, 4.5)
			var z: float = z_base + rng.randf_range(-16.0, 16.0)
			if close_to_axis(x, ARTERIAL_NS, 14.5) or close_to_axis(z, ARTERIAL_EW, 14.5):
				continue
			if x < CoastalLayout.river_bank(z, 1.0) + 18.0:
				continue
			# Waterfront park & lush coastal green belt inside the low wave approach corridor
			if z < -540.0 and x > -98.0 and x < 46.0:
				if (index + row) % 2 == 0:
					coastal_green(Vector2(x, z), rng)
				else:
					distant_building(Vector2(x, z), rng.randf_range(8.0, 22.0), rng, rng.randf_range(-0.18, 0.18))
				continue
			var span: float = absf(x - 6.0)
			var height: float = rng.randf_range(10.0, 28.0) if span < 46.0 else rng.randf_range(22.0, 68.0)
			distant_building(Vector2(x, z), height, rng, rng.randf_range(-0.16, 0.16))

	# Lush waterfront promenade park right along the seawall corridor
	for x: float in [-92.0, -68.0, -44.0, -20.0, 4.0, 28.0, 48.0]:
		coastal_green(Vector2(x, -880.0), rng)
	for tower: Vector3 in CoastalLayout.COASTAL_TOWERS:
		coastal_tower(tower, rng)


func coastal_tower(tower: Vector3, rng: RandomNumberGenerator) -> void:
	var site := Vector2(tower.x, tower.y)
	var height: float = tower.z
	var base: float = CoastalLayout.GROUND_Y
	var width: float = rng.randf_range(14.0, 20.0) + height * 0.068
	var depth: float = rng.randf_range(16.0, 23.0)
	var yaw: float = rng.randf_range(-0.14, 0.14)
	var rot := Basis(Vector3.UP, yaw)
	var origin := Vector3(site.x, base, site.y)
	var tone := Color("#465560").lerp(Color("#8c969c"), rng.randf())
	var shaft: float = height * rng.randf_range(0.70, 0.86)
	var crown_col: Color = [Color("#ffe3a8"), Color("#cfe8ff"), Color("#ffd080")][int(absf(site.x)) % 3]

	city.cube_local(origin, rot, "concrete", Vector3(0.0, 4.4, 0.0), Vector3(width + 4.0, 8.8, depth + 2.8), tone.darkened(0.12))
	city.cube_local(origin, rot, "distant", Vector3(0.0, shaft * 0.5, 0.0), Vector3(width, shaft, depth), tone)
	city.cube_local(origin, rot, "distant", Vector3(width * 0.06, (shaft + height) * 0.5, -1.0),
		Vector3(width * 0.76, height - shaft, depth * 0.78), tone.lightened(0.12))
	# Glowing crown strip & mechanical penthouse
	city.cube_local(origin, rot, "concrete", Vector3(width * 0.06, height + 1.5, -1.0),
		Vector3(width * 0.54, 3.0, depth * 0.56), tone.darkened(0.16))
	city.cube_local(origin, rot, "crown_glow", Vector3(width * 0.06, height + 0.35, -1.0 + depth * 0.39 + 0.12),
		Vector3(width * 0.78, 0.55, 0.24), crown_col)
	var tower_seed: int = city.building_seed_from_site(site)
	for floor_y: int in range(10, int(height) - 2, 5):
		var upper: bool = floor_y >= shaft
		var facade_width: float = width * (0.76 if upper else 1.0)
		var front_z: float = (-1.0 + depth * 0.39) if upper else (depth * 0.5)
		var bias: float = width * 0.06 if upper else 0.0
		var bay_idx: int = 0
		for bay: float in [-0.33, -0.11, 0.11, 0.33]:
			var is_lit: bool = city.window_hash_f(bay_idx, floor_y, 0, tower_seed, 0) < 0.42
			if is_lit:
				var warm: Color = city.pick_lit_window_color(bay_idx, floor_y, 0, tower_seed, true)
				city.cube_local(origin, rot, "lit_window", Vector3(bias + facade_width * bay, floor_y, front_z + 0.09),
					Vector3(facade_width * 0.17, 2.85, 0.18), warm)
			else:
				var glass: Color = city.pick_unlit_window_color(bay_idx, floor_y, 0, tower_seed, Color("#3a5058"), Color("#6b8188"))
				city.cube_local(origin, rot, "window", Vector3(bias + facade_width * bay, floor_y, front_z + 0.09),
					Vector3(facade_width * 0.17, 2.85, 0.18), glass)
			bay_idx += 1
	if height > 100.0:
		var mast: float = 11.0 if site.x < 0 else 15.0
		var mast_x: float = width * 0.12
		city.cube_local(origin, rot, "rail", Vector3(mast_x, height + mast * 0.5, 0.0),
			Vector3(0.65, mast, 0.65), Color("#a79f91"))
		city.cube_local(origin, rot, "beacon", Vector3(mast_x, height + mast + 0.5, 0.0),
			Vector3(0.80, 0.80, 0.80), Color("#ff3426"))


func coastal_green(at: Vector2, rng: RandomNumberGenerator) -> void:
	city.cube("lawn", Vector3(at.x, 1.82, at.y), Vector3(17.0, 0.12, 24.0), Color("#587246"))
	for k: int in range(4):
		var ox: float = rng.randf_range(-6.5, 6.5)
		var oz: float = rng.randf_range(-9.0, 9.0)
		city.tree_at(Vector3(at.x + ox, 1.88, at.y + oz), rng.randf_range(1.25, 1.95))
		city.shrub_at(Vector3(at.x + ox * 0.7 + 1.4, 1.88, at.y + oz * 0.7 - 1.2), rng.randf_range(0.9, 1.4))
	city.prop_at("bench", Vector3(at.x, 1.88, at.y - 9.8), 0.0, Vector3.ONE * 1.25)


func close_to_axis(value: float, axes: Array, tolerance: float) -> bool:
	for axis: float in axes:
		if absf(value - axis) < tolerance:
			return true
	return false


func distant_building(site: Vector2, height: float, rng: RandomNumberGenerator, yaw: float = 0.0) -> void:
	var width: float = rng.randf_range(12.0, 21.0)
	var depth: float = rng.randf_range(11.0, 19.0)
	var tone := Color("#a8a596").lerp(Color("#5d747a"), rng.randf())
	var base: float = CoastalLayout.GROUND_Y
	var origin := Vector3(site.x, base, site.y)
	var rot := Basis(Vector3.UP, yaw)
	city.cube_local(origin, rot, "distant", Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), tone)
	city.cube_local(origin, rot, "roof", Vector3(width * 0.10, height + 1.3, 0.0),
		Vector3(width * 0.56, 2.6, depth * 0.61), tone.darkened(0.14))
	if height > 20.0:
		city.cube_local(origin, rot, "fixture", Vector3(-width * 0.22, height + 1.1, depth * 0.18),
			Vector3(2.2, 1.8, 2.2), Color("#8e9288"))
	var b_seed: int = city.building_seed_from_site(site)
	for index: int in range(int(height / 5.5)):
		var y: float = 3.9 + index * 5.5
		for bay: int in [-1, 0, 1]:
			for side_idx: int in range(2):
				var side: float = -1.0 if side_idx == 0 else 1.0
				var z_face: int = side_idx
				var z_lit: bool = city.window_hash_f(bay + 1, index, z_face, b_seed, 0) < 0.24
				var z_tint: Color = city.pick_lit_window_color(bay + 1, index, z_face, b_seed, height > 34.0) if z_lit \
					else tone.darkened(0.28 + 0.18 * city.window_hash_f(bay + 1, index, z_face, b_seed, 4))
				city.cube_local(origin, rot, "lit_window" if z_lit else "window",
					Vector3(bay * width * 0.28, y, side * (depth * 0.5 + 0.03)),
					Vector3(width * 0.21, 1.85, 0.09), z_tint)
				var x_face: int = 2 + side_idx
				var x_lit: bool = city.window_hash_f(bay + 1, index, x_face, b_seed, 0) < 0.24
				var x_tint: Color = city.pick_lit_window_color(bay + 1, index, x_face, b_seed, height > 34.0) if x_lit \
					else tone.darkened(0.28 + 0.18 * city.window_hash_f(bay + 1, index, x_face, b_seed, 4))
				city.cube_local(origin, rot, "lit_window" if x_lit else "window",
					Vector3(side * (width * 0.5 + 0.03), y, bay * depth * 0.27),
					Vector3(0.09, 1.72, depth * 0.18), x_tint)


func build_blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 250617

	# Organic non-grid city clusters between major arterials (with narrow urban alleys & pocket parks!)
	build_organic_clusters(rng)

	# Lush foreground park just west of the apartment host
	park(Rect2(-38.0, -34.0, 21.0, 62.0))
	park(Rect2(-40.0, 62.0, 22.0, 56.0))
	park(Rect2(-40.0, -142.0, 22.0, 38.0))
	park(Rect2(-40.0, -72.0, 22.0, 34.0))

	# Cozy low-rise urban cluster immediately flanking the apartment's -X green corridor
	for z: float in [-60.5, -45.0, -23.0, -12.0, 14.5, 34.5, 58.0, 74.0]:
		var floors: int = 3 if z < 16.0 else 4 + int(absf(z)) % 4
		var tone := Color("#c1b5a0").lerp(Color("#99a69e"), rng.randf())
		city.apartment_block(Vector2(-1.2, z), 7.2, 8.0, floors, tone, rng, true)
		planter(Vector2(3.85, z + 2.7), Vector2(1.6, 2.4), 1.15)

	# Authored shophouse market alley west of West Harbour Arterial (preserves >= 12 authored signs!)
	alley_paving(Rect2(-178.0, 84.0, 58.0, 58.0))
	for i: int in range(7):
		var x: float = -168.0 + i * 7.2
		shophouse(Vector2(x, 91.0), i, true)
		shophouse(Vector2(x, 133.0), i + 8, i % 2 == 0)


func build_organic_clusters(rng: RandomNumberGenerator) -> void:
	# Subdivide superblocks into irregular, slightly rotated organic clusters & narrow alleys
	# West superblock (-230..-125), Mid-west (-102..-65), Mid-east (90..148), Far-east (172..345)
	var zones := [
		# [x_min, x_max, z_min, z_max, step_x, step_z, max_floors, jitter_yaw]
		[-230.0, -126.0, -350.0, 450.0, 24.0, 26.0, 14, 0.14],
		[-100.0, -66.0, 54.0, 450.0, 22.0, 24.0, 12, 0.10],
		[-42.0, -18.0, -350.0, -155.0, 20.0, 24.0, 6, 0.08],
		[-42.0, -18.0, 132.0, 450.0, 20.0, 24.0, 10, 0.10],
		[46.0, 68.0, 155.0, 450.0, 20.0, 24.0, 13, 0.09],
		[92.0, 146.0, 180.0, 450.0, 22.0, 24.0, 14, 0.12],
		[174.0, 342.0, -350.0, 450.0, 25.0, 27.0, 15, 0.15],
	]
	for zone: Array in zones:
		var x0: float = zone[0]
		var x1: float = zone[1]
		var z0: float = zone[2]
		var z1: float = zone[3]
		var sx: float = zone[4]
		var sz: float = zone[5]
		var max_f: int = zone[6]
		var j_yaw: float = zone[7]
		var cols: int = maxi(1, int((x1 - x0) / sx))
		var rows: int = maxi(1, int((z1 - z0) / sz))
		for c: int in range(cols):
			for r: int in range(rows):
				var cx: float = lerpf(x0 + 8.0, x1 - 8.0, (float(c) + 0.5) / float(cols)) + rng.randf_range(-3.6, 3.6)
				var cz: float = lerpf(z0 + 8.0, z1 - 8.0, (float(r) + 0.5) / float(rows)) + rng.randf_range(-4.0, 4.0)
				if close_to_axis(cx, ARTERIAL_NS, 14.0) or close_to_axis(cz, ARTERIAL_EW, 14.0):
					continue
				# Keep Kowloon Rooftop zone & its north approach corridor reserved for build_rooftop_host
				if cx > 82.0 and cx < 166.0 and cz > -45.0 and cz < 175.0:
					continue
				# Keep shophouse market alley clear
				if cx > -182.0 and cx < -118.0 and cz > 78.0 and cz < 148.0:
					continue
				# Keep tall CBD footprint pockets clear of overlaps
				if cx > 170.0 and cx < 248.0 and cz > -340.0 and cz < -15.0 and (c + r) % 2 == 0:
					continue
				if cx > -206.0 and cx < -124.0 and cz > -340.0 and cz < -10.0 and (c + r) % 2 == 0:
					continue
				# Organic pocket parks with big lush trees sprinkled through the city
				if (c * 3 + r * 5) % 13 == 0:
					park(Rect2(cx - 9.0, cz - 10.0, 18.0, 20.0))
					continue
				var yaw: float = rng.randf_range(-j_yaw, j_yaw)
				var near: bool = absf(cx) < 175.0 and absf(cz) < 180.0
				var bw: float = rng.randf_range(10.5, 16.5)
				var bd: float = rng.randf_range(10.0, 15.5)
				# Narrow dark urban alley strip beside dense cluster buildings
				if (c + r) % 2 == 0:
					alley_paving(Rect2(cx - bw * 0.5 - 2.2, cz - bd * 0.5 - 2.2, bw + 4.4, bd + 4.4), yaw)
				if near:
					var paint: Color = KOWLOON_PAINTS[(c + r * 3) % KOWLOON_PAINTS.size()]
					kowloon_tenement(Vector2(cx, cz), bw, bd, rng.randi_range(4, max_f), paint, yaw, rng, true)
				else:
					distant_building(Vector2(cx, cz), rng.randf_range(12.0, float(max_f) * 3.2), rng, yaw)
				if (c + r) % 3 == 0:
					city.tree_at(Vector3(cx + bw * 0.5 + 2.4, CoastalLayout.GROUND_Y, cz + 1.5), rng.randf_range(1.25, 1.85))


func build_rooftop_host() -> void:
	# 1. Exact protected rooftop host building & recessed ladder access shaft (preserve for rooftop_smoke.gd!)
	var site: Vector2 = CoastalLayout.ROOFTOP_RESERVATION
	var roof_y: float = CoastalLayout.ROOFTOP_DECK_Y
	var body_top: float = roof_y - 0.30
	var base: float = CoastalLayout.GROUND_Y
	var tone := Color("#ada28e")
	var shaft_bottom: float = roof_y - 2.9
	city.cube("concrete", Vector3(site.x, (base + shaft_bottom) * 0.5, site.y),
		Vector3(16.30, shaft_bottom - base, 19.9), tone)
	var shaft: Rect2 = CoastalLayout.ROOF_ACCESS
	for strip: Rect2 in [
		Rect2(-8.15, -9.95, 16.30, shaft.position.y + 9.95),
		Rect2(-8.15, shaft.end.y, 16.30, 9.95 - shaft.end.y),
		Rect2(-8.15, shaft.position.y, shaft.position.x + 8.15, shaft.size.y),
		Rect2(shaft.end.x, shaft.position.y, 8.15 - shaft.end.x, shaft.size.y),
	]:
		var center: Vector2 = site + strip.get_center()
		city.cube("concrete", Vector3(center.x, (shaft_bottom + body_top) * 0.5, center.y),
			Vector3(strip.size.x, body_top - shaft_bottom, strip.size.y), tone)
	var host_seed: int = city.building_seed_from_site(site)
	for i: int in range(10):
		var y: float = base + 1.17 + i * 3.02
		for side: float in [-1.0, 1.0]:
			var face_id: int = 0 if side < 0.0 else 1
			for bay: int in range(5):
				var z: float = site.y + (bay - 2) * 3.39
				var is_lit: bool = city.window_hash_f(bay, i, face_id, host_seed, 0) < 0.16
				city.cube("lit_window" if is_lit else "window", Vector3(site.x + side * 8.17, y + 0.38, z),
					Vector3(0.09, 1.43, 1.93),
					city.pick_lit_window_color(bay, i, face_id, host_seed, false) if is_lit \
						else city.pick_unlit_window_color(bay, i, face_id, host_seed, Color("#5a6c6c"), Color("#788888")))
				city.cube("fixture", Vector3(site.x + side * 8.24, y - 0.34, z + 0.55),
					Vector3(0.37, 0.33, 0.57), tone.lightened(0.13))
			city.cube("concrete", Vector3(site.x + side * 8.24, y - 0.56, site.y),
				Vector3(0.42, 0.17, 19.9), tone.darkened(0.16))
		for bay: int in range(4):
			var x: float = site.x + (bay - 1.5) * 3.33
			var north_lit: bool = city.window_hash_f(bay, i, 2, host_seed, 0) < 0.16
			city.cube("lit_window" if north_lit else "window", Vector3(x, y + 0.37, site.y - 9.96),
				Vector3(1.83, 1.51, 0.09),
				city.pick_lit_window_color(bay, i, 2, host_seed, false) if north_lit else Color("#6b7773"))

	# 2. Dense, gritty Kowloon tenement neighbourhood closely surrounding ROOFTOP_RESERVATION (Images 3, 4, 5)
	# Dark damp Kowloon urban alleys between the tightly packed tong lau blocks
	alley_paving(Rect2(88.0, -30.0, 65.0, 195.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 59208

	# [pos, width(Z), depth(X), floors, paint, yaw]
	# North-facing sightline (x in 114..140, z < 96) is kept 5-8 floors (16-26m < 33.89m deck)
	# so the player looks OVER a dense carpet of cluttered Kowloon rooftops toward the distant sea & wave!
	var kowloon_blocks := [
		# Immediate north rooftop sea (directly visible looking -Z from the rooftop deck)
		[Vector2(126.5, 85.0), 12.2, 14.5, 7, Color("#96a394"), 0.02],
		[Vector2(128.0, 68.5), 13.0, 15.2, 6, Color("#b2a38a"), -0.03],
		[Vector2(124.5, 51.0), 12.6, 14.8, 7, Color("#889d9b"), 0.04],
		[Vector2(129.0, 34.0), 13.2, 15.4, 5, Color("#b5ac9a"), -0.02],
		[Vector2(125.0, 16.5), 12.8, 14.2, 7, Color("#a58876"), 0.03],
		[Vector2(127.5, -2.0), 13.5, 15.0, 6, Color("#979a92"), -0.04],
		[Vector2(126.0, -21.0), 14.0, 15.6, 8, Color("#8fa698"), 0.02],
		# Tight east flank right beside the rooftop (x = 143..147, rises to frame the view!)
		[Vector2(144.5, 109.0), 15.0, 11.4, 13, Color("#9d9d8b"), -0.02],
		[Vector2(145.0, 91.0), 13.4, 11.2, 11, Color("#a8917a"), 0.03],
		[Vector2(144.0, 74.0), 13.8, 11.8, 9, Color("#8b9e96"), -0.03],
		[Vector2(145.5, 56.5), 14.2, 11.4, 10, Color("#b2a892"), 0.02],
		[Vector2(144.5, 39.0), 13.5, 11.6, 9, Color("#959c98"), -0.04],
		[Vector2(145.0, 21.0), 14.0, 11.5, 11, Color("#ab9982"), 0.03],
		[Vector2(144.5, 2.5), 14.4, 11.8, 10, Color("#889a9c"), -0.02],
		[Vector2(145.0, -16.5), 14.0, 12.0, 12, Color("#a69d8e"), 0.04],
		[Vector2(145.5, 128.0), 14.6, 11.6, 12, Color("#8b9991"), 0.02],
		[Vector2(145.0, 147.0), 13.8, 12.0, 11, Color("#b0a18b"), -0.03],
		# Tight west flank right beside the rooftop (x = 104..109, between Financial Blvd x=79 and rooftop)
		[Vector2(107.0, 106.5), 14.8, 11.2, 11, Color("#a59b89"), 0.02],
		[Vector2(106.5, 88.5), 13.6, 11.4, 9, Color("#8fa396"), -0.03],
		[Vector2(107.5, 71.0), 13.2, 11.0, 8, Color("#b4a892"), 0.03],
		[Vector2(106.0, 53.5), 14.0, 11.6, 10, Color("#989f9a"), -0.02],
		[Vector2(107.0, 36.0), 13.4, 11.2, 9, Color("#a88b79"), 0.04],
		[Vector2(106.5, 125.0), 14.2, 11.5, 12, Color("#9c9d8e"), -0.02],
		[Vector2(107.5, 144.0), 13.8, 11.6, 10, Color("#879999"), 0.03],
		[Vector2(92.5, 102.0), 14.5, 10.2, 10, Color("#b0a48e"), -0.03],
		[Vector2(93.0, 83.0), 13.8, 10.4, 11, Color("#92a194"), 0.02],
		[Vector2(92.5, 64.0), 14.2, 10.2, 12, Color("#a69682"), -0.02],
		[Vector2(93.0, 122.0), 14.0, 10.5, 13, Color("#8e9c9a"), 0.03],
		# Rear/south dense tenements immediately behind the rooftop (z = 126..155)
		[Vector2(127.0, 126.5), 13.0, 14.8, 10, Color("#b0a28d"), -0.02],
		[Vector2(126.5, 145.5), 14.0, 15.2, 13, Color("#939d98"), 0.03],
		# East of Kowloon East Arterial (x = 172..188) framing the east horizon from rooftop
		[Vector2(174.5, 104.0), 16.0, 13.5, 15, Color("#989d92"), 0.05],
		[Vector2(175.0, 82.0), 15.5, 13.0, 13, Color("#aba08c"), -0.04],
		[Vector2(174.0, 60.0), 16.2, 13.8, 14, Color("#8c9e9a"), 0.03],
		[Vector2(175.5, 36.0), 15.8, 13.2, 12, Color("#a5917c"), -0.05],
		[Vector2(174.5, 128.0), 16.0, 13.6, 14, Color("#9aa392"), 0.04],
	]
	for b: Array in kowloon_blocks:
		kowloon_tenement(b[0], b[1], b[2], b[3], b[4], b[5], rng, true)

	# Street-level Kowloon neon/lit shop signs & gritty HK alley urban props right below the rooftop
	var hk_signs := ["KOWLOON CAFE", "WING HING", "TAI ON TEA", "GOLDEN DRAGON", "SUN WAH", "JADE NOODLE", "LUCKY MART"]
	for s_idx: int in range(hk_signs.size()):
		var sz: float = 18.0 + float(s_idx) * 14.5
		signboard(hk_signs[s_idx], Vector3(135.2, CoastalLayout.GROUND_Y + 4.2, sz), Vector2(4.2, 0.72), s_idx % 2 == 0)
		city.prop_at("street_lamp_02", Vector3(138.6, CoastalLayout.GROUND_Y + 3.6, sz + 4.0), -PI * 0.5)
		if s_idx % 2 == 0:
			city.prop_at("trash_can", Vector3(137.4, CoastalLayout.GROUND_Y, sz - 2.0), float(s_idx) * 0.6)
			city.prop_at("payphone", Vector3(138.4, CoastalLayout.GROUND_Y + 1.18, sz + 2.5), -PI * 0.5)
		else:
			city.prop_at("power_box", Vector3(138.4, CoastalLayout.GROUND_Y + 1.35, sz - 1.5), -PI * 0.5)
			city.prop_at("wooden_crate", Vector3(137.2, CoastalLayout.GROUND_Y, sz + 1.5), float(s_idx) * 0.4)
			city.prop_at("plastic_crate", Vector3(137.2, CoastalLayout.GROUND_Y + 0.35, sz + 1.5), float(s_idx) * 0.9)
	# Courtyard trees & undergrowth tucked into Kowloon pocket gaps
	planter(Vector2(137.0, 135.5), Vector2(3.2, 4.4), 1.35)
	city.tree_at(Vector3(116.5, CoastalLayout.GROUND_Y, 118.0), 1.40)
	city.shrub_at(Vector3(117.8, CoastalLayout.GROUND_Y, 116.5), 1.15)


func kowloon_tenement(site: Vector2, width: float, depth: float, floors: int, paint: Color,
		yaw: float, rng: RandomNumberGenerator, detailed_roof: bool = true) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var base: float = CoastalLayout.GROUND_Y
	var origin := Vector3(site.x, base, site.y)
	var floor_h: float = 3.04
	var h: float = float(floors) * floor_h
	var grime_col: Color = paint.darkened(0.22)
	var hood_col: Color = paint.darkened(0.14)

	# Main weathered concrete/plaster/brick tenement massing + upper parapet rim
	var wall_group: String = "brick_wall" if (int(absf(site.x * 3.0 + site.y)) % 4 == 0) else "kowloon_wall"
	city.cube_local(origin, rot, wall_group, Vector3(0.0, h * 0.5, 0.0), Vector3(depth, h, width), paint)
	city.cube_local(origin, rot, "concrete", Vector3(0.0, h + 0.14, 0.0), Vector3(depth + 0.34, 0.28, width + 0.34), grime_col)
	for s: float in [-1.0, 1.0]:
		city.cube_local(origin, rot, "concrete", Vector3(s * (depth * 0.5 + 0.04), h + 0.58, 0.0),
			Vector3(0.24, 0.88, width + 0.28), grime_col)
		city.cube_local(origin, rot, "concrete", Vector3(0.0, h + 0.58, s * (width * 0.5 + 0.04)),
			Vector3(depth + 0.28, 0.88, 0.24), grime_col)

	# Ground-floor shopfront awnings (classic HK green/red/blue corrugated canopies)
	var awning_cols := [Color("#2e6656"), Color("#8a3934"), Color("#375772"), Color("#6d5b44")]
	var aw_col: Color = awning_cols[int(absf(site.x + site.y)) % awning_cols.size()]
	city.cube_local(origin, rot, "awning", Vector3(-depth * 0.5 - 0.72, 2.95, 0.0),
		Vector3(1.45, 0.12, width * 0.90), aw_col, Basis(Vector3.FORWARD, 0.14))
	city.cube_local(origin, rot, "awning", Vector3(0.0, 2.95, -width * 0.5 - 0.72),
		Vector3(depth * 0.88, 0.12, 1.45), aw_col.darkened(0.08), Basis(Vector3.RIGHT, -0.14))

	# Weathered Kowloon facade bands: recessed windows, sun hoods, dense AC units & hanging laundry!
	var tenement_seed: int = city.building_seed_from_site(site)
	var bays_z: int = maxi(2, int(width / 2.95))
	var bays_x: int = maxi(2, int(depth / 3.10))
	var laundry_cols := [Color("#d45b52"), Color("#4b7aa8"), Color("#e0d6bc"), Color("#d6a84f"), Color("#689476")]
	var f_step: int = 1 if (detailed_roof and floors <= 13) else 2
	for f: int in range(floors):
		if f > 0 and f % f_step != 0:
			continue
		var y: float = float(f) * floor_h
		var win_h: float = 1.42 if f_step == 1 else 2.25
		# Projecting weathered concrete sun-hoods / eyebrow ledges
		city.cube_local(origin, rot, "concrete", Vector3(-depth * 0.5 - 0.14, y + 2.45, 0.0),
			Vector3(0.42, 0.14, width + 0.12), hood_col)
		city.cube_local(origin, rot, "concrete", Vector3(depth * 0.5 + 0.14, y + 2.45, 0.0),
			Vector3(0.42, 0.14, width + 0.12), hood_col)
		city.cube_local(origin, rot, "concrete", Vector3(0.0, y + 2.45, -width * 0.5 - 0.14),
			Vector3(depth + 0.12, 0.14, 0.42), hood_col)
		city.cube_local(origin, rot, "concrete", Vector3(0.0, y + 2.45, width * 0.5 + 0.14),
			Vector3(depth + 0.12, 0.14, 0.42), hood_col)

		# X-facing walls (-X and +X)
		for side: float in [-1.0, 1.0]:
			var face_id: int = 0 if side < 0.0 else 1
			var wx: float = side * (depth * 0.5 + 0.04)
			for b: int in range(bays_z):
				var wz: float = (float(b) - (bays_z - 1) * 0.5) * (width * 0.84 / float(bays_z))
				var is_lit: bool = city.window_hash_f(b, f, face_id, tenement_seed, 0) < 0.20
				var w_col: Color = city.pick_lit_window_color(b, f, face_id, tenement_seed, false) if is_lit \
					else Color("#3c4b4a").lerp(Color("#6b736c"), rng.randf() * 0.65)
				city.cube_local(origin, rot, "lit_window" if is_lit else "window",
					Vector3(wx, y + 1.56, wz), Vector3(0.08, win_h, 1.85), w_col)
				# Window-mounted AC condenser box (ubiquitous in Hong Kong tenements!)
				if f > 0 and (b + f + int(absf(site.x))) % 2 == 0:
					city.cube_local(origin, rot, "fixture", Vector3(wx + side * 0.24, y + 1.05, wz + 0.52),
						Vector3(0.46, 0.36, 0.58), Color("#b5b2a2").darkened(rng.randf() * 0.18))
					city.cube_local(origin, rot, "dark", Vector3(wx + side * 0.48, y + 1.05, wz + 0.52),
						Vector3(0.04, 0.24, 0.38), Color("#3d4240"))
				# Hanging laundry poles & colorful clothes sticking out of tenement windows
				if detailed_roof and f > 1 and (b * 3 + f * 7 + int(absf(site.y))) % 9 == 0:
					city.cube_local(origin, rot, "rail", Vector3(wx + side * 0.58, y + 1.32, wz),
						Vector3(1.15, 0.04, 0.04), Color("#7a7870"))
					for cl: int in range(2):
						var lc: Color = laundry_cols[(b + f + cl) % laundry_cols.size()]
						city.cube_local(origin, rot, "tarp", Vector3(wx + side * (0.42 + cl * 0.34), y + 0.96, wz),
							Vector3(0.24, 0.62, 0.06), lc)

		# Z-facing walls (-Z and +Z)
		for side: float in [-1.0, 1.0]:
			var face_id: int = 2 if side < 0.0 else 3
			var wz: float = side * (width * 0.5 + 0.04)
			for b: int in range(bays_x):
				var wx: float = (float(b) - (bays_x - 1) * 0.5) * (depth * 0.84 / float(bays_x))
				var is_lit: bool = city.window_hash_f(b, f, face_id, tenement_seed, 0) < 0.20
				var w_col: Color = city.pick_lit_window_color(b, f, face_id, tenement_seed, false) if is_lit \
					else Color("#3d4c4b").lerp(Color("#69706a"), rng.randf() * 0.65)
				city.cube_local(origin, rot, "lit_window" if is_lit else "window",
					Vector3(wx, y + 1.56, wz), Vector3(1.85, win_h, 0.08), w_col)
				if f > 0 and (b + f) % 2 == 1:
					city.cube_local(origin, rot, "fixture", Vector3(wx + 0.52, y + 1.05, wz + side * 0.24),
						Vector3(0.58, 0.36, 0.46), Color("#b0ada0").darkened(rng.randf() * 0.16))

	# 3. Authentic Cluttered Kowloon Rooftop (wire fences, tin shacks, red/blue tarps, dishes, TV aerials, water tanks, laundry!)
	var roof_y: float = h + 0.28
	# Staircase bulkhead
	var bh_x: float = depth * 0.22
	var bh_z: float = -width * 0.22
	city.cube_local(origin, rot, "concrete", Vector3(bh_x, roof_y + 1.25, bh_z),
		Vector3(3.2, 2.5, 3.6), grime_col)
	city.cube_local(origin, rot, "dark", Vector3(bh_x - 1.62, roof_y + 1.05, bh_z),
		Vector3(0.06, 1.65, 0.95), Color("#3d4442"))

	# Rooftop water tank on concrete blocks (iconic HK green or weathered grey tank)
	var tank_col: Color = Color("#2f6f55") if int(absf(site.x + site.y)) % 3 == 0 else Color("#8f948a")
	city.cube_local(origin, rot, "concrete", Vector3(-depth * 0.24, roof_y + 0.35, width * 0.24),
		Vector3(1.8, 0.70, 1.8), grime_col)
	city.cube_local(origin, rot, "fixture", Vector3(-depth * 0.24, roof_y + 1.38, width * 0.24),
		Vector3(1.95, 1.45, 1.95), tank_col)

	if not detailed_roof:
		city.cube_local(origin, rot, "rail", Vector3(bh_x + 0.5, roof_y + 3.6, bh_z),
			Vector3(0.08, 2.6, 0.08), Color("#6d726d"))
		return

	# Corrugated tin rooftop shack / illegal penthouse structure
	var shack_w: float = clampf(width * rng.randf_range(0.32, 0.48), 3.6, 6.2)
	var shack_d: float = clampf(depth * rng.randf_range(0.30, 0.44), 3.4, 5.6)
	var shack_h: float = rng.randf_range(2.2, 2.75)
	var shack_pos := Vector3(-depth * 0.16, roof_y + shack_h * 0.5, -width * 0.14)
	var shack_wall: Color = [Color("#7c8480"), Color("#8e8574"), Color("#728088"), Color("#91776a")][int(absf(site.x * 2.0 + site.y)) % 4]
	city.cube_local(origin, rot, "corrugated", shack_pos, Vector3(shack_d, shack_h, shack_w), shack_wall)
	city.cube_local(origin, rot, "corrugated", shack_pos + Vector3(0.0, shack_h * 0.5 + 0.12, 0.0),
		Vector3(shack_d + 0.55, 0.14, shack_w + 0.55), Color("#5c6360").lerp(Color("#7a5a48"), rng.randf() * 0.55),
		Basis(Vector3.FORWARD, 0.08))

	# Bright red, blue, or green waterproof tarp canopy stretched over rooftop frames (Images 3 & 5!)
	var tarp_roll: int = int(absf(site.x * 3.0 + site.y * 5.0)) % 4
	if tarp_roll != 3:
		var tarp_colors := [Color("#c43a32"), Color("#2c5ea8"), Color("#2f7c5c")]
		var tarp_col: Color = tarp_colors[tarp_roll]
		var tp := Vector3(depth * 0.18, roof_y + 2.15, width * 0.18)
		var tw: float = clampf(width * 0.34, 3.0, 4.8)
		var td: float = clampf(depth * 0.32, 2.8, 4.4)
		city.cube_local(origin, rot, "tarp", tp, Vector3(td, 0.09, tw), tarp_col, Basis(Vector3.FORWARD, 0.06))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				city.cube_local(origin, rot, "rail", Vector3(tp.x + sx * td * 0.45, roof_y + 1.08, tp.z + sz * tw * 0.45),
					Vector3(0.07, 2.15, 0.07), Color("#6a6e6b"))

	# Rooftop wire-mesh / chain-link perimeter fence (posts + top/mid rails + vertical wire struts)
	var fx: float = depth * 0.5 - 0.12
	var fz: float = width * 0.5 - 0.12
	for s: float in [-1.0, 1.0]:
		city.cube_local(origin, rot, "rail", Vector3(0.0, roof_y + 1.72, s * fz), Vector3(depth - 0.2, 0.055, 0.055), Color("#6f6a60"))
		city.cube_local(origin, rot, "rail", Vector3(0.0, roof_y + 1.24, s * fz), Vector3(depth - 0.2, 0.04, 0.04), Color("#6f6a60"))
		city.cube_local(origin, rot, "rail", Vector3(s * fx, roof_y + 1.72, 0.0), Vector3(0.055, 0.055, width - 0.2), Color("#6f6a60"))
		city.cube_local(origin, rot, "rail", Vector3(s * fx, roof_y + 1.24, 0.0), Vector3(0.04, 0.04, width - 0.2), Color("#6f6a60"))
	for p_i: int in range(-2, 3):
		var px: float = float(p_i) * (depth * 0.22)
		var pz: float = float(p_i) * (width * 0.22)
		for s: float in [-1.0, 1.0]:
			city.cube_local(origin, rot, "rail", Vector3(px, roof_y + 1.26, s * fz), Vector3(0.06, 1.08, 0.06), Color("#646058"))
			city.cube_local(origin, rot, "rail", Vector3(s * fx, roof_y + 1.26, pz), Vector3(0.06, 1.08, 0.06), Color("#646058"))

	# Satellite dish (angled pale dish + support pole & LNB feed arm, Image 4!)
	var dish_pos := Vector3(depth * 0.30, roof_y + 1.15, -width * 0.30)
	city.cube_local(origin, rot, "rail", dish_pos + Vector3(0.0, -0.55, 0.0), Vector3(0.09, 1.15, 0.09), Color("#6d726f"))
	city.cube_local(origin, rot, "fixture", dish_pos, Vector3(1.15, 0.14, 1.15), Color("#cfd3ce"),
		Basis(Vector3.RIGHT, 0.68) * Basis(Vector3.UP, 0.45))
	city.cube_local(origin, rot, "rail", dish_pos + Vector3(0.15, 0.35, -0.25), Vector3(0.06, 0.65, 0.06), Color("#5c615f"),
		Basis(Vector3.RIGHT, -0.45))

	# Forest of Kowloon TV Yagi antennas / aerials (2-3 masts per rooftop)
	for a_idx: int in range(3):
		var ax: float = rng.randf_range(-depth * 0.38, depth * 0.38)
		var az: float = rng.randf_range(-width * 0.38, width * 0.38)
		var ah: float = rng.randf_range(2.8, 4.8)
		city.cube_local(origin, rot, "rail", Vector3(ax, roof_y + ah * 0.5, az), Vector3(0.06, ah, 0.06), Color("#757a76"))
		city.cube_local(origin, rot, "rail", Vector3(ax, roof_y + ah * 0.88, az), Vector3(1.65, 0.045, 0.045), Color("#858a86"))
		city.cube_local(origin, rot, "rail", Vector3(ax, roof_y + ah * 0.72, az), Vector3(0.045, 0.045, 1.35), Color("#858a86"))

	# Rooftop hanging laundry line with colorful garments
	var ly: float = roof_y + 1.62
	var lz: float = width * 0.02
	city.cube_local(origin, rot, "rail", Vector3(0.0, ly, lz), Vector3(depth * 0.56, 0.035, 0.035), Color("#7c7a72"))
	for ci: int in range(4):
		var cx: float = lerpf(-depth * 0.22, depth * 0.22, float(ci) / 3.0)
		var c_col: Color = laundry_cols[(ci + int(absf(site.x))) % laundry_cols.size()]
		city.cube_local(origin, rot, "tarp", Vector3(cx, ly - 0.36, lz), Vector3(0.42, 0.68, 0.05), c_col)

	# Real CC0 instanced Kowloon rooftop clutter: AC condenser units, barrels, crates, HVAC airducts!
	var world_roof_base: Vector3 = origin + Vector3(0.0, roof_y, 0.0)
	var ac_p1: Vector3 = world_roof_base + rot * Vector3(-depth * 0.30, 0.0, -width * 0.30)
	var ac_p2: Vector3 = world_roof_base + rot * Vector3(-depth * 0.30 + 1.05, 0.0, -width * 0.30)
	city.prop_at("aircon_rusted", ac_p1, yaw, Vector3.ONE * 1.15)
	city.prop_at("aircon", ac_p2, yaw, Vector3.ONE * 1.10)
	var duct_p: Vector3 = world_roof_base + rot * Vector3(depth * 0.24, 0.0, -width * 0.02)
	city.prop_at("airduct", duct_p, yaw + (PI * 0.5 if int(absf(site.x)) % 2 == 0 else 0.0), Vector3.ONE * 1.15)
	var barrel_p: Vector3 = world_roof_base + rot * Vector3(depth * 0.32, 0.0, width * 0.30)
	city.prop_at("barrel", barrel_p, yaw + 0.4, Vector3.ONE * 1.05)
	city.prop_at("barrel", barrel_p + rot * Vector3(-0.68, 0.0, 0.28), yaw + 1.9, Vector3.ONE * 1.0)
	var crate_p: Vector3 = world_roof_base + rot * Vector3(-depth * 0.28, 0.0, width * 0.06)
	city.prop_at("wooden_crate", crate_p, yaw + 0.22, Vector3.ONE * 1.15)
	city.prop_at("plastic_crate", crate_p + rot * Vector3(0.05, 0.40, -0.04), yaw + 0.85, Vector3.ONE * 1.15)
	city.prop_at("plastic_crate", crate_p + rot * Vector3(0.88, 0.0, 0.22), yaw - 0.35, Vector3.ONE * 1.15)
	# Wall-mounted CC0 fire escape & security camera on selected Kowloon tenements
	if floors >= 6 and int(absf(site.x * 5.0 + site.y * 3.0)) % 3 == 0:
		var fe_pos: Vector3 = origin + rot * Vector3(-depth * 0.5 - 0.72, 3.4, 0.0)
		city.prop_at("fire_escape", fe_pos, yaw - PI * 0.5, Vector3.ONE * 0.92)
	if int(absf(site.x + site.y * 2.0)) % 4 == 0:
		var cam_pos: Vector3 = origin + rot * Vector3(-depth * 0.5 - 0.12, 4.2, width * 0.38)
		city.prop_at("security_camera", cam_pos, yaw - PI * 0.5)
	if floors >= 14:
		city.cube_local(origin, rot, "beacon", Vector3(bh_x, roof_y + 3.2, bh_z),
			Vector3(0.28, 0.28, 0.28), Color("#ff3828"))


func park(site: Rect2) -> void:
	var center: Vector2 = site.get_center()
	city.cube("lawn", Vector3(center.x, 1.83, center.y), Vector3(site.size.x, 0.14, site.size.y), Color("#5c7449"))
	pavement(Rect2(center.x - 1.0, site.position.y, 2.0, site.size.y))
	var rows: int = maxi(3, int(site.size.y / 11.0))
	for side: float in [-1.0, 1.0]:
		for index: int in range(rows):
			var z: float = site.position.y + (float(index) + 0.5) * site.size.y / float(rows)
			var x: float = center.x + side * (site.size.x * 0.34 + sin(z) * 0.95)
			city.tree_at(Vector3(x, 1.90, z), 1.32 + fposmod(absf(z), 9.0) * 0.095)
			city.shrub_at(Vector3(x + 1.2, 1.90, z - 1.5), 1.05 + fposmod(absf(z), 3.0) * 0.15)
		var bx: float = center.x + side * 1.75
		city.prop_at("bench", Vector3(bx, 1.90, center.y), PI * 0.5 if side < 0.0 else -PI * 0.5, Vector3.ONE * 1.28)
		city.prop_at("trash_can", Vector3(bx, 1.90, center.y + 1.65), side * 0.4)


func planter(at: Vector2, size: Vector2, scale: float) -> void:
	city.cube("lawn", Vector3(at.x, 1.88, at.y), Vector3(size.x, 0.24, size.y), Color("#5f784b"))
	city.tree_at(Vector3(at.x, 1.98, at.y), scale)


func shophouse(site: Vector2, index: int, featured: bool) -> void:
	var paints := [Color("#a9957b"), Color("#ad9f88"), Color("#b1b4a1"), Color("#9a9e88"),
		Color("#bbada0"), Color("#9e9180"), Color("#a1aead")]
	var walls: Color = paints[index % paints.size()]
	var width: float = 5.38 + float(index % 3) * 0.38
	var height: float = 6.50 + float(index % 3) * 2.85
	var depth: float = 9.25 + float(index % 2) * 1.20
	var front: float = site.y + depth * 0.5
	var base: float = CoastalLayout.GROUND_Y
	var shop_wall: String = "brick_wall" if (index % 2 == 0) else "kowloon_wall"
	city.cube(shop_wall, Vector3(site.x, base + height / 2.0, site.y), Vector3(width, height, depth), walls)
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", Vector3(site.x + (width / 2.0 - 0.15) * side, base + 1.38, front + 0.43),
			Vector3(0.29, 2.76, 0.43), walls.lightened(0.08))
	city.cube("window", Vector3(site.x, base + 1.05, front + 0.06),
		Vector3(width * 0.76, 2.04, 0.16), Color("#4f5550"))
	var shop_seed: int = city.building_seed_from_site(site)
	for bay: int in [-1, 0, 1]:
		var x: float = site.x + bay * width * 0.24
		var shop_lit: bool = featured and city.window_hash_f(bay + 1, 0, 0, shop_seed, 0) < 0.62
		var shop_color: Color = city.pick_lit_window_color(bay + 1, 0, 0, shop_seed, false) if shop_lit else Color("#52645d")
		city.cube("lit_window" if shop_lit else "window", Vector3(x, base + 1.12, front + 0.166),
			Vector3(width * 0.202, 1.74, 0.082), shop_color)
		city.cube("rail", Vector3(x + width * 0.107, base + 1.13, front + 0.213),
			Vector3(0.070, 1.79, 0.058), Color("#777967"))
		city.cube("concrete", Vector3(x, base + 0.30, front + 0.236),
			Vector3(width * 0.211, 0.22, 0.14), walls.darkened(0.27))
	if featured:
		city.cube("awning", Vector3(site.x - width * 0.29, base + 0.64, front + 1.01),
			Vector3(0.75, 0.075, 0.48), Color("#806b4e"))
		for side: float in [-1.0, 1.0]:
			city.cube("rail", Vector3(site.x - width * 0.29 + side * 0.25, base + 0.29, front + 1.01),
				Vector3(0.057, 0.60, 0.35), Color("#74674e"))
	city.cube("awning", Vector3(site.x, base + 2.54, front + 0.78),
		Vector3(width + 0.12, 0.095, 1.54), paints[(index + 3) % paints.size()].darkened(0.27),
		Basis(Vector3.RIGHT, 0.15))
	for stripe: int in range(7):
		if stripe % 2 == 0:
			city.cube("awning", Vector3(site.x + (stripe - 3.0) * width / 7.0, base + 2.60, front + 0.79),
				Vector3(width / 7.0 - 0.012, 0.027, 1.51), Color("#a28b69"), Basis(Vector3.RIGHT, 0.15))
	for row: int in range(1, 2 + index % 3):
		var y: float = base + 1.4 + 2.72 * row
		city.cube("concrete", Vector3(site.x, y - 0.86, front + 0.12),
			Vector3(width + 0.16, 0.14, 0.32), walls.lightened(0.09))
		for bay: int in [-1, 0, 1]:
			var x: float = site.x + bay * width * 0.276
			var win_lit: bool = city.window_hash_f(bay + 1, row, 0, shop_seed, 0) < 0.24
			city.cube("lit_window" if win_lit else "window", Vector3(x, y, front + 0.032), Vector3(0.82, 1.31, 0.10),
				city.pick_lit_window_color(bay + 1, row, 0, shop_seed, false) if win_lit else Color("#5c7470"))
			city.cube("rail", Vector3(x + 0.44, y, front + 0.092), Vector3(0.17, 1.40, 0.077),
				walls.darkened(0.37))
	if index % 3 != 2:
		for side: float in [-1.0, 1.0]:
			city.cube("roof", Vector3(site.x, base + height + 0.48, site.y + side * depth * 0.25),
				Vector3(width + 0.3, 0.15, depth * 0.55), Color("#76574a").lightened((index % 4) * 0.035),
				Basis(Vector3.RIGHT, 0.25 * side))
	else:
		city.cube("concrete", Vector3(site.x, base + height + 0.21, front),
			Vector3(width + 0.23, 0.49, 0.34), walls.lightened(0.08))
		city.cube("fixture", Vector3(site.x - 0.8, base + height + 0.69, site.y),
			Vector3(1.2, 1.25, 0.9), Color("#8e8d7b"))
	if featured:
		var names := ["KEDAI KOPI", "LOTUS TEA", "JELUTONG", "HAI YU CAFE", "SENG RADIO", "KEDAI BUNGA", "SEA STAR"]
		signboard(names[index % names.size()], Vector3(site.x, base + 3.02, front + 0.19),
			Vector2(width * 0.82, 0.53), index % 3 == 0)
		city.prop_at("wooden_crate", Vector3(site.x + width * 0.33, base, front + 1.15), 0.15, Vector3.ONE * 1.1)
		city.prop_at("plastic_crate", Vector3(site.x + width * 0.33, base + 0.38, front + 1.15), 0.4, Vector3.ONE * 1.1)
		if index % 2 == 0:
			city.prop_at("trash_can", Vector3(site.x - width * 0.34, base, front + 1.25), 0.2)
		if index % 3 == 1:
			city.prop_at("payphone", Vector3(site.x + width * 0.38, base + 1.20, front + 0.18), 0.0)


func signboard(title: String, at: Vector3, size: Vector2, lit: bool) -> void:
	var background: Color = Color("#693c39") if lit else Color("#415951")
	city.cube("signage", at, Vector3(size.x, size.y, 0.13), background)
	var text := Label3D.new()
	text.position = at + Vector3(0, -0.012, 0.087)
	text.text = title
	text.font_size = 30
	text.pixel_size = 0.012
	text.modulate = Color("#ffab97") if lit else Color("#dfd4a3")
	text.outline_size = 2
	text.outline_modulate = background
	text.no_depth_test = false
	text.shaded = not lit
	city.add_child(text)
	if lit:
		for side: float in [-1.0, 1.0]:
			city.cube("streetlamp_glow", at + Vector3(0, side * size.y * 0.45, 0.075),
				Vector3(size.x * 0.95, 0.035, 0.032), Color("#ff8a7a"))


func streetlight(base: Vector3, height: float, outward: float) -> void:
	var scale_f: float = clampf(height / 3.87, 1.05, 1.65)
	var yaw: float = 0.0 if absf(outward) < 0.05 else (-PI * 0.5 if outward > 0.0 else PI * 0.5)
	city.prop_at("street_lamp_01", base, yaw, Vector3.ONE * scale_f)
	city.cube("streetlamp_glow", base + Vector3(outward * 0.28, height - 0.18, 0.0),
		Vector3(0.28, 0.12, 0.28), Color("#ffd898"))


func make_vehicle_signal_material(scale: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = VEHICLE_SIGNAL_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("emission_scale", scale)
	return mat


func build_traffic_panic(total: int, glow_shader: Shader) -> void:
	var hazard_mesh := BoxMesh.new()
	hazard_mesh.material = make_vehicle_signal_material(6.8)
	vehicle_hazards = city.make_instances(4 * total, "VehicleHazards", hazard_mesh)
	vehicle_hazards.visible_instance_count = 0

	brake_glow_material = ShaderMaterial.new()
	brake_glow_material.shader = glow_shader
	brake_glow_material.set_shader_parameter("wet_boost", 0.65)
	var brake_mesh := PlaneMesh.new()
	brake_mesh.size = Vector2(4.4, 9.2)
	brake_mesh.material = brake_glow_material
	vehicle_brake_glows = city.make_instances(total, "VehicleBrakeGlows", brake_mesh)
	vehicle_brake_glows.visible_instance_count = 0


func panic_factor_at(state: OceanState, pos_xz: Vector2, seconds: float) -> float:
	if state == null or not state.tsunami.active:
		return 0.0
	var dist: float = state.tsunami.signed_distance(pos_xz, seconds)
	return clampf((PANIC_WARN_DIST - dist) / (PANIC_WARN_DIST - PANIC_STOP_DIST), 0.0, 1.0)


func clear_traffic_panic() -> void:
	if vehicle_hazards != null:
		vehicle_hazards.visible_instance_count = 0
	if vehicle_brake_glows != null:
		vehicle_brake_glows.visible_instance_count = 0


func update_traffic_panic_vehicle_oriented(slot: int, index: int, pos_xz: Vector2,
		forward_xz: Vector2, right_xz: Vector2, yaw: float, length: float, width: float,
		light_y: float, road_y: float, panic: float, stopped: bool, seconds: float) -> void:
	if vehicle_hazards == null or vehicle_brake_glows == null:
		return
	var braking: bool = stopped or panic > 0.08
	var blink_on: bool = braking and sin(seconds * TAU * 2.15 + float(index) * 1.37) > 0.0
	var front_xz: Vector2 = pos_xz + forward_xz * (length * 0.50 + 0.04)
	var rear_xz: Vector2 = pos_xz - forward_xz * (length * 0.50 + 0.04)
	var amber_col: Color = Color(1.35, 0.72, 0.06) if blink_on else Color(0.06, 0.03, 0.01)
	var hazard_scale := Vector3(0.36, 0.22, 0.14) if blink_on else Vector3(0.001, 0.001, 0.001)
	var rot := Basis(Vector3.UP, yaw)
	var lat_dist: float = width * 0.48
	for end_idx: int in range(2):
		var base_xz: Vector2 = front_xz if end_idx == 0 else rear_xz
		for side: int in range(2):
			var h_xz: Vector2 = base_xz + right_xz * ((side * 2.0 - 1.0) * lat_dist)
			vehicle_hazards.set_instance_transform(slot * 4 + end_idx * 2 + side, Transform3D(
				rot.scaled_local(hazard_scale), Vector3(h_xz.x, light_y + 0.06, h_xz.y)))
			vehicle_hazards.set_instance_color(slot * 4 + end_idx * 2 + side, amber_col)

	var rear_basis := Basis(Vector3.UP, yaw + PI)
	var brake_strength: float = 1.0 if stopped else clampf(panic * 1.45, 0.0, 1.0)
	if brake_strength > 0.05:
		var glow_col: Color = Color(1.85, 0.22, 0.10) * (0.55 + 0.45 * brake_strength)
		if blink_on:
			glow_col = glow_col.lerp(Color(1.95, 1.05, 0.12), 0.42)
		var bg_xz: Vector2 = rear_xz - forward_xz * 3.4
		vehicle_brake_glows.set_instance_transform(slot, Transform3D(
			rear_basis, Vector3(bg_xz.x, road_y + 0.042, bg_xz.y)))
		vehicle_brake_glows.set_instance_color(slot, glow_col)
	else:
		vehicle_brake_glows.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(rear_xz.x, road_y - 2.0, rear_xz.y)))
		vehicle_brake_glows.set_instance_color(slot, Color(0.0, 0.0, 0.0))


func effective_wind_params(state: OceanState, seconds: float) -> Vector2:
	# Safely read dynamic wind_strength & weather_mode (0=Clear, 1=Rainy, 2=Windy, 3=Severe)
	# so tree canopies sway gently in Clear and whip dramatically in Windy / Severe storm gusts.
	var raw_wind: float = 0.55
	var weather_mode: int = 1
	if state != null:
		var wind_var: Variant = state.get("wind_strength")
		raw_wind = float(wind_var) if wind_var != null else state.wind
		var mode_var: Variant = state.get("weather_mode")
		weather_mode = int(mode_var) if mode_var != null else 1
	var mode_mult: float
	var base_turb: float
	var gust_amp: float
	var gust_freq: float
	match weather_mode:
		0: # Clear: gentle coastal breeze
			mode_mult = 0.45
			base_turb = 0.14
			gust_amp = 0.08
			gust_freq = 0.55
		2: # Windy: strong brisk gusts
			mode_mult = 1.65
			base_turb = 0.85
			gust_amp = 0.42
			gust_freq = 1.25
		3: # Severe: violent storm gusts
			mode_mult = 2.35
			base_turb = 1.35
			gust_amp = 0.78
			gust_freq = 2.05
		_: # Rainy (default): steady damp breeze
			mode_mult = 1.0
			base_turb = 0.36
			gust_amp = 0.16
			gust_freq = 0.85
	var gust_pulse: float = (0.5 + 0.5 * sin(seconds * gust_freq + sin(seconds * 0.43))) * gust_amp
	var effective_wind: float = clampf(raw_wind * mode_mult + gust_pulse, 0.14, 3.2)
	var turbulence: float = clampf(base_turb + gust_pulse * 0.65, 0.10, 2.2)
	return Vector2(effective_wind, turbulence)


func finalize_traffic_panic(slot: int, effective_wet: float, daylight_factor: float = 0.18) -> void:
	if vehicle_hazards != null:
		vehicle_hazards.visible_instance_count = 4 * slot
	if vehicle_brake_glows != null:
		vehicle_brake_glows.visible_instance_count = slot
	if brake_glow_material != null:
		brake_glow_material.set_shader_parameter("wet_boost", maxf(effective_wet, 0.42))
		brake_glow_material.set_shader_parameter("daylight_factor", daylight_factor)


func make_seabird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0.0, 0.0, -0.46)
	var chest := Vector3(0.0, -0.05, -0.08)
	var back := Vector3(0.0, 0.07, -0.02)
	var tail_c := Vector3(0.0, 0.02, 0.44)
	var tail_l := Vector3(-0.14, 0.03, 0.46)
	var tail_r := Vector3(0.14, 0.03, 0.46)
	var root_l := Vector3(-0.08, 0.02, -0.06)
	var root_r := Vector3(0.08, 0.02, -0.06)
	var mid_l := Vector3(-0.42, 0.08, -0.02)
	var mid_r := Vector3(0.42, 0.08, -0.02)
	var tip_l := Vector3(-0.84, 0.03, 0.16)
	var tip_r := Vector3(0.84, 0.03, 0.16)
	var trail_l := Vector3(-0.36, 0.01, 0.18)
	var trail_r := Vector3(0.36, 0.01, 0.18)
	var tris := [
		[nose, back, root_l], [nose, root_r, back],
		[nose, root_l, chest], [nose, chest, root_r],
		[back, tail_c, root_l], [back, root_r, tail_c],
		[chest, root_l, tail_c], [chest, tail_c, root_r],
		[back, tail_l, tail_c], [back, tail_c, tail_r],
		[root_l, mid_l, trail_l], [root_l, trail_l, tail_c],
		[mid_l, tip_l, trail_l],
		[root_r, trail_r, mid_r], [root_r, tail_c, trail_r],
		[mid_r, trail_r, tip_r],
	]
	for tri: Array in tris:
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		var n: Vector3 = (b - a).cross(c - a).normalized()
		if n.length_squared() < 0.01:
			n = Vector3.UP
		st.set_normal(n)
		st.add_vertex(a)
		st.set_normal(n)
		st.add_vertex(b)
		st.set_normal(n)
		st.add_vertex(c)
	return st.commit()


func build_seabirds() -> void:
	var shader := Shader.new()
	shader.code = SEABIRD_SHADER_CODE
	seabird_material = ShaderMaterial.new()
	seabird_material.shader = shader
	seabird_material.set_shader_parameter("sim_time", 0.0)

	var mesh: ArrayMesh = make_seabird_mesh()
	mesh.surface_set_material(0, seabird_material)

	seabird_mesh = MultiMesh.new()
	seabird_mesh.transform_format = MultiMesh.TRANSFORM_3D
	seabird_mesh.use_colors = true
	seabird_mesh.use_custom_data = true
	seabird_mesh.mesh = mesh
	seabird_mesh.instance_count = BIRD_COUNT

	var renderer := MultiMeshInstance3D.new()
	renderer.name = "SeabirdFlock"
	renderer.multimesh = seabird_mesh
	renderer.extra_cull_margin = 240.0
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(renderer)

	seabird_specs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41109
	for i: int in range(BIRD_COUNT):
		var center_x: float
		var center_z: float
		var base_y: float
		var warn_dist: float
		if i < 16:
			center_x = rng.randf_range(-52.0, 52.0)
			center_z = rng.randf_range(-340.0, -145.0)
			base_y = rng.randf_range(38.0, 56.0)
			warn_dist = rng.randf_range(620.0, 800.0)
		elif i < 28:
			center_x = rng.randf_range(-85.0, 115.0)
			center_z = rng.randf_range(-120.0, 75.0)
			base_y = rng.randf_range(42.0, 66.0)
			warn_dist = rng.randf_range(760.0, 960.0)
		else:
			center_x = rng.randf_range(-445.0, -305.0)
			center_z = rng.randf_range(-850.0, -640.0)
			base_y = rng.randf_range(14.0, 32.0)
			warn_dist = rng.randf_range(700.0, 920.0)
		var radius_x: float = rng.randf_range(16.0, 38.0)
		var radius_z: float = rng.randf_range(14.0, 34.0)
		var angular_speed: float = rng.randf_range(0.20, 0.36) * (1.0 if i % 2 == 0 else -1.0)
		var phase: float = rng.randf_range(0.0, TAU)
		var scale_f: float = rng.randf_range(1.25, 1.85)
		var tone: Color = Color("#cfd5d9").lerp(Color("#8c969e"), rng.randf() * 0.65)
		seabird_mesh.set_instance_color(i, tone)
		seabird_specs.append({
			"cx": center_x, "cz": center_z, "y": base_y,
			"rx": radius_x, "rz": radius_z,
			"omega": angular_speed, "phase": phase,
			"scale": scale_f,
			"flee_speed": rng.randf_range(22.0, 32.0),
			"flee_climb": rng.randf_range(8.0, 18.0),
			"weave_amp": rng.randf_range(6.0, 16.0),
			"weave_freq": rng.randf_range(0.75, 1.45),
			"warn_dist": warn_dist,
		})
	update_seabirds(null, 0.0)


func update_seabirds(state: OceanState, seconds: float) -> void:
	if seabird_mesh == null:
		return
	if seabird_material != null:
		seabird_material.set_shader_parameter("sim_time", seconds)
	var active: bool = state != null and state.tsunami.active
	var wave_dir := Vector2(0.0, 1.0)
	var wave_speed: float = 25.0
	var start_time: float = 0.0
	var start_dist: float = 2000.0
	if active:
		wave_dir = state.tsunami.direction()
		wave_speed = maxf(state.tsunami.speed, 1.0)
		start_time = state.tsunami.start_time
		start_dist = state.tsunami.start_distance

	for i: int in range(seabird_specs.size()):
		var spec: Dictionary = seabird_specs[i]
		var cx: float = spec.cx
		var cz: float = spec.cz
		var base_y: float = spec.y
		var rx: float = spec.rx
		var rz: float = spec.rz
		var omega: float = spec.omega
		var phase: float = spec.phase
		var scale_f: float = spec.scale

		var theta: float = phase + seconds * omega
		var orbit_pos := Vector3(
			cx + cos(theta) * rx,
			base_y + sin(theta * 2.0 + phase) * 2.4,
			cz + sin(theta) * rz)
		var orbit_vel := Vector3(
			-sin(theta) * rx * omega,
			cos(theta * 2.0 + phase) * 4.8 * omega,
			cos(theta) * rz * omega)

		var pos: Vector3 = orbit_pos
		var vel: Vector3 = orbit_vel
		var panic: float = 0.0
		if active:
			var warn_dist: float = spec.warn_dist
			var flee_start: float = start_time + (cz + start_dist - warn_dist) / wave_speed
			var flee_age: float = maxf(0.0, seconds - flee_start)
			if flee_age > 0.0:
				panic = clampf(flee_age / 5.5, 0.0, 1.0)
				var smooth_p: float = panic * panic * (3.0 - 2.0 * panic)
				var flee_spd: float = spec.flee_speed
				var flee_dist: float = flee_spd * (flee_age - 2.2 * (1.0 - exp(-flee_age / 2.2)))
				var weave_amp: float = spec.weave_amp
				var weave_freq: float = spec.weave_freq
				var lateral_dir := Vector2(wave_dir.y, -wave_dir.x)
				var weave: float = sin(flee_age * weave_freq + phase) * weave_amp * smooth_p
				var weave_v: float = cos(flee_age * weave_freq + phase) * weave_amp * weave_freq * smooth_p
				var climb: float = spec.flee_climb * (1.0 - exp(-flee_age * 0.16))
				var climb_v: float = spec.flee_climb * 0.16 * exp(-flee_age * 0.16)
				pos = orbit_pos.lerp(Vector3(cx, base_y, cz), smooth_p * 0.55) \
					+ Vector3(wave_dir.x * flee_dist + lateral_dir.x * weave,
						climb + sin(flee_age * 2.3 + phase) * 1.4,
						wave_dir.y * flee_dist + lateral_dir.y * weave)
				var cur_spd: float = flee_spd * (1.0 - exp(-flee_age / 2.2))
				vel = orbit_vel * (1.0 - smooth_p * 0.75) \
					+ Vector3(wave_dir.x * cur_spd + lateral_dir.x * weave_v,
						climb_v,
						wave_dir.y * cur_spd + lateral_dir.y * weave_v)

		if vel.length_squared() < 0.01:
			vel = Vector3(0.0, 0.0, 1.0)
		var heading: Vector3 = vel.normalized()
		var basis := Basis.looking_at(heading, Vector3.UP)
		var bank: float = clampf(-omega * 1.35 * (1.0 - panic * 0.7) + sin(seconds * 1.7 + phase) * 0.24 * panic, -0.55, 0.55)
		basis = basis.rotated(basis.z, bank).scaled_local(Vector3.ONE * scale_f)
		seabird_mesh.set_instance_transform(i, Transform3D(basis, pos))

		var flap_rate: float = lerpf(5.2 + fposmod(phase, 1.8), 12.8 + fposmod(phase * 1.7, 3.2), panic)
		var flap_amp: float = lerpf(0.28, 0.54, panic)
		seabird_mesh.set_instance_custom_data(i, Color(phase * 3.1, flap_rate, flap_amp, panic))


func build_flood_debris() -> void:
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.76
	box.material = mat

	debris_mesh = city.make_instances(DEBRIS_COUNT, "FloodDebris", box, false, 220.0)
	debris_mesh.visible_instance_count = 0

	debris_specs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 88321
	var plank_colors := [Color("#6e5943"), Color("#5b4938"), Color("#7a664e"), Color("#4f4337")]
	var crate_colors := [Color("#8b6e49"), Color("#516670"), Color("#7d5740"), Color("#6c7258")]
	var barrier_colors := [Color("#c85c2a"), Color("#d2ccc0"), Color("#b86b2d")]

	for i: int in range(DEBRIS_COUNT):
		var in_river: bool = i < 22
		var anchor := Vector2.ZERO
		if in_river:
			var rz: float = rng.randf_range(-790.0, -520.0)
			var section: Vector2 = CoastalLayout.river_section(rz)
			var lateral: float = rng.randf_range(-section.y * 0.72, section.y * 0.72)
			anchor = Vector2(section.x + lateral, rz)
			if anchor.distance_to(CoastalLayout.SHIP_CENTER) < 44.0:
				anchor.y -= 56.0
		elif i < 40:
			anchor = Vector2(rng.randf_range(-42.0, 48.0), rng.randf_range(-165.0, -72.0))
		else:
			anchor = Vector2(rng.randf_range(-105.0, 145.0), rng.randf_range(-245.0, 95.0))
			if absf(anchor.x) < 12.0 and absf(anchor.y) < 14.0:
				anchor.x += 22.0 if anchor.x >= 0.0 else -22.0

		var kind: int = i % 3
		var dims := Vector3.ONE
		var tint := Color.WHITE
		if kind == 0:
			dims = Vector3(rng.randf_range(0.55, 0.82), rng.randf_range(0.24, 0.34), rng.randf_range(3.6, 5.4))
			tint = plank_colors[i % plank_colors.size()]
		elif kind == 1:
			dims = Vector3(rng.randf_range(1.65, 2.50), rng.randf_range(1.20, 1.65), rng.randf_range(2.10, 3.05))
			tint = crate_colors[i % crate_colors.size()]
		else:
			dims = Vector3(rng.randf_range(2.20, 2.95), rng.randf_range(0.95, 1.22), rng.randf_range(0.45, 0.62))
			tint = barrier_colors[i % barrier_colors.size()]

		debris_specs.append({
			"anchor": anchor,
			"in_river": in_river,
			"dims": dims,
			"color": tint,
			"seed": rng.randf_range(0.0, 1.0),
			"yaw": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-0.32, 0.32),
			"drift_rate": rng.randf_range(1.8, 3.8),
			"max_drift": rng.randf_range(42.0, 95.0),
		})


func update_flood_debris(state: OceanState, seconds: float) -> void:
	if debris_mesh == null:
		return
	if state == null or not state.tsunami.active:
		debris_mesh.visible_instance_count = 0
		return

	var tsunami: TsunamiEvent = state.tsunami
	var speed: float = maxf(tsunami.speed, 1.0)
	var surge_end: float = tsunami.surge_duration + 18.0
	var slot: int = 0

	for i: int in range(debris_specs.size()):
		var spec: Dictionary = debris_specs[i]
		var anchor: Vector2 = spec.anchor
		var in_river: bool = spec.in_river
		var t_arrive: float = tsunami.start_time + (tsunami.signed_distance(anchor, tsunami.start_time) - 85.0) / speed
		if seconds < t_arrive:
			continue
		var age: float = seconds - t_arrive
		var dir: Vector2 = tsunami.local_direction(anchor, seconds)
		var flow: Vector2 = state.horizontal_flow_at(anchor, seconds)
		var drift_rate: float = spec.drift_rate
		var max_drift: float = spec.max_drift
		var advance_age: float = minf(age, surge_end)
		var recede_age: float = maxf(0.0, age - surge_end)
		var drift_dist: float = minf(advance_age * drift_rate, max_drift) - minf(recede_age * drift_rate * 0.45, max_drift * 0.65)
		var pos_xz: Vector2 = anchor + dir * drift_dist + flow.limit_length(6.0) * 0.35

		if absf(pos_xz.x) < 6.5 and absf(pos_xz.y) < 6.5:
			continue
		if pos_xz.distance_to(CoastalLayout.SHIP_CENTER) < 38.0:
			continue

		var surface: Vector3 = state.surface_at(pos_xz, seconds)
		var water_y: float = surface.x
		var floor_y: float = 0.0 if in_river else CoastalLayout.GROUND_Y
		if water_y < floor_y + 0.50:
			continue

		var seed_v: float = spec.seed
		var dims: Vector3 = spec.dims
		var bob: float = sin(seconds * (1.7 + seed_v * 1.2) + seed_v * 23.0) * 0.11
		var submerge_offset: float = dims.y * 0.10
		var pos := Vector3(pos_xz.x, water_y + bob - submerge_offset, pos_xz.y)

		var wave_normal := Vector3(-surface.y, 1.0, -surface.z).normalized()
		var yaw: float = spec.yaw + age * spec.spin
		var rock_x: float = sin(seconds * (1.4 + seed_v * 0.9) + seed_v * 11.0) * 0.14
		var rock_z: float = cos(seconds * (1.2 + seed_v * 0.8) + seed_v * 17.0) * 0.16
		var tilt_q := Quaternion(Vector3.UP, wave_normal)
		var basis := Basis(tilt_q) * Basis.from_euler(Vector3(rock_x, yaw, rock_z))
		basis = basis.scaled_local(dims)

		debris_mesh.set_instance_transform(slot, Transform3D(basis, pos))
		debris_mesh.set_instance_color(slot, spec.color)
		slot += 1

	debris_mesh.visible_instance_count = slot
