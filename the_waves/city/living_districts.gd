extends RefCounted

## Dry land and streets share stated elevations. The only cut in the mainland
## is the river, well west of the apartment and terminating inland at -381 m.
const WEST := -450.0
const EAST := 413.0
const NORTH := 508.0
const HALF_ROAD := 3.3
const WALK := 1.24
const WEST_AXES := [-241.0, -183.0, -113.0, -54.0, -10.0]
const EAST_AXES := [34.0, 79.0, 114.0, 159.0, 226.0, 294.0, 357.0]
const CROSS_AXES := [-370.0, -287.0, -196.0, -102.0, -36.0, 23.0, 82.0, 144.0, 256.0, 358.0, 470.0]
const EAST_CROSS_AXES := [-370.0, -278.0, -176.0, -84.0, -36.0, 23.0, 82.0, 144.0, 233.0, 354.0, 470.0]
const WATERFRONT_AXES := [-842.0, -761.0, -674.0, -594.0, -515.0, -438.0, -370.0]
const WARM_WINDOWS := [Color("#f5ca82"), Color("#e8aa5e"), Color("#dfd2b0"), Color("#f0b86e"), Color("#d6c49a")]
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
	for z: float in [-515.0, -438.0]:
		waterfront_crossing(z)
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
			city.cube("fixture", Vector3(x + side * 1.10, 2.19, z),
				Vector3(0.51, 0.55, 0.53), Color("#686558"))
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
		surface.add_vertex(point)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color("#85877a")
	mesh.material_override = finish
	city.add_child(mesh)
	var low: float = minf(x0, x1) if outer < x0 else outer
	var high: float = maxf(x0, x1) if outer < x0 else outer
	var origin: float = outer if outer < x0 else high
	var edge: float = low if outer < x0 else maxf(x0, x1)
	city.land_footprints.append(Rect2(minf(origin, edge), z0, absf(origin - edge), z1-z0))


func build_berth_waterfront() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7418
	for i: int in range(20):
		var z: float = -872.0 + i * 21.0
		var section: Vector2 = CoastalLayout.river_section(z)
		for side: float in [-1.0, 1.0]:
			var x: float = section.x + side * (section.y + 10.0 + float(i % 3) * 2.2)
			var floors: int = 2 + (i * 7) % 5
			city.apartment_block(Vector2(x, z), 12.5, 11.8, floors,
				Color("#a09582").lerp(Color("#7c8987"), rng.randf()), rng, false)
			city.tree_at(Vector3(x - side * 5.0, CoastalLayout.GROUND_Y, z + 8.5), 1.20 + (i % 4) * 0.19)
			if i % 2 == 0:
				var lamp_x: float = section.x + side * (section.y + 3.2)
				streetlight(Vector3(lamp_x, CoastalLayout.GROUND_Y, z + 3.0), 5.4, -side)


func land(x0: float, x1: float, z0: float, z1: float) -> void:
	# Adjacent slabs have matching edges and top elevation, so they obscure the
	# normal swells and expose the same continuous surface when inundated.
	var bottom := -8.0
	var top: float = CoastalLayout.GROUND_Y
	city.cube("terrain", Vector3((x0 + x1) * 0.5, (bottom + top) * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, top - bottom, z1 - z0), Color("#85877a"))


func build_local_network() -> void:
	build_grid(WEST_AXES, CROSS_AXES, false, false, CoastalLayout.RESIDENTIAL_GREENS[0])
	build_grid(EAST_AXES, EAST_CROSS_AXES, false, false, CoastalLayout.RESIDENTIAL_GREENS[1])
	build_residential_greens()
	for z: float in [CROSS_AXES.front(), CROSS_AXES.back()]:
		# These cross streets connect the two parallel networks beyond the
		# highway ends. Highway access uses deliberate height transitions.
		road_x(WEST_AXES.back() + HALF_ROAD, EAST_AXES.front() - HALF_ROAD, z)
	main_connector(-370.0 + HALF_ROAD, CoastalLayout.HIGHWAY_START)
	main_connector(CoastalLayout.HIGHWAY_END, 470.0 - HALF_ROAD)
	city.cube("concrete", Vector3(CoastalLayout.HIGHWAY_X, (CoastalLayout.GROUND_Y + CoastalLayout.ROAD_HEIGHT - 0.39) * 0.5,
		(CoastalLayout.HIGHWAY_START + CoastalLayout.HIGHWAY_END) * 0.5),
		Vector3(CoastalLayout.HIGHWAY_WIDTH - 0.4, CoastalLayout.ROAD_HEIGHT - 0.39 - CoastalLayout.GROUND_Y,
			CoastalLayout.HIGHWAY_LENGTH), Color("#8a8576"))
	for z: float in [-327.0, -287.0, -226.0, -167.0, -110.0, -62.0, 1.0, 60.0, 119.0, 182.0, 248.0]:
		for side: float in [-1.0, 1.0]:
			var x: float = CoastalLayout.HIGHWAY_X + side * 12.05
			planter(Vector2(x, z), Vector2(1.8, 4.6), 0.88 + fposmod(absf(z), 7.0) * 0.05)


