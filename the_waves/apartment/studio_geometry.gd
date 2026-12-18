extends Node3D

## Host-coordinate dimensions follow ApartmentLayout; this node is placed at the carpet.
const SURFACE_SHADER := preload("res://the_waves/shaders/studio_surface.gdshader")
const GLASS_SHADER := preload("res://the_waves/shaders/apartment_glass.gdshader")
const WINDOW_WIDTH := ApartmentLayout.HALF_WIDTH * 2.0
const WINDOW_HEIGHT := ApartmentLayout.WINDOW_TOP - ApartmentLayout.WINDOW_SILL

const PROP_ROOT := "res://the_waves/assets/shelter_props"
const TEX_ROOT := PROP_ROOT + "/textures"
const MODEL_ROOT := PROP_ROOT + "/models"
const SHARED_INTERIOR_ROOT := "res://shared_assets/interior"
const SHARED_MAT_ROOT := "res://shared_assets/materials"

const CARPET_MAP_PATHS := [
	TEX_ROOT + "/wool_boucle/wool_boucle_diff_2k.jpg",
	TEX_ROOT + "/wool_boucle/wool_boucle_nor_gl_2k.jpg",
	TEX_ROOT + "/wool_boucle/wool_boucle_rough_2k.jpg",
]
const TIMBER_MAP_PATHS := [
	TEX_ROOT + "/mocha_oak_veneer/mocha_oak_veneer_diff_2k.jpg",
	TEX_ROOT + "/mocha_oak_veneer/mocha_oak_veneer_nor_gl_2k.jpg",
	TEX_ROOT + "/mocha_oak_veneer/mocha_oak_veneer_rough_2k.jpg",
]
const FABRIC_MAP_PATHS := [
	TEX_ROOT + "/rough_linen/rough_linen_diff_2k.jpg",
	TEX_ROOT + "/rough_linen/rough_linen_nor_gl_2k.jpg",
	TEX_ROOT + "/rough_linen/rough_linen_rough_2k.jpg",
]
const PLASTER_MAP_PATHS := [
	TEX_ROOT + "/plastered_wall_04/plastered_wall_04_diff_2k.jpg",
	TEX_ROOT + "/plastered_wall_04/plastered_wall_04_nor_gl_2k.jpg",
	TEX_ROOT + "/plastered_wall_04/plastered_wall_04_rough_2k.jpg",
]
const DUVET_MAP_PATHS := [
	SHARED_MAT_ROOT + "/fabric_pattern_05/fabric_pattern_05_col_01_2k.jpg",
	SHARED_MAT_ROOT + "/fabric_pattern_05/fabric_pattern_05_nor_gl_2k.jpg",
	SHARED_MAT_ROOT + "/fabric_pattern_05/fabric_pattern_05_rough_2k.jpg",
]

const FALLBACK_CARPET_MAPS := [
	preload("res://the_waves/assets/pbr/Carpet009_Color.jpg"),
	preload("res://the_waves/assets/pbr/Carpet009_NormalGL.jpg"),
	preload("res://the_waves/assets/pbr/Carpet009_Roughness.jpg"),
]
const FALLBACK_TIMBER_MAPS := [
	preload("res://the_waves/assets/pbr/Planks009_Color.jpg"),
	preload("res://the_waves/assets/pbr/Planks009_NormalGL.jpg"),
	preload("res://the_waves/assets/pbr/Planks009_Roughness.jpg"),
]
const FALLBACK_FABRIC_MAPS := [
	preload("res://the_waves/assets/pbr/Fabric030_Color.jpg"),
	preload("res://the_waves/assets/pbr/Fabric030_NormalGL.jpg"),
	preload("res://the_waves/assets/pbr/Fabric030_Roughness.jpg"),
]

var windows: Array[MeshInstance3D] = []
var _pbr_sets: Array = []


func _ready() -> void:
	position.y = ApartmentLayout.FLOOR
	_pbr_sets = [
		_load_map_set(CARPET_MAP_PATHS, FALLBACK_CARPET_MAPS),
		_load_map_set(TIMBER_MAP_PATHS, FALLBACK_TIMBER_MAPS),
		_load_map_set(FABRIC_MAP_PATHS, FALLBACK_FABRIC_MAPS),
		_load_map_set(PLASTER_MAP_PATHS, FALLBACK_FABRIC_MAPS),
		_load_map_set(DUVET_MAP_PATHS, FALLBACK_FABRIC_MAPS),
	]
	var painted := surface(Color("#c4b8a1"), 0.92, 4)
	var ceiling := surface(Color("#b6b6ac"), 0.95, 4)
	var navy := surface(Color("#3b3e47"), 0.96, 1)
	var steel := surface(Color("#20282c"), 0.34, 0, 0.58)
	var gasket := surface(Color("#121518"), 0.88, 0)
	var teak := surface(Color("#6b422b"), 0.54, 2)
	var dark_teak := surface(Color("#412a21"), 0.60, 2)
	build_shell(painted, ceiling, navy, steel, gasket, teak)
	build_bed(teak, dark_teak)
	furnish(teak, dark_teak, steel)


