extends RefCounted

## Dry land and streets share stated elevations. The only cut in the mainland
## is the river, well west of the apartment and terminating inland at -381 m.
const WEST := -410.0
const EAST := 413.0
const NORTH := 508.0
const HALF_ROAD := 3.3
const WALK := 1.24
const WEST_AXES := [-241.0, -198.0, -155.0, -113.0, -70.0, -30.0, -10.0]
const EAST_AXES := [34.0, 79.0, 114.0, 159.0, 205.0, 251.0, 304.0, 357.0]
const CROSS_AXES := [-370.0, -309.0, -256.0, -197.0, -141.0, -84.0, -36.0, 23.0,
	82.0, 144.0, 205.0, 268.0, 332.0, 397.0, 470.0]
const WATERFRONT_AXES := [-842.0, -761.0, -674.0, -594.0, -515.0, -438.0, -370.0]

var city: Node3D


func build(blockout: Node3D) -> void:
	city = blockout
	build_mainland()
	build_local_network()
	build_waterfront()
	build_berth_waterfront()
	build_blocks()
	build_rooftop_host()


func build_mainland() -> void:
	var west_bank: float = CoastalLayout.RIVER_WEST
	var east_bank: float = CoastalLayout.RIVER_EAST
	var mouth: float = CoastalLayout.COAST_Z
	var head: float = CoastalLayout.RIVER_INLAND_Z
	land(WEST, west_bank, mouth, head)
	land(east_bank, EAST, mouth, head)
	land(WEST, EAST, head, NORTH)
	# Quay caps remain on solid land and the full river surface connects to sea.
	for bank: float in [west_bank, east_bank]:
		var offset: float = -1.5 if bank == west_bank else 1.5
		city.cube("promenade", Vector3(bank + offset, CoastalLayout.GROUND_Y + 0.10, (mouth + head) * 0.5),
			Vector3(2.9, 0.20, head - mouth), Color("#a39a86"))
	for z: float in [-766.0, -575.0]:
		waterfront_crossing(z)
	var berth: Vector2 = CoastalLayout.MOORING_RESERVATION
	city.cube("promenade", Vector3(berth.x + 2.70, 1.32, berth.y), Vector3(5.0, 0.62, 40.0), Color("#94836a"))
	for index: int in range(5):
		city.cube("rail", Vector3(berth.x + 0.53, 2.08, berth.y - 14.0 + index * 7.0),
			Vector3(0.26, 1.2, 0.26), Color("#55564c"))
	for index: int in range(4):
		var x: float = -180.0 + index * 30.0
		city.cube("promenade", Vector3(x, 1.3, mouth - 12), Vector3(11.0, 1.55, 25.0), Color("#9e9482"))


func build_berth_waterfront() -> void:
	# Keep the river opening clear. Small sheds and cargo activity frame the berth.
	for i: int in range(6):
		var z: float = -884.0 + i * 14.9
		var x: float = -315.6 - float(i % 2) * 9.0
		var color := Color("#a49882").lerp(Color("#7c8479"), float(i % 3) * 0.26)
		city.cube("concrete", Vector3(x, 4.82, z), Vector3(10.5, 6.04, 9.9), color)
		for side: float in [-1.0, 1.0]:
			city.cube("roof", Vector3(x + side * 2.72, 8.11, z), Vector3(5.85, 0.28, 10.55),
				Color("#746654"), Basis(Vector3.BACK, -side * 0.18))
		city.cube("fixture", Vector3(x + 5.28, 3.40, z), Vector3(0.16, 3.26, 3.84), Color("#686956"))
		city.cube("window", Vector3(x + 4.00, 5.14, z + 4.96), Vector3(1.7, 1.1, 0.15), Color("#525f5d"))
		city.tree_at(Vector3(-300.9, CoastalLayout.GROUND_Y, z + 4.0), 0.93 + float(i % 4) * 0.19)
	for offset: float in [-18.0, 16.0]:
		var z: float = CoastalLayout.MOORING_RESERVATION.y + offset
		streetlight(Vector3(-264.2, CoastalLayout.GROUND_Y, z), 4.7, -1.0)
		city.cube("concrete", Vector3(-265.5, 1.91, z), Vector3(1.5, 0.32, 1.65), Color("#91907c"))
		city.cube("rail", Vector3(-265.5, 2.30, z), Vector3(0.53, 0.78, 0.45), Color("#656057"))