func build_street_life() -> void:
	# Crosswalks and traffic signals at foreground intersections near apartment and rooftop
	var sets := [
		[WEST_AXES, CROSS_AXES, CoastalLayout.RESIDENTIAL_GREENS[0]],
		[EAST_AXES, EAST_CROSS_AXES, CoastalLayout.RESIDENTIAL_GREENS[1]],
	]
	for group: Array in sets:
		var xs: Array = group[0]
		var zs: Array = group[1]
		var green_x: float = group[2]
		for x: float in xs:
			if x == green_x or absf(x) > 165.0:
				continue
			for z: float in zs:
				if z < -200.0 or z > 150.0:
					continue
				crosswalk_pair(Vector2(x, z))
				var phase: int = (int(absf(x)) + int(absf(z))) % 2
				traffic_signal(Vector3(x + HALF_ROAD + 0.55, CoastalLayout.GROUND_Y, z + HALF_ROAD + 0.55), -1.0, phase == 0)
				traffic_signal(Vector3(x - HALF_ROAD - 0.55, CoastalLayout.GROUND_Y, z - HALF_ROAD - 0.55), 1.0, phase != 0)
	# Warm streetlamps along foreground avenues (visible from apartment & rooftop)
	for x: float in [-113.0, -54.0, 79.0, 114.0, 159.0]:
		for i: int in range(11):
			var z: float = -260.0 + i * 42.0
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			streetlight(Vector3(x + side * (HALF_ROAD + 0.65), CoastalLayout.GROUND_Y, z), 5.4, -side)
	# Sheltered HK/SG bus stops on sidewalks near foreground roads
	var stops := [
		[Vector2(-54.0 + HALF_ROAD + 1.15, -62.0), -1.0],
		[Vector2(-54.0 - HALF_ROAD - 1.15, 52.0), 1.0],
		[Vector2(79.0 + HALF_ROAD + 1.15, -58.0), -1.0],
		[Vector2(79.0 - HALF_ROAD - 1.15, 48.0), 1.0],
		[Vector2(114.0 + HALF_ROAD + 1.15, 56.0), -1.0],
		[Vector2(114.0 - HALF_ROAD - 1.15, 112.0), 1.0],
		[Vector2(-113.0 + HALF_ROAD + 1.15, -140.0), -1.0],
	]
	for stop: Array in stops:
		bus_stop(stop[0], stop[1])


func crosswalk_pair(center: Vector2) -> void:
	var y: float = CoastalLayout.STREET_Y + 0.013
	# Zebra stripes across the north/south and east/west approaches (group "marking" only)
	for side: float in [-1.0, 1.0]:
		var cz: float = center.y + side * (HALF_ROAD + 1.55)
		for stripe: int in range(-2, 3):
			city.cube("marking", Vector3(center.x + stripe * 1.05, y, cz),
				Vector3(0.46, 0.018, 2.05), Color("#dbd6be"))
		var cx: float = center.x + side * (HALF_ROAD + 1.55)
		for stripe: int in range(-2, 3):
			city.cube("marking", Vector3(cx, y, center.y + stripe * 1.05),
				Vector3(2.05, 0.018, 0.46), Color("#dbd6be"))


func traffic_signal(base: Vector3, reach: float, green_now: bool) -> void:
	city.cube("rail", base + Vector3.UP * 2.15, Vector3(0.11, 4.3, 0.11), Color("#4c5452"))
	city.cube("rail", base + Vector3(reach * 0.72, 4.18, 0.0), Vector3(1.45, 0.09, 0.09), Color("#4c5452"))
	var box_pos: Vector3 = base + Vector3(reach * 1.32, 3.85, 0.0)
	city.cube("dark", box_pos, Vector3(0.28, 0.86, 0.28), Color("#2c3231"))
	var red_col: Color = Color("#4a1c1a") if green_now else Color("#ff3426")
	var grn_col: Color = Color("#28e072") if green_now else Color("#194028")
	city.cube("traffic_light" if not green_now else "dark",
		box_pos + Vector3(0.0, 0.24, reach * 0.16), Vector3(0.16, 0.16, 0.05), red_col)
	city.cube("traffic_light" if green_now else "dark",
		box_pos + Vector3(0.0, -0.24, reach * 0.16), Vector3(0.16, 0.16, 0.05), grn_col)


func bus_stop(at: Vector2, facing: float) -> void:
	var y: float = CoastalLayout.STREET_Y + 0.14
	# Steel shelter posts + cantilevered roof + tinted back glass + bench + warm backlit map panel
	for dz: float in [-2.1, 2.1]:
		city.cube("rail", Vector3(at.x - facing * 0.55, y + 1.32, at.y + dz),
			Vector3(0.10, 2.64, 0.10), Color("#4e5957"))
	city.cube("awning", Vector3(at.x + facing * 0.12, y + 2.66, at.y),
		Vector3(1.65, 0.10, 4.85), Color("#586865"), Basis(Vector3.FORWARD, facing * 0.06))
	city.cube("balcony_glass", Vector3(at.x - facing * 0.55, y + 1.36, at.y),
		Vector3(0.05, 2.20, 4.05), Color("#7a9596"))
	city.cube("fixture", Vector3(at.x - facing * 0.15, y + 0.48, at.y + 0.45),
		Vector3(0.46, 0.10, 2.35), Color("#8c7356"))
	# Warm backlit route-map lightbox at one end of the shelter
	city.cube("dark", Vector3(at.x - facing * 0.08, y + 1.30, at.y - 2.18),
		Vector3(1.05, 1.85, 0.14), Color("#3b4342"))
	city.cube("streetlamp_glow", Vector3(at.x - facing * 0.08, y + 1.32, at.y - 2.10),
		Vector3(0.86, 1.45, 0.05), Color("#ffe4b0"))


