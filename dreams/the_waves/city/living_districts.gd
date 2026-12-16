extends RefCounted

## City geometry authored around the observation sightlines. Detail is concentrated
## along the two waterfronts and the first blocks beside the apartment.
var city: Node3D


func build(blockout: Node3D) -> void:
	city = blockout
	build_river()
	build_coastal_connectors()
	build_near_neighborhood()
	build_waterfront_blocks()
	build_commercial()
	build_harbour()
	build_inland()
	build_towers()


func build_river() -> void:
	var west: float = CoastalLayout.RIVER_WEST
	var east: float = CoastalLayout.RIVER_EAST
	var middle: float = (west + east) * 0.5
	var mouth: float = CoastalLayout.RIVER_MOUTH_Z
	var inland: float = CoastalLayout.RIVER_INLAND_Z
	var length: float = inland - mouth
	var center_z: float = (inland + mouth) * 0.5
	city.cube("terrain", Vector3(west - 69.0, -0.65, center_z), Vector3(138.0, 3.6, length), Color("#737d6b"))
	city.cube("terrain", Vector3(east + 12.0, -0.42, center_z + 15.5),
		Vector3(24, 3.2, length - 36.0), Color("#78806c"))
	for x: float in [west, east]:
		city.cube("concrete", Vector3(x, -0.24, center_z), Vector3(0.92, 3.2, length), Color("#9c9b88"))
		city.cube("promenade", Vector3(x + (-2.2 if x == west else 2.2), 1.23, center_z),
			Vector3(3.65, 0.22, length), Color("#9a9685"))
		city.cube("rail", Vector3(x, 1.69, center_z), Vector3(0.10, 0.15, length - 1.0), Color("#6d7467"))
		for index: int in range(floori((length - 5.0) / 5.0)):
			city.cube("rail", Vector3(x, 1.57, mouth + 2.0 + index * 5.0),
				Vector3(0.10, 0.70, 0.11), Color("#6d7467"))
	for crossing: float in [63.0, 161.0]:
		secondary_x(-140.0, -47.0, crossing, 6.1, 2.18)
		for side: float in [-1.0, 1.0]:
			city.cube("concrete", Vector3(middle, 2.50, crossing + side * 3.18),
				Vector3(27, 0.65, 0.23), Color("#b2ab99"))
		city.cube("concrete", Vector3(middle, 0.13, crossing), Vector3(2.4, 4.0, 5.8), Color("#8c8b7a"))
	var mooring: Vector2 = CoastalLayout.MOORING_RESERVATION
	city.cube("promenade", Vector3(mooring.x, 1.32, mooring.y), Vector3(6.0, 0.27, 32.0), Color("#7c7561"))
	for index: int in range(7):
		city.cube("rail", Vector3(west + 0.5, 1.32, 11.0 + index * 4.2), Vector3(0.28, 1.35, 0.28), Color("#4e5450"))


func build_coastal_connectors() -> void:
	# Connect the outer western headland back into the older district. The port
	# causeway and the west shore stay outside the central incoming-wave corridor.
	city.cube("terrain", Vector3(-171, -1.38, -133), Vector3(60, 4.05, 211), Color("#747d6b"))
	city.cube("concrete", Vector3(-141.3, 0.18, -135), Vector3(1.05, 3.16, 207), Color("#9b9581"))
	secondary_z(-147.2, -234, -20, 5.8)
	for index: int in range(7):
		var z: float = -33.0 - index * 28.0
		city.tree_at(Vector3(-143.7, 1.13, z), 1.15 + (index % 3) * 0.26)
		city.cube("concrete", Vector3(-157.2, 4.9, z - 5.0), Vector3(12.0, 7.2, 12.5), Color("#9c9b87"))
		city.cube("roof", Vector3(-157.2, 8.70, z - 5.0), Vector3(12.4, 0.42, 12.9), Color("#777263"))
	city.cube("concrete", Vector3(18.0, 0.62, -20.3), Vector3(22.3, 3.75, 37.4), Color("#938e7e"))
	secondary_x(18.0, 73.0, -33.0, 5.9, 2.65)
	ramp_between(Vector3(-8.0, 1.44, 111.0), Vector3(7.3, 2.65, 89.0))
	ramp_between(Vector3(46.3, 1.44, 171.0), Vector3(28.7, 2.65, 191.0))