func land(x0: float, x1: float, z0: float, z1: float) -> void:
	# Adjacent slabs have matching edges and top elevation, so they obscure the
	# normal swells and expose the same continuous surface when inundated.
	var bottom := -8.0
	var top: float = CoastalLayout.GROUND_Y
	city.cube("terrain", Vector3((x0 + x1) * 0.5, (bottom + top) * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, top - bottom, z1 - z0), Color("#85877a"))


func build_local_network() -> void:
	build_grid(WEST_AXES, CROSS_AXES, false, false, CoastalLayout.RESIDENTIAL_GREENS[0])
	build_grid(EAST_AXES, CROSS_AXES, false, false, CoastalLayout.RESIDENTIAL_GREENS[1])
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


func cottage(site: Vector2, index: int) -> void:
	var paint: Color = [Color("#b4ae8c"), Color("#aba18b"), Color("#98a194")][index % 3]
	city.cube("concrete", Vector3(site.x, 3.18, site.y), Vector3(3.55, 2.68, 5.9), paint)
	for side: float in [-1.0, 1.0]:
		city.cube("roof", Vector3(site.x + side * 0.92, 4.79, site.y),
			Vector3(2.19, 0.17, 6.48), Color("#766054"), Basis(Vector3.BACK, -side * 0.27))
	city.cube("window", Vector3(site.x + 0.87, 3.27, site.y - 2.976), Vector3(0.78, 0.91, 0.05), Color("#646d62"))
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
	var west: float = CoastalLayout.RIVER_WEST
	var east: float = CoastalLayout.RIVER_EAST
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
	var quays := [-386.0, -346.0, -306.0]
	var core := [-241.0, -155.0, -70.0, -10.0]
	var coast_east := [34.0, 114.0, 205.0, 304.0, 357.0]
	build_grid(quays, [-845.0, -766.0, -673.0, -575.0, -475.0, -400.0])
	build_grid(core, WATERFRONT_AXES, false, true)
	build_grid(coast_east, WATERFRONT_AXES, false, true)
	road_x(-306.0 + HALF_ROAD, CoastalLayout.RIVER_WEST, -766.0)
	road_x(-306.0 + HALF_ROAD, CoastalLayout.RIVER_WEST, -575.0)
	for z: float in [-766.0, -575.0]:
		road_x(CoastalLayout.RIVER_EAST, -241.0 - HALF_ROAD, z)
	# Distant waterfront and skyline are solid low-detail silhouettes.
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
	for index: int in range(27):
		var x: float = -236.0 + 22.0 * index
		if x > -109.0 and x < -28.0:
			coastal_green(Vector2(x, -882.0))
			continue
		var prominent: bool = x < -109.0 or x > 53.0
		var height: float = rng.randf_range(26.0, 67.0) if prominent else rng.randf_range(6.0, 14.0)
		distant_building(Vector2(x, -881.0 + rng.randf_range(-12.0, 8.0)), height, rng)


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
	for index: int in range(int(height / 5.5)):
		city.cube("window", Vector3(site.x, base + 3.9 + index * 5.5, site.y + depth * 0.5 + 0.017),
			Vector3(width * 0.81, 1.75, 0.052), tone.darkened(0.41))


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
		var x: float = -153.0 + i * 7.1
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
				city.cube("window", Vector3(site.x + side * 8.17, y + 0.38, z),
					Vector3(0.09, 1.43, 1.93), Color("#647474").lightened((i + bay) % 4 * 0.06))
				city.cube("fixture", Vector3(site.x + side * 8.24, y - 0.34, z + 0.55),
					Vector3(0.37, 0.33, 0.57), tone.lightened(0.13))
			city.cube("concrete", Vector3(site.x + side * 8.24, y - 0.56, site.y),
				Vector3(0.42, 0.17, 19.9), tone.darkened(0.16))
		for bay: int in range(4):
			var x: float = site.x + (bay - 1.5) * 3.33
			city.cube("window", Vector3(x, y + 0.37, site.y - 9.96),
				Vector3(1.83, 1.51, 0.09), Color("#6b7773"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 592
	city.apartment_block(Vector2(146, 113), 13.8, 10.4, 14, Color("#9d9d8b"), rng)
	city.apartment_block(Vector2(128, 131), 10.2, 11.2, 7, Color("#b0a28d"), rng)
	city.apartment_block(Vector2(146.0, 94.0), 10.1, 10.2, 8, Color("#a4917a"), rng)
	planter(Vector2(137.0, 131.0), Vector2(3.2, 5.2), 1.18)


func fill_blocks(axes: Array, rng: RandomNumberGenerator) -> void:
	for column: int in range(axes.size() - 1):
		for row: int in range(CROSS_AXES.size() - 1):
			var start := Vector2(axes[column] + 6.5, CROSS_AXES[row] + 7.0)
			var end := Vector2(axes[column + 1] - 6.5, CROSS_AXES[row + 1] - 7.0)
			var site := Rect2(start, end - start)
			var center: Vector2 = site.get_center()
			if site.size.x < 15.0 or end.x <= -10.0 and start.x >= -30.0:
				continue
			if center.x > -155.0 and center.x < -110.0 and center.y > 82.0 and center.y < 144.0:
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
			for side: float in [-1.0, 1.0]:
				var pos: Vector2 = center + Vector2(rng.randf_range(-2.3, 2.3), side * site.size.y * 0.25)
				var size := Vector2(rng.randf_range(10.0, 14.2), rng.randf_range(10.0, 15.0))
				if near:
					var color := Color("#c4b7a1").lerp(Color("#9eaaa6"), rng.randf())
					city.apartment_block(pos, size.y, size.x, rng.randi_range(3, height_limit), color, rng, absf(center.y) < 70.0)
				else:
					distant_building(pos, rng.randf_range(9.0, height_limit * 3.1), rng)
			planter(Vector2(start.x - 0.55, center.y), Vector2(2, 3), 0.95 + rng.randf() * 0.22)
			if (row + column) % 3 == 0 and near:
				streetlight(Vector3(end.x + 0.9, CoastalLayout.GROUND_Y, start.y + 2.0), 4.9, 1.0)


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
		var shop_color: Color = Color("#a28c65") if featured and (index + bay) % 3 == 0 else Color("#52645d")
		city.cube("window", Vector3(x, base + 1.12, front + 0.166),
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
			city.cube("window", Vector3(x, y, front + 0.032), Vector3(0.82, 1.31, 0.10),
				Color("#5c7470") if (bay + row + index) % 11 != 0 else Color("#a08758"))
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
			city.cube("signage", at + Vector3(0, side * size.y * 0.45, 0.075),
				Vector3(size.x * 0.95, 0.035, 0.032), Color("#ca7370"))


func streetlight(base: Vector3, height: float, outward: float) -> void:
	city.cube("rail", base + Vector3.UP * height * 0.5, Vector3(0.105, height, 0.105), Color("#5a6661"))
	city.cube("rail", base + Vector3(outward * 0.55, height, 0.0), Vector3(1.12, 0.075, 0.10), Color("#5a6661"))
	city.cube("signage", base + Vector3(outward * 1.04, height - 0.079, 0.0),
		Vector3(0.33, 0.11, 0.22), Color("#c2a775"))