func build_grid(xs: Array, zs: Array, first_row_exists: bool = false, last_row_exists: bool = false, green_axis: float = INF) -> void:
	for row: int in range(zs.size()):
		var z: float = zs[row]
		if not (row == 0 and first_row_exists or row == zs.size() - 1 and last_row_exists):
			for i: int in range(xs.size()):
				var x: float = xs[i]
				if x != green_axis or row == 0 or row == zs.size() - 1:
					paving(Vector2(x, z), Vector2.ONE * HALF_ROAD * 2.0)
				else:
					# Pedestrian paving continues through the former junction.
					pavement(Rect2(x - HALF_ROAD, z - HALF_ROAD, HALF_ROAD * 2.0, HALF_ROAD * 2.0))
				if i > 0:
					road_x(xs[i - 1] + HALF_ROAD, x - HALF_ROAD, z)
		if row == 0:
			continue
		for x: float in xs:
			if x != green_axis:
				road_z(zs[row - 1] + HALF_ROAD, z - HALF_ROAD, x)
	for i: int in range(xs.size() - 1):
		for j: int in range(zs.size() - 1):
			var start := Vector2(xs[i] + HALF_ROAD, zs[j] + HALF_ROAD)
			var end := Vector2(xs[i + 1] - HALF_ROAD, zs[j + 1] - HALF_ROAD)
			pavement(Rect2(start, Vector2(end.x - start.x, WALK)))
			pavement(Rect2(Vector2(start.x, end.y - WALK), Vector2(end.x - start.x, WALK)))
			pavement(Rect2(Vector2(start.x, start.y + WALK), Vector2(WALK, end.y - start.y - 2.0 * WALK)))
			pavement(Rect2(Vector2(end.x - WALK, start.y + WALK), Vector2(WALK, end.y - start.y - 2.0 * WALK)))


func build_residential_greens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 651305
	for x: float in CoastalLayout.RESIDENTIAL_GREENS:
		for i: int in range(CROSS_AXES.size() - 1):
			var first: float = CROSS_AXES[i] + HALF_ROAD
			var last: float = CROSS_AXES[i + 1] - HALF_ROAD
			var center: float = (first + last) * 0.5
			var path_x: float = x + (2.12 if i % 2 == 0 else -2.12)
			var plant_x: float = x - (1.05 if i % 2 == 0 else -1.05)
			city.cube("lawn", Vector3(x, 1.81, center), Vector3(6.60, 0.12, last - first), Color("#697a53").lightened(rng.randf() * 0.13))
			pavement(Rect2(path_x - 0.68, first, 1.36, last - first))
			for j: int in range(6):
				var z: float = first + (j + 0.53) * (last - first) / 6.0 + rng.randf_range(-1.0, 1.0)
				var at := Vector3(plant_x + rng.randf_range(-0.95, 0.95), 1.88, z)
				if (j == 1 or j == 3) and i % 4 == 1:
					continue
				city.tree_at(at, rng.randf_range(0.84, 1.68))
				city.cube("canopy", at + Vector3(0.87, 0.38, 1.7),
					Vector3(1.52, 0.73, 1.22), Color("#6c8050").darkened(rng.randf() * 0.20))
			if i % 4 == 1:
				cottage(Vector2(plant_x, center - 4.0), i)
			if i % 3 == 2:
				city.cube("fixture", Vector3(plant_x, 2.27, center + 0.65),
					Vector3(0.36, 0.21, 1.66), Color("#83694c"))
			if i % 2 == 0:
				streetlight(Vector3(path_x + 0.72, CoastalLayout.GROUND_Y, center), 4.6, -1.0)


func cottage(site: Vector2, index: int) -> void:
	var paint: Color = [Color("#b4ae8c"), Color("#aba18b"), Color("#98a194")][index % 3]
	city.cube("concrete", Vector3(site.x, 3.18, site.y), Vector3(3.55, 2.68, 5.9), paint)
	for side: float in [-1.0, 1.0]:
		city.cube("roof", Vector3(site.x + side * 0.92, 4.79, site.y),
			Vector3(2.19, 0.17, 6.48), Color("#766054"), Basis(Vector3.BACK, -side * 0.27))
	city.cube("lit_window" if index % 2 == 0 else "window",
		Vector3(site.x + 0.87, 3.27, site.y - 2.976), Vector3(0.78, 0.91, 0.05),
		WARM_WINDOWS[index % WARM_WINDOWS.size()] if index % 2 == 0 else Color("#646d62"))
	city.cube("fixture", Vector3(site.x - 0.54, 2.84, site.y - 2.991), Vector3(0.78, 2.03, 0.06), Color("#6e6656"))


func paving(at: Vector2, size: Vector2) -> void:
	city.cube("road", Vector3(at.x, CoastalLayout.STREET_Y - 0.09, at.y),
		Vector3(size.x, 0.18, size.y), Color("#505653"))