func _load_map_set(paths: Array, fallback: Array) -> Array:
	var loaded: Array = []
	for i: int in range(paths.size()):
		var p: String = paths[i]
		if ResourceLoader.exists(p):
			var tex: Resource = load(p)
			if tex != null:
				loaded.append(tex)
				continue
		loaded.append(fallback[i])
	return loaded


func add_room_reflection() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "StudioReflection"
	probe.size = Vector3(6.07, 3.1, 6.07)
	probe.position = Vector3(0, 1.47, 0)
	probe.max_distance = 41.0
	probe.intensity = 0.48
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)


func build_shell(painted: Material, ceiling: Material, navy: Material, steel: Material, gasket: Material, teak: Material) -> void:
	box("Carpet", Vector3(0, -0.12, 0), Vector3(6.02, 0.24, 6.02), navy, true)
	box("Ceiling", Vector3(0, 3.10, 0), Vector3(6.34, 0.20, 6.34), ceiling, true)
	box("SolidWall", Vector3(-3.09, 1.5, 0), Vector3(0.18, 3, 6.18), painted, true)
	# Stepped baseboard plinth + upper bevel cap along solid wall and cornice molding.
	box("WallSkirting", Vector3(-2.981, 0.068, 0), Vector3(0.042, 0.136, 5.96), teak)
	box("WallSkirtingCap", Vector3(-2.974, 0.140, 0), Vector3(0.052, 0.022, 5.96), teak)
	box("WallCornice", Vector3(-2.968, 2.965, 0), Vector3(0.064, 0.068, 5.98), painted)
	# Curtain pelmets and anodized tracks on both ocean and highway window walls.
	for side_z: float in [-2.87, 2.87]:
		box("CurtainPelmet", Vector3(0, 2.91, side_z), Vector3(5.96, 0.088, 0.14), painted)
		box("CurtainTrack", Vector3(0, 2.86, side_z + (-0.02 if side_z < 0.0 else 0.02)), Vector3(5.92, 0.018, 0.024), steel)
	for wall_index: int in range(ApartmentLayout.WALLS.size()):
		var outward: Vector3 = ApartmentLayout.WALLS[wall_index]
		var side: Vector3 = Vector3.UP.cross(outward)
		var wall := Node3D.new()
		wall.name = ApartmentLayout.WINDOW_NAMES[wall_index]
		add_child(wall)
		wall.transform = Transform3D(Basis(side, Vector3.UP, outward), outward * ApartmentLayout.HALF_WIDTH)
		box("GlassCollision", Vector3(0, 1.5, 0.02), Vector3(6, 3, 0.09), null, true, wall)
		for offset: float in [-3.0, -1.50, 0, 1.50, 3.0]:
			box("Mullion", Vector3(offset, 1.5, 0), Vector3(0.068, 3.0, 0.096), steel, false, wall)
			box("MullionSeal", Vector3(offset, 1.5, -0.024), Vector3(0.088, 2.86, 0.018), gasket, false, wall)
		for offset: float in [ApartmentLayout.WINDOW_SILL, ApartmentLayout.WINDOW_TOP]:
			box("Rail", Vector3(0, offset, 0), Vector3(6.04, 0.11, 0.115), steel, false, wall)
			box("RailSeal", Vector3(0, offset + (0.058 if offset < 1.0 else -0.058), -0.022), Vector3(5.98, 0.016, 0.024), gasket, false, wall)
		# Interior window sill ledge and upper transom bar for architectural scale.
		box("WindowSillLedge", Vector3(0, 0.072, -0.062), Vector3(6.02, 0.036, 0.082), teak, false, wall)
		box("UpperTransom", Vector3(0, 2.48, -0.004), Vector3(6.00, 0.044, 0.072), steel, false, wall)
		box("TransomSeal", Vector3(0, 2.48, -0.024), Vector3(5.98, 0.060, 0.016), gasket, false, wall)
		for offset: float in [-2.25, -0.75, 0.75, 2.25]:
			box("WindowCatch", Vector3(offset + 0.717, 1.23, -0.056), Vector3(0.038, 0.125, 0.032), steel, false, wall)
			box("WindowHandle", Vector3(offset + 0.717, 1.19, -0.082), Vector3(0.020, 0.088, 0.022), steel, false, wall)
		var glass := ShaderMaterial.new()
		glass.shader = GLASS_SHADER
		glass.render_priority = 12
		glass.set_shader_parameter("wall_seed", float(wall_index) * 17.0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(5.996, WINDOW_HEIGHT)
		var pane := mesh_node("Glass", sheet, glass, Vector3(0, 1.5, -0.022), wall)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		windows.append(pane)

	var curtain := surface(Color("#8c735c"), 0.94, 3)
	var tieback := surface(Color("#5c4839"), 0.92, 3)
	for side_sign: float in [-1.0, 1.0]:
		var location := Vector3(-2.78, 1.46, side_sign * 2.79)
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var strips := 44
		for index: int in range(strips):
			var a := float(index) / float(strips)
			var b := float(index + 1) / float(strips)
			var fold_a := sin(a * 34.0) * 0.040 + cos(a * 15.0) * 0.015
			var fold_b := sin(b * 34.0) * 0.040 + cos(b * 15.0) * 0.015
			for v_idx: int in range(10):
				var v0 := float(v_idx) / 10.0
				var v1 := float(v_idx + 1) / 10.0
				var pinch0 := 1.0 - 0.34 * exp(-pow((v0 - 0.62) * 5.2, 2.0))
				var pinch1 := 1.0 - 0.34 * exp(-pow((v1 - 0.62) * 5.2, 2.0))
				var y0 := lerpf(1.39, -1.43, v0)
				var y1 := lerpf(1.39, -1.43, v1)
				var p00 := Vector3(a * 0.56 * pinch0 + v0 * 0.03, y0, -side_sign * (0.045 + fold_a * (0.75 + 0.35 * v0)))
				var p10 := Vector3(b * 0.56 * pinch0 + v0 * 0.03, y0, -side_sign * (0.045 + fold_b * (0.75 + 0.35 * v0)))
				var p01 := Vector3(a * 0.56 * pinch1 + v1 * 0.03, y1, -side_sign * (0.045 + fold_a * (0.75 + 0.35 * v1)))
				var p11 := Vector3(b * 0.56 * pinch1 + v1 * 0.03, y1, -side_sign * (0.045 + fold_b * (0.75 + 0.35 * v1)))
				mesh.set_uv(Vector2(a, v0))
				mesh.add_vertex(p00)
				mesh.set_uv(Vector2(b, v0))
				mesh.add_vertex(p10)
				mesh.set_uv(Vector2(a, v1))
				mesh.add_vertex(p01)
				mesh.set_uv(Vector2(b, v0))
				mesh.add_vertex(p10)
				mesh.set_uv(Vector2(b, v1))
				mesh.add_vertex(p11)
				mesh.set_uv(Vector2(a, v1))
				mesh.add_vertex(p01)
		mesh.generate_normals()
		mesh_node("GatheredCurtain", mesh.commit(), curtain, location)
		box("CurtainTieback", Vector3(-2.60, 1.10, side_sign * 2.75), Vector3(0.42, 0.048, 0.13), tieback)


func build_bed(teak: Material, dark_teak: Material) -> void:
	var flax := surface(Color("#d4d0b9"), 0.96, 3)
	var white := surface(Color("#d5cfc0"), 0.97, 3)
	var blanket := surface(Color("#546559"), 0.92, 5)
	var trim := surface(Color("#a79a7b"), 0.94, 5)
	var center := Vector3(-1.68, 0, 0.28)
	box("BedCollision", center + Vector3.UP * 0.32, Vector3(2.24, 0.63, 1.44), null, true)
	# Verified CC0 sculpted bed frame replacing boxy procedural base/headboard.
	var frame_info: Dictionary = place_shared_gltf("OldBedFrame", "old_bed_frame",
		Vector3(-1.68, 0.0, 0.28), PI * 0.5, Vector3(1.48, 1.02, 1.08), 0.0)
	if not frame_info.get("placed", false):
		soft_box("BedBase", center + Vector3.UP * 0.27, Vector3(2.18, 0.22, 1.42), 0.035, teak)
		for x: float in [-2.55, -0.68]:
			for z: float in [-0.33, 0.89]:
				box("BedLeg", Vector3(x, 0.09, z), Vector3(0.11, 0.18, 0.11), dark_teak)
		soft_box("Headboard", Vector3(-2.78, 0.69, 0.28), Vector3(0.15, 1.10, 1.48), 0.047, teak)
	soft_box("Mattress", center + Vector3.UP * 0.455, Vector3(2.02, 0.22, 1.24), 0.090, flax)
	soft_box("MattressSeam", center + Vector3.UP * 0.445, Vector3(2.03, 0.020, 1.25), 0.009, trim)
	soft_box("MattressTopPiping", center + Vector3.UP * 0.556, Vector3(1.98, 0.016, 1.21), 0.008, trim)
	for index: int in range(2):
		var pillow := soft_box("Pillow", Vector3(-2.42, 0.650, -0.04 + index * 0.64), Vector3(0.40, 0.160, 0.56), 0.075, white)
		pillow.rotation.y = -0.08 + index * 0.16
		var bolster := soft_box("PillowCuff", Vector3(-2.29, 0.652, -0.04 + index * 0.64), Vector3(0.050, 0.130, 0.54), 0.020, flax)
		bolster.rotation.y = pillow.rotation.y
	# Verified CC0 sculpted accent throw pillows leaned naturally against the sleeping pillows.
	var pillows_info: Dictionary = place_gltf("ThrowPillows", "throw_pillows_01", Vector3(-2.14, 0.575, 0.28), PI * 0.5, Vector3(1.02, 0.94, 1.02), 0.565)
	if pillows_info.get("placed", false):
		(pillows_info["node"] as Node3D).rotation.z = 0.16
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(84):
		for column: int in range(72):
			var a := Vector2(float(row) / 84.0, float(column) / 72.0)
			var b := a + Vector2(1.0 / 84.0, 1.0 / 72.0)
			for uv: Vector2 in [a, Vector2(a.x, b.y), b, a, b, Vector2(b.x, a.y)]:
				cloth.set_uv(uv)
				cloth.add_vertex(blanket_point(uv))
	cloth.generate_normals()
	mesh_node("DrapedBlanket", cloth.commit(), blanket, Vector3.ZERO)
	var throw := soft_box("FoldedThrow", Vector3(-0.74, 0.665, 0.50), Vector3(0.27, 0.070, 0.66), 0.032, trim)
	throw.rotation.y = 0.12


func blanket_point(uv: Vector2) -> Vector3:
	var edge: float = pow(absf(uv.y * 2.0 - 1.0), 9.0)
	var x: float = lerpf(-2.14, -0.66, uv.x) + sin(uv.y * 11.0) * 0.045 * (1.0 - uv.x)
	var y: float = 0.635 + sin(uv.x * 20.0 + uv.y * 12.0) * 0.019 \
		+ cos(uv.y * 22.0 - uv.x * 5.0) * 0.016 - edge * (0.14 + sin(uv.x * 18.0) * 0.022)
	var fold: float = uv.y - 0.62 + 0.11 * sin(uv.x * 5.9)
	var gathered: float = exp(-fold * fold * 52.0) * smoothstep(0.1, 0.7, uv.x)
	y += gathered * (0.028 + 0.025 * sin(uv.x * 36.0 + uv.y * 46.0))
	var z: float = lerpf(-0.40, 0.96, uv.y) + sin(uv.x * 17.0) * edge * 0.028
	return Vector3(x, y, z)


func furnish(teak: Material, dark_teak: Material, steel: Material) -> void:
	var cream := surface(Color("#bdab83"), 0.86, 3)
	var warm_shade := surface(Color("#ebd3aa"), 0.80, 3, 0.0, Color("#ffb668"), 1.85)
	var ceiling_diffuser := surface(Color("#f2e3c8"), 0.42, 0, 0.0, Color("#ffd9a6"), 1.05)
	var standby_led := surface(Color("#2a100c"), 0.30, 0, 0.0, Color("#e85038"), 1.5)
	var brass := surface(Color("#8f764d"), 0.32, 0, 0.74)
	var ceramic := surface(Color("#d5cfc1"), 0.30, 0)
	var paper := surface(Color("#b7b092"), 0.94, 0)
	var blue := surface(Color("#405c67"), 0.88, 3)

	# Verified CC0 bedside nightstand with warm translucent table lamp, alarm clock & ceramic mug.
	var nightstand_top: float = 0.616
	var nightstand_info: Dictionary = place_gltf("BedsideCabinet", "ClassicNightstand_01",
		Vector3(-2.72, 0.0, -0.92), PI * 0.5, Vector3.ONE * 0.88, 0.0)
	if nightstand_info.get("placed", false):
		nightstand_top = nightstand_info["max_y"]
		box("BedsideCabinetCollider", Vector3(-2.72, nightstand_top * 0.5, -0.92), Vector3(0.42, nightstand_top, 0.52), null, true)
	else:
		box("BedsideCabinet", Vector3(-2.59, 0.31, -0.91), Vector3(0.51, 0.61, 0.46), teak, true)
		box("BedsideCabinetTop", Vector3(-2.585, 0.622, -0.91), Vector3(0.55, 0.024, 0.50), dark_teak)
		nightstand_top = 0.634

	cylinder("LampFoot", Vector3(-2.73, nightstand_top + 0.023, -0.99), 0.088, 0.102, 0.046, dark_teak)
	cylinder("LampCollar", Vector3(-2.73, nightstand_top + 0.053, -0.99), 0.028, 0.034, 0.024, brass)
	cylinder("LampStem", Vector3(-2.73, nightstand_top + 0.157, -0.99), 0.013, 0.017, 0.22, brass)
	cylinder("LampShade", Vector3(-2.73, nightstand_top + 0.295, -0.99), 0.088, 0.162, 0.19, warm_shade)
	cylinder("LampTrimTop", Vector3(-2.73, nightstand_top + 0.391, -0.99), 0.090, 0.090, 0.008, dark_teak)
	cylinder("LampTrimBot", Vector3(-2.73, nightstand_top + 0.199, -0.99), 0.164, 0.164, 0.008, dark_teak)
	place_gltf("AlarmClock", "alarm_clock_01", Vector3(-2.63, nightstand_top, -0.77), PI * 0.5 + 0.22, Vector3.ONE * 0.86, nightstand_top)
	cylinder("NightstandMug", Vector3(-2.62, nightstand_top + 0.043, -1.07), 0.036, 0.032, 0.086, ceramic)
	cable([Vector3(-2.80, nightstand_top + 0.01, -1.02), Vector3(-2.92, nightstand_top - 0.04, -1.04), Vector3(-2.96, 0.16, -1.08)],
		steel, 0.0055, "LampCord")

	var lamp := OmniLight3D.new()
	lamp.name = "BedsideBounce"
	lamp.position = Vector3(-2.54, nightstand_top + 0.30, -0.90)
	lamp.light_color = Color("#ffb66a")
	lamp.light_energy = 1.12
	lamp.omni_range = 4.6
	lamp.omni_attenuation = 1.30
	add_child(lamp)
	var ceiling_light := OmniLight3D.new()
	ceiling_light.name = "CeilingFixtureLight"
	ceiling_light.position = Vector3(-0.45, 2.52, 0.35)
	ceiling_light.light_color = Color("#ffd4a0")
	ceiling_light.light_energy = 0.42
	ceiling_light.omni_range = 5.6
	ceiling_light.omni_attenuation = 1.48
	add_child(ceiling_light)
	var fill := OmniLight3D.new()
	fill.name = "WindowBounce"
	fill.light_color = Color("#9eb9cb")
	fill.light_energy = 0.36
	fill.omni_range = 5.4
	fill.position = Vector3(1.8, 1.98, -0.67)
	add_child(fill)

	# Verified CC0 modern ceiling pendant mounted cleanly flush to the ceiling.
	var pendant_info: Dictionary = place_gltf("CeilingPendant", "modern_ceiling_lamp_01",
		Vector3(-0.45, 3.0, 0.35), 0.0, Vector3(0.88, 0.46, 0.88), 3.0, true)
	if pendant_info.get("placed", false):
		var bulb_y: float = pendant_info["min_y"] + 0.07
		var bulb_mesh := SphereMesh.new()
		bulb_mesh.radius = 0.055
		bulb_mesh.height = 0.11
		mesh_node("CeilingBulb", bulb_mesh, ceiling_diffuser, Vector3(-0.45, bulb_y, 0.35))
	else:
		box("BattenBase", Vector3(-0.5, 2.988, 0.35), Vector3(1.26, 0.032, 0.195), steel)
		box("CeilingDiffuser", Vector3(-0.5, 2.948, 0.35), Vector3(1.16, 0.052, 0.150), ceiling_diffuser)

	# Apartment door with casing jambs, header lintel, recessed panel accents, kickplate & threshold.
	box("ApartmentDoor", Vector3(-2.955, 1.05, -2.05), Vector3(0.075, 2.10, 0.84), dark_teak)
	box("DoorFrameHeader", Vector3(-2.928, 2.13, -2.05), Vector3(0.068, 0.095, 0.98), teak)
	for jamb_z: float in [-2.50, -1.60]:
		box("DoorFrameJamb", Vector3(-2.932, 1.05, jamb_z), Vector3(0.062, 2.10, 0.072), teak)
	box("DoorThreshold", Vector3(-2.91, 0.012, -2.05), Vector3(0.11, 0.024, 0.92), steel)
	box("DoorKickplate", Vector3(-2.914, 0.11, -2.05), Vector3(0.012, 0.16, 0.78), steel)
	for panel_y: float in [0.64, 1.54]:
		box("DoorPanelTrim", Vector3(-2.914, panel_y, -2.05), Vector3(0.014, 0.62, 0.58), teak)
	box("DoorHandle", Vector3(-2.86, 1.04, -1.76), Vector3(0.072, 0.034, 0.13), brass)
	box("DoorEscutcheon", Vector3(-2.912, 1.04, -1.73), Vector3(0.014, 0.14, 0.048), brass)
	box("LightSwitch", Vector3(-2.978, 1.22, -1.48), Vector3(0.038, 0.12, 0.082), cream)
	box("SwitchRocker", Vector3(-2.955, 1.22, -1.48), Vector3(0.016, 0.046, 0.028), paper)
	box("WallIntercom", Vector3(-2.972, 1.44, -1.48), Vector3(0.042, 0.16, 0.105), ceramic)
	box("IntercomScreen", Vector3(-2.948, 1.465, -1.48), Vector3(0.008, 0.065, 0.072), steel)
	box("Outlet", Vector3(-2.978, 0.27, 1.31), Vector3(0.044, 0.086, 0.133), cream)

	# Verified CC0 wall decor flush on the solid wall: wall clock, paired framed artwork & ornate mirror.
	place_shared_gltf("WallClock", "wall_clock", Vector3(-2.992, 2.08, -1.24), PI * 0.5, Vector3.ONE * 1.05)
	var frame1_info: Dictionary = place_shared_gltf("PictureFramePrimary", "hanging_picture_frame_01",
		Vector3(-2.985, 1.82, 0.66), PI * 0.5, Vector3.ONE * 0.86)
	var frame2_info: Dictionary = place_gltf("PictureFrame", "hanging_picture_frame_02",
		Vector3(-2.992, 1.82, -0.14), PI * 0.5, Vector3.ONE * 0.96)
	if not frame1_info.get("placed", false) and not frame2_info.get("placed", false):
		box("PictureFrame", Vector3(-2.967, 1.81, 0.28), Vector3(0.054, 0.54, 0.76), dark_teak)
		box("PictureMat", Vector3(-2.936, 1.81, 0.28), Vector3(0.014, 0.465, 0.68), paper)
		box("Print", Vector3(-2.925, 1.81, 0.28), Vector3(0.012, 0.308, 0.51), blue)
	place_shared_gltf("OrnateMirror", "ornate_mirror_01",
		Vector3(-2.992, 1.56, 1.42), PI * 0.5, Vector3.ONE * 0.98)

	# Verified CC0 modern wooden console against the solid wall with books, laptop, kettle, desk lamp & potted plant.
	var shelf_top: float = 0.653
	var shelf_info: Dictionary = place_gltf("LowShelf", "modern_wooden_cabinet",
		Vector3(-2.68, 0.0, 1.42), PI * 0.5, Vector3(0.32, 0.96, 0.76), 0.0)
	if shelf_info.get("placed", false):
		shelf_top = shelf_info["max_y"]
		box("LowShelfCollider", Vector3(-2.68, shelf_top * 0.5, 1.42), Vector3(0.54, shelf_top, 0.80), null, true)
	else:
		box("LowShelf", Vector3(-2.66, 0.34, 1.42), Vector3(0.53, 0.68, 0.78), teak, true)
		box("LowShelfTop", Vector3(-2.65, 0.692, 1.42), Vector3(0.58, 0.026, 0.82), dark_teak)
		shelf_top = 0.705
	place_shared_gltf("ElectricKettle", "vintage_electric_kettle",
		Vector3(-2.62, shelf_top, 1.18), PI * 0.5 + 0.38, Vector3.ONE * 0.76, shelf_top)
	place_gltf("DeskLaptop", "classic_laptop", Vector3(-2.66, shelf_top, 1.48), PI * 0.5 - 0.14, Vector3.ONE * 0.52, shelf_top)
	place_gltf("DeskLamp", "desk_lamp_arm_01", Vector3(-2.76, shelf_top, 1.72), PI * 0.5 - 0.42, Vector3.ONE * 0.60, shelf_top)
	place_gltf("DeskPlant", "potted_plant_04", Vector3(-2.54, shelf_top, 1.68), 0.45, Vector3.ONE * 0.82, shelf_top)

	# Verified CC0 worn wooden bookshelf beside the console along the solid wall (clear of curtain).
	var bookshelf_info: Dictionary = place_shared_gltf("WoodenBookshelf", "wooden_bookshelf_worn",
		Vector3(-2.75, 0.0, 2.24), PI * 0.5, Vector3(0.58, 0.86, 0.68), 0.0)
	if bookshelf_info.get("placed", false):
		box("WoodenBookshelfCollider", Vector3(-2.75, 0.88, 2.24), Vector3(0.42, 1.76, 0.82), null, true)
	place_gltf("ShelfBooks", "book_encyclopedia_set_01", Vector3(-2.74, 0.82, 2.22), PI * 0.5, Vector3.ONE * 0.72, 0.82)
	var desk_light := OmniLight3D.new()
	desk_light.name = "DeskLampBounce"
	desk_light.position = Vector3(-2.48, shelf_top + 0.42, 1.62)
	desk_light.light_color = Color("#ffbc72")
	desk_light.light_energy = 0.58
	desk_light.omni_range = 3.2
	desk_light.omni_attenuation = 1.45
	add_child(desk_light)

	# Verified CC0 entryway details beside the apartment door (clear of carpet readback spots).
	place_shared_gltf("VintageSuitcase", "vintage_suitcase",
		Vector3(-2.62, 0.0, -2.62), 0.42, Vector3.ONE * 0.62, 0.0, false,
		["vintage_suitcase_01_*"], true)
	place_shared_gltf("RubberBoots", "rubber_boots",
		Vector3(-2.64, 0.0, -1.52), 1.32, Vector3.ONE * 0.95, 0.0, false,
		["rubber_boots_l", "rubber_boots_r"], true)

	# Verified CC0 TV console along the residential window + real CC0 television_02, set-top box & remote.
	var screen := surface(Color("#20262a"), 0.20, 0)
	var tv_top: float = 0.422
	var tv_info: Dictionary = place_gltf("TelevisionCabinet", "modern_wooden_cabinet",
		Vector3(2.65, 0.0, 0.25), -PI * 0.5, Vector3(0.54, 0.62, 0.68), 0.0)
	if tv_info.get("placed", false):
		tv_top = tv_info["max_y"]
		box("TelevisionCabinetCollider", Vector3(2.65, tv_top * 0.5, 0.25), Vector3(0.48, tv_top, 1.32), null, true)
	else:
		box("TelevisionCabinet", Vector3(2.60, 0.20, 0.25), Vector3(0.47, 0.39, 1.19), teak, true)
		box("TelevisionCabinetTop", Vector3(2.58, 0.40, 0.25), Vector3(0.54, 0.045, 1.26), dark_teak)
		tv_top = 0.422
	var tv_set_info: Dictionary = place_shared_gltf("TelevisionSet", "television_02",
		Vector3(2.66, tv_top, 0.25), -PI * 0.5, Vector3(1.38, 1.28, 1.28), tv_top)
	if not tv_set_info.get("placed", false):
		for side: float in [-0.29, 0.29]:
			box("TelevisionFoot", Vector3(2.62, tv_top + 0.018, 0.25 + side), Vector3(0.20, 0.035, 0.16), steel)
		soft_box("Television", Vector3(2.68, tv_top + 0.31, 0.25), Vector3(0.082, 0.56, 1.03), 0.032, steel)
		box("OffScreen", Vector3(2.632, tv_top + 0.326, 0.25), Vector3(0.016, 0.48, 0.947), screen)
	box("SetTopBox", Vector3(2.56, tv_top + 0.024, -0.18), Vector3(0.18, 0.048, 0.24), steel)
	box("StandbyDot", Vector3(2.468, tv_top + 0.024, -0.11), Vector3(0.008, 0.010, 0.012), standby_led)
	box("Remote", Vector3(2.52, tv_top + 0.011, 0.66), Vector3(0.15, 0.022, 0.043), steel)

	# Verified CC0 modern coffee table + porcelain tea set in front of lounge chair (clear of readback spots & walk paths).
	var table_info: Dictionary = place_shared_gltf("CoffeeTable", "modern_coffee_table_01",
		Vector3(0.55, 0.0, 1.15), PI * 0.5, Vector3(0.76, 0.90, 0.78), 0.0)
	if table_info.get("placed", false):
		var table_top: float = table_info["max_y"]
		box("CoffeeTableCollider", Vector3(0.55, table_top * 0.5, 1.15), Vector3(0.92, table_top, 0.46), null, true)
		place_shared_gltf("TeaSet", "tea_set_01",
			Vector3(0.54, table_top, 1.14), 0.18, Vector3.ONE * 0.68, table_top, false,
			["tea_set_01_teapot_01*", "tea_set_01_cup_small_01", "tea_set_01_cup_small_02",
			"tea_set_01_saucer_circular_03", "tea_set_01_saucer_circular_04"], true)

	# Verified CC0 tall corner potted plants (pachira_aquatica_01 + potted_plant_01) & mid-century lounge chair.
	place_shared_gltf("OceanCornerPlant", "pachira_aquatica_01",
		Vector3(2.38, 0.16, -2.38), 0.65, Vector3.ONE * 1.05, 0.16, false,
		["pachira_aquatica_01_bark_a", "pachira_aquatica_01_leaves_a"], true)
	cylinder("OceanCornerPot", Vector3(2.38, 0.14, -2.38), 0.17, 0.13, 0.28, ceramic)
	place_gltf("CornerPlant", "potted_plant_01", Vector3(2.40, 0.0, 2.30), -0.7, Vector3.ONE * 0.86, 0.0)
	var chair_info: Dictionary = place_gltf("LoungeChair", "mid_century_lounge_chair",
		Vector3(0.55, 0.0, 2.18), -2.25, Vector3.ONE * 0.80, 0.0)
	if chair_info.get("placed", false):
		box("LoungeChairCollider", Vector3(0.55, 0.42, 2.18), Vector3(0.72, 0.84, 0.76), null, true)

	cable([Vector3(-2.976, 0.26, 1.315), Vector3(-2.92, 0.065, 1.42), Vector3(-2.71, 0.027, 1.39),
		Vector3(-2.57, 0.030, 1.24), Vector3(-2.50, 0.029, 1.40), Vector3(-2.65, 0.027, 1.51)],
		steel, 0.0065, "ChargingCable")
	box("Charger", Vector3(-2.63, 0.028, 1.51), Vector3(0.057, 0.052, 0.045), cream)


func place_shared_gltf(label: String, asset_id: String, location: Vector3, rot_y: float = 0.0,
		prop_scale: Vector3 = Vector3.ONE, anchor_y: float = NAN, anchor_top: bool = false,
		keep_prefixes: Array[String] = [], recenter_xz: bool = false) -> Dictionary:
	var path := ""
	for suffix: String in ["_2k.gltf", "_1k.gltf"]:
		var candidate: String = "%s/%s/%s%s" % [SHARED_INTERIOR_ROOT, asset_id, asset_id, suffix]
		if ResourceLoader.exists(candidate):
			path = candidate
			break
	if path.is_empty():
		return {"placed": false}
	return _instantiate_gltf_path(label, path, location, rot_y, prop_scale, anchor_y, anchor_top, keep_prefixes, recenter_xz)


func place_gltf(label: String, asset_id: String, location: Vector3, rot_y: float = 0.0,
		prop_scale: Vector3 = Vector3.ONE, anchor_y: float = NAN, anchor_top: bool = false) -> Dictionary:
	var path: String = "%s/%s/%s_2k.gltf" % [MODEL_ROOT, asset_id, asset_id]
	if not ResourceLoader.exists(path):
		return {"placed": false}
	return _instantiate_gltf_path(label, path, location, rot_y, prop_scale, anchor_y, anchor_top)


func _instantiate_gltf_path(label: String, path: String, location: Vector3, rot_y: float = 0.0,
		prop_scale: Vector3 = Vector3.ONE, anchor_y: float = NAN, anchor_top: bool = false,
		keep_prefixes: Array[String] = [], recenter_xz: bool = false) -> Dictionary:
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return {"placed": false}
	var instance: Node = (packed as PackedScene).instantiate()
	if not (instance is Node3D):
		instance.queue_free()
		return {"placed": false}
	if not keep_prefixes.is_empty():
		_filter_mesh_children(instance, keep_prefixes)
	var holder := Node3D.new()
	holder.name = label
	holder.position = location
	holder.rotation.y = rot_y
	holder.scale = prop_scale
	add_child(holder)
	holder.add_child(instance)
	if recenter_xz:
		var local_box: Dictionary = _measure_local_bounds(instance, instance)
		if local_box["valid"]:
			var cx: float = (local_box["min_x"] + local_box["max_x"]) * 0.5
			var cz: float = (local_box["min_z"] + local_box["max_z"]) * 0.5
			(instance as Node3D).position -= Vector3(cx, 0.0, cz)
	var bounds: Dictionary = _measure_local_bounds(holder, self)
	if bounds["valid"] and not is_nan(anchor_y):
		var shift: float = (anchor_y - bounds["max_y"]) if anchor_top else (anchor_y - bounds["min_y"])
		holder.position.y += shift
		bounds["min_y"] += shift
		bounds["max_y"] += shift
	var prop_stack: Array[Node] = [holder]
	while not prop_stack.is_empty():
		var cur: Node = prop_stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur
			mi.visibility_range_end = 90.0
			if mi.mesh != null:
				var sz: Vector3 = mi.mesh.get_aabb().size * prop_scale
				if maxf(sz.x, maxf(sz.y, sz.z)) < 0.75:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch: Node in cur.get_children():
			prop_stack.append(ch)
	return {
		"placed": true,
		"node": holder,
		"min_y": bounds["min_y"],
		"max_y": bounds["max_y"],
	}


func _filter_mesh_children(root_node: Node, keep_patterns: Array[String]) -> void:
	var to_remove: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var matched: bool = false
			for pat: String in keep_patterns:
				if pat.ends_with("*"):
					if cur.name.begins_with(pat.substr(0, pat.length() - 1)):
						matched = true
						break
				elif cur.name == pat:
					matched = true
					break
			if not matched:
				to_remove.append(cur)
		for ch: Node in cur.get_children():
			stack.append(ch)
	for mi: MeshInstance3D in to_remove:
		if mi.get_parent() != null:
			mi.get_parent().remove_child(mi)
		mi.free()


func _measure_local_bounds(root_node: Node3D, ref_space: Node3D) -> Dictionary:
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	var stack: Array[Node] = [root_node]
	var inv_ref: Transform3D = ref_space.global_transform.affine_inverse()
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current
			if mi.mesh != null:
				var aabb: AABB = mi.mesh.get_aabb()
				var to_ref: Transform3D = inv_ref * mi.global_transform
				for i: int in range(8):
					var corner: Vector3 = to_ref * aabb.get_endpoint(i)
					min_p = min_p.min(corner)
					max_p = max_p.max(corner)
		for child: Node in current.get_children():
			stack.append(child)
	var valid: bool = min_p.y < INF and max_p.y > -INF
	return {
		"valid": valid,
		"min_x": min_p.x if valid else 0.0,
		"max_x": max_p.x if valid else 0.0,
		"min_y": min_p.y if valid else 0.0,
		"max_y": max_p.y if valid else 0.0,
		"min_z": min_p.z if valid else 0.0,
		"max_z": max_p.z if valid else 0.0,
	}


func cable(points: Array[Vector3], material: Material, radius: float, label: String) -> void:
	for index: int in range(points.size() - 1):
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = a.distance_to(b)
		mesh.radial_segments = 8
		mesh.rings = 1
		var segment := mesh_node(label, mesh, material, (a + b) * 0.5)
		segment.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


func surface(color: Color, roughness: float, detail: int, metallic: float = 0.0,
		emission: Color = Color.BLACK, emission_energy: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("metallic", metallic)
	material.set_shader_parameter("emission_color", emission)
	material.set_shader_parameter("emission_energy", emission_energy)
	material.set_shader_parameter("detail_kind", detail)
	if detail > 0 and detail <= _pbr_sets.size():
		var maps: Array = _pbr_sets[detail - 1]
		material.set_shader_parameter("surface_color", maps[0])
		material.set_shader_parameter("surface_normal", maps[1])
		material.set_shader_parameter("surface_roughness", maps[2])
	return material


func mesh_node(label: String, mesh: Mesh, material: Material, location: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	object.name = label
	object.mesh = mesh
	object.material_override = material
	var target: Node3D = self if parent == null else parent
	target.add_child(object)
	object.position = location
	return object


func box(label: String, location: Vector3, size: Vector3, material: Material, collider: bool = false, parent: Node3D = null) -> MeshInstance3D:
	if collider:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		var target: Node3D = self if parent == null else parent
		target.add_child(body)
		body.position = location
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
	if material == null:
		return null
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_node(label, mesh, material, location, parent)


func soft_box(label: String, location: Vector3, size: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var base := BoxMesh.new()
	base.size = size
	base.subdivide_width = 8
	base.subdivide_height = 8
	base.subdivide_depth = 8
	var arrays: Array = base.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inner: Vector3 = size * 0.5 - Vector3.ONE * radius
	for index: int in range(vertices.size()):
		var core: Vector3 = vertices[index].clamp(-inner, inner)
		normals[index] = (vertices[index] - core).normalized()
		vertices[index] = core + normals[index] * radius
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh_node(label, mesh, material, location)


func cylinder(label: String, location: Vector3, upper: float, lower: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = upper
	mesh.bottom_radius = lower
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	mesh_node(label, mesh, material, location)