func ramp_between(start: Vector3, finish: Vector3) -> void:
	var delta: Vector3 = finish - start
	var basis := Basis.looking_at(delta.normalized())
	var center: Vector3 = (start + finish) * 0.5
	city.cube("road", center - Vector3.UP * 0.12,
		Vector3(3.9, 0.24, delta.length()), Color("#454a47"), basis)
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", center + basis.x * side * 1.94 + Vector3.UP * 0.22,
			Vector3(0.24, 0.43, delta.length()), Color("#aaa492"), basis)


func build_near_neighborhood() -> void:
	secondary_x(-72, -16, -52, 6.0)
	secondary_x(-72, -15, 4, 5.0)
	secondary_z(-15, -57, 55, 5.1)
	for index: int in range(8):
		var x: float = -22.2 - index * 6.65
		var z: float = -57.0 + float(index % 2)
		shophouse(Vector2(x, z), index, index < 5)
		city.tree_at(Vector3(x + 2.7, 0.96, -47.7), 0.72 + float(index % 3) * 0.19)
	for index: int in range(13):
		var z: float = 5.0 + index * 7.0
		city.tree_at(Vector3(-8.6, 0.97, z), 1.03 + float(index % 4) * 0.17)
		city.cube("terrain", Vector3(-8.6, 1.08, z), Vector3(3.15, 0.27, 2.12), Color("#777a5a"))
		if index % 2 == 0:
			streetlight(Vector3(-11.0, 1.10, z + 1.8), 4.8, -1.0)
	city.cube("promenade", Vector3(-9.7, 1.09, 47.0), Vector3(4.9, 0.19, 90), Color("#aaa695"))
	for index: int in range(6):
		var z: float = 16.0 + index * 8.4
		city.cube("fixture", Vector3(-10.35, 1.29, z), Vector3(0.46, 0.36, 1.48), Color("#7b6a50"))
		city.cube("rail", Vector3(-10.35, 1.21, z), Vector3(0.37, 0.45, 0.18), Color("#52594e"))


func build_waterfront_blocks() -> void:
	# Two low built peninsulas frame the water and leave the incoming axis open.
	var rng := RandomNumberGenerator.new()
	rng.seed = 48119
	city.cube("terrain", Vector3(48, -1.1, -45.0), Vector3(62.0, 4.05, 63.0), Color("#798067"))
	city.cube("concrete", Vector3(17.3, 0.33, -46.0), Vector3(0.8, 3.25, 61.0), Color("#a6a08d"))
	city.cube("promenade", Vector3(20.1, 1.02, -46.0), Vector3(4.75, 1.0, 60.0), Color("#aaa18c"))
	secondary_z(25.0, -71.0, -17.0, 4.8)
	for index: int in range(6):
		var z: float = -25 - index * 8.1
		city.tree_at(Vector3(22, 1.56, z), 0.77 + (index % 3) * 0.28)
		var site := Vector2(33.2 + (index % 2) * 11.8, z)
		if index % 2 == 0:
			shophouse(site, 9 + index, index % 4 == 0)
		else:
			var paint: Color = Color("#b4a795").lerp(Color("#83918f"), rng.randf() * 0.7)
			city.apartment_block(site, 7.8, 9.2, 3 + (index % 3), paint, rng, true)
	city.cube("terrain", Vector3(-54, -1.07, -84.0), Vector3(40, 4.0, 30.0), Color("#777e67"))
	city.cube("promenade", Vector3(-53, 1.26, -94), Vector3(38.0, 0.8, 3.2), Color("#9f9b83"))
	for index: int in range(4):
		var x: float = -40.0 - index * 8.2
		shophouse(Vector2(x, -81.5), 18 + index, index < 2)
		city.tree_at(Vector3(x - 2.5, 1.43, -88.4), 0.92 + (index % 2) * 0.24)
		streetlight(Vector3(x, 1.55, -94), 4.2, 1.0)

	# Narrow intermediate building bands in front of the remote headlands.
	city.cube("terrain", Vector3(-91.0, -1.30, -203.0), Vector3(45.0, 4.05, 65.0), Color("#838975"))
	city.cube("terrain", Vector3(92.0, -1.20, -279.0), Vector3(53.0, 4.0, 46.0), Color("#7c8470"))
	for index: int in range(6):
		var side: float = 1.0 if index < 3 else -1.0
		var pos := Vector2(side * (73.0 + float(index % 3) * 16.2), -275.0 if side > 0.0 else -205.0)
		office_tower(pos, 11.5, 28.0 + float(index % 4) * 9.5, index + 27)