func pavement(area: Rect2) -> void:
	var center: Vector2 = area.get_center()
	city.cube("promenade", Vector3(center.x, CoastalLayout.STREET_Y + 0.04, center.y),
		Vector3(area.size.x, 0.20, area.size.y), Color("#aaa28e"))


func road_x(from: float, to: float, z: float) -> void:
	paving(Vector2((from + to) * 0.5, z), Vector2(to - from, 2.0 * HALF_ROAD))
	for index: int in range(1, int((to - from) / 9.0)):
		road_line(Vector2(from + 9.0 * index, z), Vector2(2.45, 0.095))


func road_z(from: float, to: float, x: float) -> void:
	paving(Vector2(x, (from + to) * 0.5), Vector2(2.0 * HALF_ROAD, to - from))
	for index: int in range(1, int((to - from) / 9.0)):
		road_line(Vector2(x, from + 9.0 * index), Vector2(0.095, 2.45))


func road_line(at: Vector2, size: Vector2) -> void:
	city.cube("marking", Vector3(at.x, CoastalLayout.STREET_Y + 0.011, at.y),
		Vector3(size.x, 0.017, size.y), Color("#c6c2a9"))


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


func waterfront_crossing(z: float) -> void:
	var section: Vector2 = CoastalLayout.river_section(z)
	var west: float = section.x - section.y - 8.0
	var east: float = section.x + section.y
	var center: float = (west + east) * 0.5
	paving(Vector2(center, z), Vector2(east - west, 2.0 * HALF_ROAD))
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", Vector3(center, 1.16, z + side * 2.82),
			Vector3(east - west, 1.36, 0.52), Color("#8b8576"))
		city.cube("rail", Vector3(center, 2.31, z + side * 3.2),
			Vector3(east - west, 0.79, 0.16), Color("#726b5b"))
	for x: float in [center - 8.0, center + 8.0]:
		city.cube("concrete", Vector3(x, 0.0, z), Vector3(1.25, 3.8, 4.0), Color("#9a9582"))


func build_waterfront() -> void:
	var core := [-241.0, -183.0, -113.0, -54.0, -10.0]
	var coast_east := [34.0, 114.0, 226.0, 294.0, 357.0]
	build_grid(core, WATERFRONT_AXES, false, true)
	build_grid(coast_east, WATERFRONT_AXES, false, true)
	for z: float in [-515.0, -438.0]:
		var channel: Vector2 = CoastalLayout.river_section(z)
		road_x(channel.x + channel.y, -241.0 - HALF_ROAD, z)
		road_x(WEST + 5.0, channel.x - channel.y - 8.0, z)
	# Waterfront avenue streetlights so the rolling power outage sweeps visibly from the coast
	for x: float in [-113.0, -54.0, -10.0, 34.0, 114.0]:
		for i: int in range(8):
			var lz: float = -830.0 + i * 62.0
			streetlight(Vector3(x + HALF_ROAD + 0.65, CoastalLayout.GROUND_Y, lz), 5.6, -1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 67011
	for row: int in range(WATERFRONT_AXES.size() - 1):
		var z: float = (WATERFRONT_AXES[row] + WATERFRONT_AXES[row + 1]) * 0.5
		for index: int in range(27):
			var x: float = -225.0 + index * 22.2
			if close_to_axis(x, core, 12.3) or close_to_axis(x, coast_east, 12.3):
				continue
			if z < -630.0 and x > -103.0 and x < -24.0:
				coastal_green(Vector2(x, z))
				continue
			var span: float = absf(x - 6.0)
			var height: float = rng.randf_range(8.0, 28.0) if span < 39.0 else rng.randf_range(12.0, 47.0)
			distant_building(Vector2(x, z + rng.randf_range(-13.0, 13.0)), height, rng)
	for x: float in [-90.0, -66.0, -42.0, -18.0, 6.0, 30.0]:
		coastal_green(Vector2(x, -882.0))
		distant_building(Vector2(x + 5.0, -857.0), rng.randf_range(7.0, 14.0), rng)
	for tower: Vector3 in CoastalLayout.COASTAL_TOWERS:
		coastal_tower(tower, rng)


func coastal_tower(tower: Vector3, rng: RandomNumberGenerator) -> void:
	var site := Vector2(tower.x, tower.y)
	var height: float = tower.z
	var base: float = CoastalLayout.GROUND_Y
	var width: float = rng.randf_range(13.0, 19.0) + height * 0.075
	var depth: float = rng.randf_range(15.0, 23.0)
	var tone := Color("#a1a098").lerp(Color("#586b74"), rng.randf())
	var shaft: float = height * rng.randf_range(0.72, 0.89)
	city.cube("concrete", Vector3(site.x, base + 4.1, site.y), Vector3(width + 4.2, 8.2, depth + 2.6), tone)
	city.cube("distant", Vector3(site.x, base + shaft * 0.5, site.y), Vector3(width, shaft, depth), tone)
	city.cube("distant", Vector3(site.x + width * 0.07, base + (shaft + height) * 0.5, site.y - 1.2),
		Vector3(width * 0.74, height - shaft, depth * 0.78), tone.lightened(0.14))
	# Rooftop mechanical crown + parapet
	city.cube("concrete", Vector3(site.x + width * 0.07, base + height + 1.4, site.y - 1.2),
		Vector3(width * 0.52, 2.8, depth * 0.54), tone.darkened(0.14))
	for floor_y: int in range(9, int(height) - 1, 4):
		var upper: bool = floor_y >= shaft
		var facade_width: float = width * (0.74 if upper else 1.0)
		var front_z: float = site.y - 1.2 + depth * 0.39 if upper else site.y + depth * 0.5
		var bias: float = width * 0.07 if upper else 0.0
		for bay: float in [-0.32, -0.11, 0.11, 0.32]:
			var is_lit: bool = rng.randf() < 0.24
			if is_lit:
				var warm: Color = WARM_WINDOWS[int(absf(site.x + floor_y + bay * 10.0)) % WARM_WINDOWS.size()]
				city.cube("lit_window", Vector3(site.x + bias + facade_width * bay, base + floor_y, front_z + 0.08),
					Vector3(facade_width * 0.15, 2.22, 0.17), warm)
			else:
				var glass: Color = Color("#526a70").lerp(Color("#819294"), rng.randf())
				city.cube("window", Vector3(site.x + bias + facade_width * bay, base + floor_y, front_z + 0.08),
					Vector3(facade_width * 0.15, 2.22, 0.17), glass)
		if floor_y % 12 == 1:
			city.cube("concrete", Vector3(site.x + bias, base + floor_y - 1.5, front_z - 0.16),
				Vector3(facade_width + 0.40, 0.31, 0.69), tone.lightened(0.08))
	if height > 100.0:
		var mast: float = 9.0 if site.x < 0 else 13.0
		var mast_x: float = site.x + width * 0.15
		city.cube("rail", Vector3(mast_x, base + height + mast * 0.5, site.y),
			Vector3(0.63, mast, 0.63), Color("#a79f91"))
		city.cube("beacon", Vector3(mast_x, base + height + mast + 0.45, site.y),
			Vector3(0.72, 0.72, 0.72), Color("#ff3426"))


func coastal_green(at: Vector2) -> void:
	city.cube("lawn", Vector3(at.x, 1.82, at.y), Vector3(13.0, 0.12, 21.0), Color("#78876c"))
	for side: float in [-1.0, 1.0]:
		city.tree_at(Vector3(at.x + side * 5.0, 1.89, at.y + side * 4.0), 0.78)


func close_to_axis(value: float, axes: Array, tolerance: float) -> bool:
	for axis: float in axes:
		if absf(value - axis) < tolerance:
			return true
	return false


func distant_building(site: Vector2, height: float, rng: RandomNumberGenerator) -> void:
	var width: float = rng.randf_range(11.0, 19.0)
	var depth: float = rng.randf_range(10.0, 17.0)
	var tone := Color("#b0ad9d").lerp(Color("#758988"), rng.randf())
	var base: float = CoastalLayout.GROUND_Y
	city.cube("distant", Vector3(site.x, base + height * 0.5, site.y), Vector3(width, height, depth), tone)
	city.cube("roof", Vector3(site.x + width * 0.12, base + height + 1.3, site.y),
		Vector3(width * 0.56, 2.6, depth * 0.61), tone.darkened(0.12))
	if height > 18.0:
		city.cube("fixture", Vector3(site.x - width * 0.22, base + height + 1.1, site.y + depth * 0.18),
			Vector3(2.1, 1.7, 2.1), Color("#8e9288"))
	for index: int in range(int(height / 5.5)):
		var y: float = base + 3.9 + index * 5.5
		for bay: int in [-1, 0, 1]:
			var is_lit: bool = (index * 5 + bay * 7 + int(absf(site.x + site.y))) % 7 == 0
			var tint: Color = WARM_WINDOWS[(index + bay + int(absf(site.x))) % WARM_WINDOWS.size()] if is_lit \
				else tone.darkened(0.29 + 0.18 * fposmod(float(index + bay * 3) * 0.38, 1.0))
			var grp: String = "lit_window" if is_lit else "window"
			for side: float in [-1.0, 1.0]:
				city.cube(grp, Vector3(site.x + bay * width * 0.28, y, site.y + side * (depth * 0.5 + 0.024)),
					Vector3(width * 0.198, 1.75, 0.08), tint)
				city.cube(grp, Vector3(site.x + side * (width * 0.5 + 0.025), y, site.y + bay * depth * 0.27),
					Vector3(0.09, 1.61, depth * 0.16), tint)
		if index % 2 == 0:
			city.cube("concrete", Vector3(site.x, y - 1.31, site.y + depth * 0.5),
				Vector3(width * 0.92, 0.29, 0.52), tone.lightened(0.04))


func build_blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 250617
	fill_blocks(WEST_AXES, rng)
	fill_blocks(EAST_AXES, rng)
	park(Rect2(-26.5, -25.0, 12.0, 39.0))
	for z: float in [-60.5, -46.0, -23.0, -12.6, 14.0, 34.5, 58.0, 74.0]:
		var height: int = 3 if z < 16.0 else 4 + int(absf(z)) % 4
		var tone := Color("#c1b5a0").lerp(Color("#99a69e"), rng.randf())
		city.apartment_block(Vector2(-0.8, z), 7.1, 8.1, height, tone, rng, true)
		planter(Vector2(3.82, z + 2.7), Vector2(1.45, 2.1), 0.82)
	for i: int in range(6):
		var x: float = -164.0 + i * 7.1
		shophouse(Vector2(x, 91.0), i, true)
		shophouse(Vector2(x, 133.0), i + 8, i % 2 == 0)
	# A lower lane of old residences sits in front of the reserved rooftop.
	for i: int in range(3):
		shophouse(Vector2(124.0 + 9.0 * i, 70.0), 5 + i, true)


func build_rooftop_host() -> void:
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
	for i: int in range(10):
		var y: float = base + 1.17 + i * 3.02
		for side: float in [-1.0, 1.0]:
			for bay: int in range(5):
				var z: float = site.y + (bay - 2) * 3.39
				var is_lit: bool = (i * 3 + bay * 5 + int(side + 2.0)) % 9 == 0
				city.cube("lit_window" if is_lit else "window", Vector3(site.x + side * 8.17, y + 0.38, z),
					Vector3(0.09, 1.43, 1.93),
					WARM_WINDOWS[(i + bay) % WARM_WINDOWS.size()] if is_lit else Color("#647474").lightened((i + bay) % 4 * 0.06))
				city.cube("fixture", Vector3(site.x + side * 8.24, y - 0.34, z + 0.55),
					Vector3(0.37, 0.33, 0.57), tone.lightened(0.13))
			city.cube("concrete", Vector3(site.x + side * 8.24, y - 0.56, site.y),
				Vector3(0.42, 0.17, 19.9), tone.darkened(0.16))
		for bay: int in range(4):
			var x: float = site.x + (bay - 1.5) * 3.33
			var north_lit: bool = (i * 5 + bay * 3) % 10 == 0
			city.cube("lit_window" if north_lit else "window", Vector3(x, y + 0.37, site.y - 9.96),
				Vector3(1.83, 1.51, 0.09),
				WARM_WINDOWS[(i + bay) % WARM_WINDOWS.size()] if north_lit else Color("#6b7773"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 592
	var neighbours := [
		[Vector2(145, 115), 14, 10.4, 17, Color("#9d9d8b")],
		[Vector2(128, 131), 10.2, 11.2, 8, Color("#b0a28d")],
		[Vector2(144, 94), 11, 10, 12, Color("#a4917a")],
		[Vector2(125, 90), 7.5, 10.0, 5, Color("#b3a992")],
		[Vector2(146, 133), 8.8, 10.5, 10, Color("#8b9991")],
		[Vector2(105, 107), 12.5, 8.4, 11, Color("#a59b89")],
		[Vector2(97, 87), 8.0, 13.5, 9, Color("#aaa996")],
		[Vector2(149, 48), 17, 12.4, 15, Color("#939d9b")],
	]
	for building: Array in neighbours:
		var at: Vector2 = building[0]
		var floors: int = building[3]
		var roof: float = 0.65 + float(floors) * 3.12
		city.apartment_block(at, building[1], building[2], floors, building[4], rng)
		# Extra rooftop mechanical chiller bank + antenna crossbars + beacon on tallest neighbour
		city.cube("fixture", Vector3(at.x - 2.6, roof + 0.98, at.y + 1.6),
			Vector3(1.64, 1.64, 2.16), Color("#858776"))
		city.cube("dark", Vector3(at.x - 3.44, roof + 1.05, at.y + 1.6),
			Vector3(0.06, 0.95, 1.45), Color("#424947"))
		city.cube("rail", Vector3(at.x + 2.3, roof + 2.04, at.y + 2.9),
			Vector3(0.095, 3.77, 0.095), Color("#7f786b"))
		city.cube("rail", Vector3(at.x + 2.3, roof + 3.64, at.y + 2.9),
			Vector3(2.19, 0.069, 0.069), Color("#7f786b"))
		if floors >= 15:
			city.cube("beacon", Vector3(at.x + 2.3, roof + 4.05, at.y + 2.9),
				Vector3(0.24, 0.24, 0.24), Color("#ff3828"))
	planter(Vector2(137.0, 131.0), Vector2(3.2, 5.2), 1.18)


func fill_blocks(axes: Array, rng: RandomNumberGenerator) -> void:
	var cross_streets: Array = CROSS_AXES if axes[0] < 0.0 else EAST_CROSS_AXES
	for column: int in range(axes.size() - 1):
		for row: int in range(cross_streets.size() - 1):
			var start := Vector2(axes[column] + 6.5, cross_streets[row] + 7.0)
			var end := Vector2(axes[column + 1] - 6.5, cross_streets[row + 1] - 7.0)
			var site := Rect2(start, end - start)
			var center: Vector2 = site.get_center()
			if site.size.x < 15.0 or end.x <= -10.0 and start.x >= -30.0:
				continue
			if center.x > -183.0 and center.x < -113.0 and center.y > 82.0 and center.y < 144.0:
				continue
			if center.x > 34.0 and center.x < 114.0 and center.y > -84.0 and center.y < 82.0:
				residential_garden(site)
				continue
			if center.x > 114.0 and center.x < 159.0 and center.y > 82.0 and center.y < 144.0:
				continue
			if center.x > 114.0 and center.x < 159.0 and center.y > 23.0 and center.y < 82.0:
				continue
			if (column + row * 2) % 11 == 2 or (center.x < -35.0 and center.x > -74.0 and absf(center.y) < 9.0):
				park(site)
				continue
			var near: bool = absf(center.x) < 164.0 and absf(center.y) < 155.0
			var height_limit: int = 5 if center.x > -32.0 and center.x < 159.0 and center.y < -34.0 else 10
			var plots: int = 3 if site.size.y > 78.0 else 2
			for index: int in range(plots):
				var along: float = (index + 0.5) / plots - 0.5
				var pos: Vector2 = center + Vector2(rng.randf_range(-4.8, 4.8), along * site.size.y)
				var size := Vector2(rng.randf_range(10.0, 14.2), rng.randf_range(10.0, 15.0))
				if near:
					var color := Color("#c4b7a1").lerp(Color("#9eaaa6"), rng.randf())
					city.apartment_block(pos, size.y, size.x, rng.randi_range(3, height_limit), color, rng, absf(center.y) < 70.0)
				else:
					distant_building(pos, rng.randf_range(9.0, height_limit * 3.1), rng)
			planter(Vector2(start.x - 0.55, center.y), Vector2(2, 3), 0.95 + rng.randf() * 0.22)
			if (row + column) % 2 == 0 and near:
				streetlight(Vector3(end.x + 0.9, CoastalLayout.GROUND_Y, start.y + 2.0), 5.1, 1.0)


func residential_garden(site: Rect2) -> void:
	for side: float in [-1.0, 1.0]:
		var z: float = site.get_center().y + side * site.size.y * 0.33
		planter(Vector2(site.position.x - 0.9, z), Vector2(1.82, 2.7), 0.97 + fposmod(absf(z), 11.0) * 0.04)
		planter(Vector2(site.end.x + 0.9, z), Vector2(1.82, 2.7), 0.97 + fposmod(absf(z), 11.0) * 0.04)


func park(site: Rect2) -> void:
	var center: Vector2 = site.get_center()
	city.cube("lawn", Vector3(center.x, 1.83, center.y), Vector3(site.size.x, 0.14, site.size.y), Color("#7a8565"))
	pavement(Rect2(center.x - 0.90, site.position.y, 1.8, site.size.y))
	for side: float in [-1.0, 1.0]:
		for index: int in range(4):
			var z: float = site.position.y + (index + 0.5) * site.size.y / 4.0
			var x: float = center.x + side * (site.size.x * 0.34 + sin(z) * 0.78)
			city.tree_at(Vector3(x, 1.90, z), 0.82 + fposmod(absf(z), 9.0) * 0.085)
			city.cube("canopy", Vector3(x + 1.2, 2.23, z - 1.5), Vector3(1.55, 0.70, 1.4), Color("#657551"))
		var x: float = center.x + side * 1.64
		city.cube("fixture", Vector3(x, 2.43, center.y), Vector3(0.51, 0.15, 1.75), Color("#8b7052"))
		for leg: float in [-0.59, 0.59]:
			city.cube("rail", Vector3(x, 2.18, center.y + leg), Vector3(0.39, 0.40, 0.12), Color("#5b5a4c"))


func planter(at: Vector2, size: Vector2, scale: float) -> void:
	city.cube("lawn", Vector3(at.x, 1.88, at.y), Vector3(size.x, 0.24, size.y), Color("#748161"))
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
	city.cube("concrete", Vector3(site.x, base + height / 2.0, site.y), Vector3(width, height, depth), walls)
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", Vector3(site.x + (width / 2.0 - 0.15) * side, base + 1.38, front + 0.43),
			Vector3(0.29, 2.76, 0.43), walls.lightened(0.08))
	city.cube("window", Vector3(site.x, base + 1.05, front + 0.06),
		Vector3(width * 0.76, 2.04, 0.16), Color("#4f5550"))
	for bay: int in [-1, 0, 1]:
		var x: float = site.x + bay * width * 0.24
		var shop_lit: bool = featured and (index + bay) % 2 == 0
		var shop_color: Color = WARM_WINDOWS[(index + bay + 2) % WARM_WINDOWS.size()] if shop_lit else Color("#52645d")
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
			var win_lit: bool = (bay + row + index) % 5 == 0
			city.cube("lit_window" if win_lit else "window", Vector3(x, y, front + 0.032), Vector3(0.82, 1.31, 0.10),
				WARM_WINDOWS[(row + index) % WARM_WINDOWS.size()] if win_lit else Color("#5c7470"))
			city.cube("rail", Vector3(x + 0.44, y, front + 0.092), Vector3(0.17, 1.40, 0.077),
				walls.darkened(0.37))
	# Alternating rooflines add gables, parapets and occasional mechanical tanks.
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
		city.cube("fixture", Vector3(site.x + width * 0.33, base + 0.49, front + 1.17),
			Vector3(0.63, 0.97, 0.50), Color("#957d5d"))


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
	city.cube("rail", base + Vector3.UP * height * 0.5, Vector3(0.105, height, 0.105), Color("#5a6661"))
	city.cube("rail", base + Vector3(outward * 0.55, height, 0.0), Vector3(1.12, 0.075, 0.10), Color("#5a6661"))
	city.cube("dark", base + Vector3(outward * 1.04, height - 0.01, 0.0),
		Vector3(0.38, 0.07, 0.25), Color("#424a48"))
	city.cube("streetlamp_glow", base + Vector3(outward * 1.04, height - 0.082, 0.0),
		Vector3(0.32, 0.09, 0.21), Color("#ffd898"))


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


func update_traffic_panic_vehicle(slot: int, index: int, x: float, z: float, dir: float,
		length: float, light_y: float, road_y: float, panic: float, stopped: bool, seconds: float) -> void:
	if vehicle_hazards == null or vehicle_brake_glows == null:
		return
	var braking: bool = stopped or panic > 0.08
	var blink_on: bool = braking and sin(seconds * TAU * 2.15 + float(index) * 1.37) > 0.0
	var front_z: float = z + dir * (length * 0.50 + 0.035)
	var rear_z: float = z - dir * (length * 0.50 + 0.035)
	var amber_col: Color = Color(1.35, 0.72, 0.06) if blink_on else Color(0.06, 0.03, 0.01)
	var hazard_scale := Vector3(0.36, 0.22, 0.14) if blink_on else Vector3(0.001, 0.001, 0.001)
	for end_idx: int in range(2):
		var hz: float = front_z if end_idx == 0 else rear_z
		for side: int in range(2):
			var hx: float = x + (side * 2.0 - 1.0) * 0.90
			vehicle_hazards.set_instance_transform(slot * 4 + end_idx * 2 + side, Transform3D(
				Basis.from_scale(hazard_scale), Vector3(hx, light_y + 0.06, hz)))
			vehicle_hazards.set_instance_color(slot * 4 + end_idx * 2 + side, amber_col)

	var rear_basis := Basis(Vector3.UP, PI if dir > 0.0 else 0.0)
	var brake_strength: float = 1.0 if stopped else clampf(panic * 1.45, 0.0, 1.0)
	if brake_strength > 0.05:
		var glow_col: Color = Color(1.85, 0.22, 0.10) * (0.55 + 0.45 * brake_strength)
		if blink_on:
			glow_col = glow_col.lerp(Color(1.95, 1.05, 0.12), 0.42)
		vehicle_brake_glows.set_instance_transform(slot, Transform3D(
			rear_basis, Vector3(x, road_y + 0.042, rear_z - dir * 3.4)))
		vehicle_brake_glows.set_instance_color(slot, glow_col)
	else:
		vehicle_brake_glows.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(x, road_y - 2.0, rear_z)))
		vehicle_brake_glows.set_instance_color(slot, Color(0.0, 0.0, 0.0))