func build_commercial() -> void:
	secondary_z(-123, -31, 153, 8.0)
	secondary_z(-151, -21, 151, 6.0)
	secondary_x(-169, -104, -20, 5.5)
	secondary_x(-180, -104, 20, 6.2)
	secondary_x(-178, -104, 92, 6.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19731107
	for row: int in range(3):
		for frontage: int in range(8):
			var x: float = -109.0 - frontage * 7.5
			var z: float = -10.0 + row * 23.0
			shophouse(Vector2(x, z), frontage + row * 7, row < 2 and frontage % 2 == 0)
		for index: int in range(4):
			var x: float = -141.0 - index * 14.1
			var z: float = 66.0 + row * 28 + rng.randf_range(-4, 4)
			city.apartment_block(Vector2(x, z), 12.1, 11.6, rng.randi_range(5, 13),
				Color("#a8a592").lerp(Color("#88918b"), rng.randf() * 0.7), rng)
	for index: int in range(15):
		var z: float = -10.0 + index * 9.9
		streetlight(Vector3(-120.1, 1.15, z), 5.8, 1.0)
		if index % 3 == 1:
			city.tree_at(Vector3(-147.4, 1.15, z), 1.2 + float(index % 4) * 0.16)


func shophouse(site: Vector2, index: int, featured: bool) -> void:
	var paints := [Color("#a9957b"), Color("#ad9f88"), Color("#b1b4a1"), Color("#9a9e88"),
		Color("#bbada0"), Color("#9e9180"), Color("#a1aead")]
	var walls: Color = paints[index % paints.size()]
	var width: float = 5.38 + float(index % 3) * 0.38
	var height: float = 6.50 + float(index % 3) * 2.85
	var depth: float = 9.25 + float(index % 2) * 1.20
	var front: float = site.y + depth * 0.5
	var base: float = 1.23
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


func build_harbour() -> void:
	# East waterfront and connected skyline peninsula. Keep the central horizon open.
	city.cube("terrain", Vector3(156, -0.8, -231), Vector3(53, 3.95, 211), Color("#747d71"))
	city.cube("terrain", Vector3(172, -1.07, -115), Vector3(25, 4.20, 121), Color("#778071"))
	city.cube("concrete", Vector3(127.7, 0.42, -230.0), Vector3(1.25, 3.35, 210), Color("#a39c89"))
	city.cube("promenade", Vector3(130.8, 1.29, -230.0), Vector3(4.9, 0.28, 207), Color("#9a9382"))
	secondary_z(141, -322, -92, 6.4)
	for index: int in range(12):
		var z: float = -111.0 - index * 17.4
		streetlight(Vector3(133.6, 1.36, z), 5.8, -1.0)
		if index % 2 == 0:
			city.tree_at(Vector3(136.5, 1.35, z), 1.30)
	for index: int in range(6):
		var z: float = -129.0 - index * 24.0
		var x: float = 155.0 + float(index % 2) * 16.6
		city.cube("concrete", Vector3(x, 4.7, z), Vector3(12.8, 7.2, 15.0), Color("#9b9684"))
		city.cube("roof", Vector3(x, 8.50, z), Vector3(13.2, 0.54, 15.6), Color("#716c5e"))
	for index: int in range(3):
		var z: float = -163.0 - index * 39.0
		city.cube("promenade", Vector3(114.2, 1.15, z), Vector3(29.6, 1.45, 6.8), Color("#817b69"))
		harbour_crane(Vector3(108.0, 1.8, z), index)


func harbour_crane(base: Vector3, kind: int) -> void:
	var paint: Color = [Color("#94805f"), Color("#895b4d"), Color("#9d987a")][kind]
	for side: float in [-1.0, 1.0]:
		city.cube("rail", base + Vector3(0, 6.2, side * 1.25), Vector3(0.34, 12.4, 0.34), paint)
		city.cube("rail", base + Vector3(-3.65, 6.5, side * 1.25), Vector3(8.0, 0.29, 0.25), paint,
			Basis(Vector3.FORWARD, -0.47))
	city.cube("rail", base + Vector3(-4.8, 11.9, 0.0), Vector3(10.1, 0.32, 3.10), paint)
	city.cube("rail", base + Vector3(-9.57, 8.7, 0.0), Vector3(0.041, 6.0, 0.042), Color("#474d48"))


func build_inland() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41672
	for row: int in range(5):
		var z: float = 105.0 + row * 61.0
		secondary_x(-77, 5.6, z, 6.0)
		secondary_x(30.4, 142, z, 6.0)
		for index: int in range(6):
			var x: float = -66.0 + index * 31.2
			if absf(x - CoastalLayout.HIGHWAY_X) < 15.0:
				continue
			var site := Vector2(x, z + 20.0 + rng.randf_range(-3.0, 4.0))
			if row <= 1:
				city.apartment_block(site, 12.0, 13.0, rng.randi_range(5, 13),
					Color("#b5ad9a").lerp(Color("#8d9d96"), rng.randf()), rng, row == 0)
			else:
				var h: float = rng.randf_range(14, 46)
				city.cube("distant", Vector3(site.x, h * 0.5 + 1.3, site.y), Vector3(14.4, h, 16.0), Color("#8f9a94"))
			city.tree_at(Vector3(x - 5.3, 1.13, z + 4.6), 1.25)
			city.tree_at(Vector3(x + 4.4, 1.13, z + 4.6), 1.08)
	city.modern_tower(CoastalLayout.ROOFTOP_RESERVATION, Vector2(16, 18), 14, 1)


func build_towers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 64423
	for index: int in range(14):
		var side: float = -1.0 if index % 4 == 0 else 1.0
		var site: Vector2 = Vector2(0.0, 0.0)
		if side > 0.0:
			site = Vector2(78 + index * 9.3, -357 + rng.randf_range(-23, 18))
		else:
			site = Vector2(-133 - index * 5.35, -256 + rng.randf_range(-19, 13))
		var width: float = rng.randf_range(11.5, 17.0)
		var height: float = rng.randf_range(35, 95)
		office_tower(site, width, height, index)


func office_tower(site: Vector2, width: float, h: float, kind: int) -> void:
	var palette: Array[Color] = [Color("#667c81"), Color("#969790"), Color("#8f8e85"),
		Color("#7a8891"), Color("#7f8278"), Color("#4e646e")]
	var color: Color = palette[kind % palette.size()]
	var y: float = 1.3
	var shell: float = h * (0.84 if kind % 4 == 1 else 1.0)
	city.cube("window", Vector3(site.x, y + shell * 0.50, site.y), Vector3(width, shell, width * 0.88), color)
	if shell < h:
		city.cube("window", Vector3(site.x - width * 0.14, y + (shell + h) * 0.5, site.y),
			Vector3(width * 0.69, h - shell, width * 0.62), color.lightened(0.07))
		city.cube("concrete", Vector3(site.x, y + shell, site.y),
			Vector3(width + 0.21, 0.31, width * 0.91), color.lightened(0.10))
	city.cube("concrete", Vector3(site.x, y + 4.0, site.y), Vector3(width * 1.24, 8.0, width * 1.19), color.lightened(0.15))
	for side: float in [-1.0, 1.0]:
		city.cube("concrete", Vector3(site.x + side * width * 0.42, y + shell * 0.50, site.y + width * 0.451),
			Vector3(0.55, shell, 0.52), color.lightened(0.16))
	for floor_index: int in range(2, int(shell / 4.0)):
		city.cube("concrete", Vector3(site.x, y + floor_index * 4.0, site.y + width * 0.445),
			Vector3(width + 0.28, 0.33, 0.39), color.lightened(0.13))
	for bay: int in [-2, -1, 0, 1, 2]:
		city.cube("rail", Vector3(site.x + bay * width * 0.17, y + shell * 0.50, site.y + width * 0.445),
			Vector3(0.085, shell * 0.91, 0.21), color.darkened(0.35))
	city.cube("concrete", Vector3(site.x, y + h + 0.2, site.y), Vector3(width * 1.03, 0.41, width * 0.96), color.lightened(0.12))
	city.cube("distant", Vector3(site.x + 0.7, y + h + 2.58, site.y), Vector3(width * 0.61, 5.0 + (kind % 3), width * 0.58), color)
	if kind % 3 == 0:
		for side: float in [-1.0, 1.0]:
			city.cube("rail", Vector3(site.x + width * 0.25 * side, y + h + 8.0, site.y),
				Vector3(0.22, 12, 0.22), color.lightened(0.12))


func secondary_x(first: float, last: float, z: float, width: float, top: float = 1.44) -> void:
	city.cube("road", Vector3((first + last) * 0.5, top - 0.07, z), Vector3(last - first, 0.14, width), Color("#454a48"))
	for side: float in [-1.0, 1.0]:
		city.cube("promenade", Vector3((first + last) * 0.5, top + 0.055, z + side * (width * 0.5 + 0.45)),
			Vector3(last - first, 0.18, 0.88), Color("#a49a87"))
		for index: int in range(1, int((last - first) / 10.0)):
			city.cube("marking", Vector3(first + index * 10.0, top + 0.019, z + side * 0.12),
				Vector3(2.9, 0.022, 0.067), Color("#bcb9a2"))


func secondary_z(x: float, first: float, last: float, width: float) -> void:
	city.cube("road", Vector3(x, 1.36, (first + last) * 0.5), Vector3(width, 0.14, last - first), Color("#464c49"))
	for side: float in [-1.0, 1.0]:
		city.cube("promenade", Vector3(x + side * (width * 0.5 + 0.43), 1.49, (first + last) * 0.5),
			Vector3(0.84, 0.16, last - first), Color("#a59a85"))
	for index: int in range(1, int((last - first) / 10.0)):
		city.cube("marking", Vector3(x, 1.45, first + index * 10.0), Vector3(0.08, 0.022, 2.8), Color("#bcb9a2"))


func streetlight(base: Vector3, height: float, outward: float) -> void:
	city.cube("rail", base + Vector3.UP * height * 0.5, Vector3(0.105, height, 0.105), Color("#5a6661"))
	city.cube("rail", base + Vector3(outward * 0.55, height, 0.0), Vector3(1.12, 0.075, 0.10), Color("#5a6661"))
	city.cube("signage", base + Vector3(outward * 1.04, height - 0.079, 0.0),
		Vector3(0.33, 0.11, 0.22), Color("#c2a775"))