func finalize_traffic_panic(slot: int, effective_wet: float) -> void:
	if vehicle_hazards != null:
		vehicle_hazards.visible_instance_count = 4 * slot
	if vehicle_brake_glows != null:
		vehicle_brake_glows.visible_instance_count = slot
	if brake_glow_material != null:
		brake_glow_material.set_shader_parameter("wet_boost", maxf(effective_wet, 0.42))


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
		# Slim body
		[nose, back, root_l], [nose, root_r, back],
		[nose, root_l, chest], [nose, chest, root_r],
		[back, tail_c, root_l], [back, root_r, tail_c],
		[chest, root_l, tail_c], [chest, tail_c, root_r],
		# Tail fan
		[back, tail_l, tail_c], [back, tail_c, tail_r],
		# Left wing (inner + outer swept)
		[root_l, mid_l, trail_l], [root_l, trail_l, tail_c],
		[mid_l, tip_l, trail_l],
		# Right wing (inner + outer swept)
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
			# Primary coastal approach flock visible from apartment & rooftop during 02-approach
			center_x = rng.randf_range(-52.0, 52.0)
			center_z = rng.randf_range(-340.0, -145.0)
			base_y = rng.randf_range(38.0, 56.0)
			warn_dist = rng.randf_range(620.0, 800.0)
		elif i < 28:
			# Mid-city & residential tower flock
			center_x = rng.randf_range(-85.0, 115.0)
			center_z = rng.randf_range(-120.0, 75.0)
			base_y = rng.randf_range(42.0, 66.0)
			warn_dist = rng.randf_range(760.0, 960.0)
		else:
			# River mouth & harbour flock visible from ship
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
			# Foreground apartment / highway flood zone (drifts right outside the -Z/+X windows during surge)
			anchor = Vector2(rng.randf_range(-42.0, 48.0), rng.randf_range(-165.0, -72.0))
		else:
			anchor = Vector2(rng.randf_range(-105.0, 145.0), rng.randf_range(-245.0, 95.0))
			if absf(anchor.x) < 12.0 and absf(anchor.y) < 14.0:
				anchor.x += 22.0 if anchor.x >= 0.0 else -22.0

		var kind: int = i % 3
		var dims := Vector3.ONE
		var tint := Color.WHITE
		if kind == 0:
			# Weathered timber plank
			dims = Vector3(rng.randf_range(0.55, 0.82), rng.randf_range(0.24, 0.34), rng.randf_range(3.6, 5.4))
			tint = plank_colors[i % plank_colors.size()]
		elif kind == 1:
			# Shipping crate
			dims = Vector3(rng.randf_range(1.65, 2.50), rng.randf_range(1.20, 1.65), rng.randf_range(2.10, 3.05))
			tint = crate_colors[i % crate_colors.size()]
		else:
			# Street barrier / sign board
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

		# Keep clear of apartment interior and ship hull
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
