extends Node3D

## Exterior visible from the shared apartment. Positions are in world metres.
const ROAD_CENTER := CoastalLayout.HIGHWAY_X
const ROAD_HEIGHT := CoastalLayout.ROAD_HEIGHT
const TRAFFIC_STEP := 0.25
const BATCH_CELL_SIZE := 192.0
const TRAFFIC_PALETTE := [Color("#aa7863"), Color("#536877"), Color("#b2aca0"), Color("#696e56"), Color("#9a8a69")]
const WARM_WINDOW_PALETTE := [Color("#f5ca82"), Color("#e8aa5e"), Color("#dfd2b0"), Color("#f0b86e"), Color("#d6c49a")]
const DISTRICTS := preload("res://the_waves/city/living_districts.gd")
const CITY_SHADER := preload("res://the_waves/shaders/city_surface.gdshader")
const ASPHALT := preload("res://the_waves/assets/city_surfaces/Asphalt012_Color.jpg")
const CONCRETE := preload("res://the_waves/assets/city_surfaces/Concrete034_Color.jpg")
const CONCRETE_NORMAL := preload("res://the_waves/assets/pbr/Concrete034_NormalGL.jpg")
const CONCRETE_ROUGHNESS := preload("res://the_waves/assets/pbr/Concrete034_Roughness.jpg")
const ASPHALT_NORMAL := preload("res://the_waves/assets/pbr/Asphalt012_NormalGL.jpg")
const ASPHALT_ROUGHNESS := preload("res://the_waves/assets/pbr/Asphalt012_Roughness.jpg")

const CITY_LIGHTS_SHADER_CODE := """
shader_type spatial;
render_mode cull_back;

uniform float sim_time = 0.0;
uniform float tsunami_active = 0.0;
uniform float wave_advance = -3000.0;
uniform vec2 wave_dir = vec2(0.0, 1.0);
uniform float emission_boost = 2.0;
uniform float is_beacon = 0.0;
uniform float interior_mapping = 0.0;

varying vec3 world_pos;
varying vec3 world_norm;
varying vec2 room_uv;
varying vec3 room_seed_pos;

float grid_hash(vec2 cell) {
	vec3 key = fract(vec3(cell.xyx) * 0.1031);
	key += dot(key, key.yzx + 33.33);
	return fract((key.x + key.y) * key.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	room_seed_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	room_uv.y = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	if (abs(NORMAL.x) > 0.5) {
		room_uv.x = clamp(-VERTEX.z * sign(NORMAL.x) + 0.5, 0.0, 1.0);
	} else {
		room_uv.x = clamp(VERTEX.x * sign(NORMAL.z) + 0.5, 0.0, 1.0);
	}
}

void fragment() {
	vec3 base = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float power = 1.0;
	if (tsunami_active > 0.5) {
		vec2 grid = floor(world_pos.xz / 42.0);
		float block_seed = grid_hash(grid);
		float dist_ahead = dot(wave_dir, world_pos.xz) - wave_advance;
		float trip_offset = 18.0 + block_seed * 48.0;
		float margin = dist_ahead - trip_offset;
		if (margin < 0.0) {
			power = 0.0;
		} else if (margin < 58.0) {
			float t_zone = margin / 58.0;
			float f1 = sin(sim_time * (18.0 + block_seed * 17.0) + block_seed * 61.0);
			float f2 = sin(sim_time * (35.0 + block_seed * 23.0) + block_seed * 29.0);
			float pulse = step(0.18 - t_zone * 0.68, f1 * 0.6 + f2 * 0.4);
			float surge_flash = 1.0 + 0.35 * (1.0 - t_zone) * max(0.0, f1);
			power = mix(0.06, surge_flash, pulse);
		}
	}
	if (is_beacon > 0.5) {
		float blink = 0.18 + 0.82 * smoothstep(-0.15, 0.45, sin(sim_time * 2.5 + world_pos.x * 0.13));
		power *= blink;
	}

	vec3 lit_rgb = base;
	if (interior_mapping > 0.5 && power > 0.01 && abs(world_norm.y) < 0.5) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, world_pos);
		float im_blend = 1.0 - smoothstep(160.0, 290.0, cam_dist);
		if (im_blend > 0.01) {
			vec3 N = normalize(world_norm);
			vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N));
			vec3 B = vec3(0.0, 1.0, 0.0);
			vec3 ray_world = normalize(world_pos - CAMERA_POSITION_WORLD);
			vec3 rd = vec3(dot(ray_world, T), dot(ray_world, B), max(dot(ray_world, -N), 0.12));

			float s1 = grid_hash(room_seed_pos.xz * 0.37 + vec2(room_seed_pos.y * 0.53, 1.7));
			float s2 = grid_hash(room_seed_pos.zy * 0.41 + vec2(room_seed_pos.x * 0.29, 7.3));
			float s3 = grid_hash(room_seed_pos.xy * 0.61 + vec2(room_seed_pos.z * 0.19, 13.1));
			float depth = 0.72 + s1 * 0.45;
			vec3 ro = vec3(clamp(room_uv, 0.002, 0.998), 0.0);

			float tx = (rd.x >= 0.0) ? (1.0 - ro.x) / max(rd.x, 1e-4) : -ro.x / min(rd.x, -1e-4);
			float ty = (rd.y >= 0.0) ? (1.0 - ro.y) / max(rd.y, 1e-4) : -ro.y / min(rd.y, -1e-4);
			float tz = depth / rd.z;
			float t_hit = min(min(tx, ty), tz);
			vec3 hit = ro + rd * t_hit;
			float depth_norm = clamp(hit.z / depth, 0.0, 1.0);

			vec3 wall_tint = mix(vec3(0.96, 0.85, 0.68), vec3(0.84, 0.90, 0.88), s2 * 0.30) * base;
			vec3 interior_col;
			if (ty <= tx && ty <= tz) {
				if (rd.y > 0.0) {
					float lamp_d = length(vec2(hit.x - (0.5 + (s2 - 0.5) * 0.24), depth_norm - 0.48));
					float lamp_glow = smoothstep(0.34, 0.05, lamp_d);
					interior_col = wall_tint * (0.80 - 0.18 * depth_norm) + base * lamp_glow * 1.55;
				} else {
					float pool = exp(-pow(hit.x - 0.5, 2.0) * 3.5) * (0.55 + 0.45 * (1.0 - depth_norm));
					interior_col = wall_tint * (0.26 + 0.34 * pool);
				}
			} else if (tz <= tx && tz <= ty) {
				float lamp_x = 0.5 + (s2 - 0.5) * 0.32;
				float wall_grad = 0.44 + 0.56 * smoothstep(0.0, 0.95, hit.y) * exp(-pow(hit.x - lamp_x, 2.0) * 2.2);
				float furn_h = 0.25 + s3 * 0.17;
				float furn_mask = step(hit.y, furn_h) * step(0.14 + s1 * 0.18, hit.x) * step(hit.x, 0.72 + s2 * 0.16);
				float frame_mask = step(0.45, s3) * step(0.32, hit.x) * step(hit.x, 0.68) * step(0.50, hit.y) * step(hit.y, 0.76);
				float edge_ao = smoothstep(0.0, 0.14, hit.x) * smoothstep(1.0, 0.86, hit.x) * smoothstep(0.0, 0.12, hit.y);
				interior_col = wall_tint * wall_grad * (0.68 + 0.32 * edge_ao);
				interior_col *= mix(1.0, 0.36, furn_mask);
				interior_col *= mix(1.0, 0.70, frame_mask);
			} else {
				float side_grad = 0.38 + 0.50 * smoothstep(0.0, 0.95, hit.y) * (1.0 - 0.30 * depth_norm);
				float side_edge = smoothstep(0.0, 0.14, hit.y) * smoothstep(1.0, 0.86, hit.y);
				interior_col = wall_tint * side_grad * (0.72 + 0.28 * side_edge);
			}

			// Venetian blinds or side curtains on the window plane
			float blind_bottom = mix(0.86, 0.46, s2);
			float in_blind = step(0.35, s1) * smoothstep(blind_bottom - 0.02, blind_bottom + 0.02, room_uv.y);
			float slats = 0.56 + 0.44 * sin(room_uv.y * 78.0);
			interior_col *= mix(1.0, 0.34 + 0.36 * slats, in_blind);

			float curtain_w = 0.13 + s2 * 0.08;
			float in_curtain = step(s1, 0.35) * step(0.30, s3) * max(
				smoothstep(curtain_w + 0.03, curtain_w - 0.02, room_uv.x),
				smoothstep(1.0 - curtain_w - 0.03, 1.0 - curtain_w + 0.02, room_uv.x));
			float folds = 0.76 + 0.24 * sin(room_uv.x * 95.0);
			interior_col *= mix(1.0, 0.40 * folds, in_curtain);

			float frame_ao = smoothstep(0.0, 0.05, room_uv.y) * smoothstep(1.0, 0.95, room_uv.y)
				* smoothstep(0.0, 0.04, room_uv.x) * smoothstep(1.0, 0.96, room_uv.x);
			interior_col *= (0.70 + 0.30 * frame_ao);

			lit_rgb = mix(base, interior_col * 1.48, im_blend);
		}
	}

	float facing = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.5);
	vec3 dark_glass = mix(base * 0.14, vec3(0.26, 0.33, 0.36), 0.12 + facing * 0.35);
	ALBEDO = mix(dark_glass, mix(lit_rgb * 0.85, dark_glass, facing * 0.30), clamp(power, 0.0, 1.0));
	EMISSION = lit_rgb * emission_boost * power;
	ROUGHNESS = mix(0.22, 0.42, clamp(power, 0.0, 1.0));
	SPECULAR = 0.28;
}
"""

const FOLIAGE_SHADER_CODE := """
shader_type spatial;
render_mode cull_back;

uniform float simulation_time = 0.0;
uniform float wetness = 0.0;
uniform float wind_strength = 0.55;
uniform vec2 wind_dir = vec2(0.0, 1.0);
uniform float tsunami_active = 0.0;
uniform float wave_advance = -3000.0;

varying vec3 world_point;
varying vec3 world_normal;
varying float crown_height;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crown_height = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	float local_wind = wind_strength;
	if (tsunami_active > 0.5) {
		float dist_ahead = dot(wind_dir, wp.xz) - wave_advance;
		float squall = 1.0 - smoothstep(-60.0, 480.0, dist_ahead);
		local_wind += squall * 1.9;
	}
	float phase = wp.x * 0.23 + wp.z * 0.19;
	float gust = sin(phase - simulation_time * (1.35 + local_wind * 1.15));
	float cross_gust = cos(wp.x * 0.31 - wp.z * 0.27 + simulation_time * (0.95 + local_wind * 0.75));
	float flutter = sin(wp.x * 3.7 + wp.y * 4.3 + simulation_time * (3.8 + local_wind * 2.4));
	vec3 tip = VERTEX * vec3(9.5, 11.5, 9.5);
	float lobes = sin(tip.x + cos(tip.z)) * sin(tip.y - tip.z);
	VERTEX *= 1.0 + lobes * 0.16;
	float bend = (0.045 + crown_height * 0.115) * local_wind;
	VERTEX.x += (wind_dir.x * (0.45 + 0.55 * gust) + cross_gust * 0.35) * bend + flutter * 0.014 * local_wind;
	VERTEX.z += (wind_dir.y * (0.45 + 0.55 * gust) - cross_gust * 0.25) * bend + flutter * 0.014 * local_wind;
	VERTEX.y -= abs(gust) * 0.025 * local_wind * crown_height;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.18));
	vec3 normal_axis = abs(world_normal);
	float leaf_a = sin(world_point.x * 16.5 + sin(world_point.z * 12.0)) * sin(world_point.y * 19.0 + world_point.z * 15.5);
	float leaf_b = cos(world_point.x * 7.3 - world_point.z * 8.1 + world_point.y * 6.4);
	float distance_fade = 1.0 - smoothstep(0.35, 1.6, length(fwidth(world_point * 14.0)));
	float dapple = (leaf_a * 0.18 + leaf_b * 0.12) * distance_fade;
	float top_lift = clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 color = base * (0.68 + dapple + top_lift * 0.34);
	ALBEDO = color;
	AO = 0.58 + top_lift * 0.38;
	ROUGHNESS = mix(0.88, 0.50, wetness);
	SPECULAR = mix(0.16, 0.34, wetness);
	BACKLIGHT = color * 0.24;
}
"""

const HEADLIGHT_GLOW_SHADER_CODE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform float wet_boost = 0.35;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.15)) * vec2(2.2, 1.25);
	float d = length(p);
	float core = exp(-d * d * 4.5) * smoothstep(1.0, 0.1, d);
	float beam = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.15, UV.y);
	float alpha = core * beam * (0.28 + wet_boost * 0.42);
	ALBEDO = COLOR.rgb * alpha;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
"""

@export_range(0, 12, 1) var vehicles_per_lane: int = 5

var batches: Dictionary[String, Array] = {}
var vehicle_bodies: MultiMesh
var vehicle_roofs: MultiMesh
var vehicle_wheels: MultiMesh
var vehicle_headlights: MultiMesh
var vehicle_taillights: MultiMesh
var vehicle_glows: MultiMesh
var vehicle_origins: Array[Vector4] = []
var vehicle_stops := PackedFloat32Array()
var vehicle_travel := PackedFloat32Array()
var vehicle_removed := PackedByteArray()
var districts: RefCounted
var traffic_sample_time: float = 0.0
var flood_latched: bool = false
var visible_vehicle_count: int = 0
var traffic_state: OceanState
var asphalt: ShaderMaterial
var canopy_material: ShaderMaterial
var city_lights_shader: Shader
var city_light_materials: Array[ShaderMaterial] = []
var headlight_glow_material: ShaderMaterial
var rain: float
var wetness: float = 0.0
var land_footprints: Array[Rect2] = []
var street_footprints: Array[Rect2] = []
var structure_footprints: Array[Rect2] = []
var traffic_render_time: float = -1.0


func _ready() -> void:
	build_apartment_host()
	build_highway()
	build_residential()
	districts = DISTRICTS.new()
	districts.build(self)
	flush_batches()
	build_traffic()


func build_apartment_host() -> void:
	var floor_y: float = ApartmentLayout.FLOOR
	cube("concrete", Vector3(0, (floor_y - 0.26) * 0.5, 0),
		Vector3(6.08, floor_y - 0.26, 6.08), Color("#aaa398"))
	for level: int in range(ApartmentLayout.LEVEL - 1):
		var y: float = 1.83 + level * (floor_y / (ApartmentLayout.LEVEL - 1))
		for side: float in [-1.0, 1.0]:
			cube("window", Vector3(3.06, y, 1.32 * side), Vector3(0.05, 1.43, 1.55), Color("#465556"))
			cube("window", Vector3(1.32 * side, y, -3.06), Vector3(1.55, 1.43, 0.05), Color("#4a5754"))
			cube("concrete", Vector3(1.32 * side, y - 0.79, -3.24), Vector3(2.0, 0.16, 0.6), Color("#b0a391"))
	cube("concrete", Vector3(0, floor_y - 0.26, 0), Vector3(6.32, 0.27, 6.31), Color("#b2a897"))
	cube("concrete", Vector3(0, floor_y + ApartmentLayout.HEIGHT + 0.18, 0),
		Vector3(6.36, 0.20, 6.35), Color("#a19a8b"))


func build_highway() -> void:
	var start: float = CoastalLayout.HIGHWAY_START
	var length: float = CoastalLayout.HIGHWAY_LENGTH
	var middle: float = start + length * 0.5
	cube("road", Vector3(ROAD_CENTER, ROAD_HEIGHT - 0.20, middle),
		Vector3(CoastalLayout.HIGHWAY_WIDTH, 0.40, length), Color("#3b4243"))
	for lateral: float in [-11.0, 0.0, 11.0]:
		cube("concrete", Vector3(ROAD_CENTER + lateral, ROAD_HEIGHT + 0.38, middle),
			Vector3(0.45, 0.76, length), Color("#a49e92"))
	for lateral: float in [-10.4, -0.72, 0.72, 10.4]:
		cube("marking", Vector3(ROAD_CENTER + lateral, ROAD_HEIGHT + 0.018, middle),
			Vector3(0.12, 0.019, length - 0.4), Color("#ded9be"))
	for lane: int in [-2, -1, 1, 2]:
		for step: int in range(int(length / 9.25)):
			cube("marking", Vector3(ROAD_CENTER + lane * 3.45, ROAD_HEIGHT + 0.019, start + 3.0 + step * 9.25),
				Vector3(0.13, 0.019, 3.5), Color("#c7c7b5"))
	for index: int in range(int(length / 19.0)):
		var z: float = start + 6.0 + index * 19.0
		for side: float in [-1.0, 1.0]:
			var x: float = ROAD_CENTER + side * 10.85
			cube("rail", Vector3(x, ROAD_HEIGHT + 3.15, z), Vector3(0.12, 6.3, 0.12), Color("#646b66"))
			cube("rail", Vector3(x - side * 0.8, ROAD_HEIGHT + 6.3, z), Vector3(1.6, 0.07, 0.10), Color("#646b66"))
			cube("dark", Vector3(x - side * 1.56, ROAD_HEIGHT + 6.32, z), Vector3(0.46, 0.08, 0.36), Color("#464d4b"))
			cube("streetlamp_glow", Vector3(x - side * 1.58, ROAD_HEIGHT + 6.22, z), Vector3(0.40, 0.11, 0.32), Color("#ffd896"))


func build_residential() -> void:
	modern_tower(Vector2(45, -13), Vector2(15, 17), 17, 0)
	modern_tower(Vector2(46, 10), Vector2(13, 15), 8, 1)
	modern_tower(Vector2(65, 39), Vector2(14, 16), 23, 2)
	modern_tower(Vector2(62, -61), Vector2(15, 16), 13, 1)
	modern_tower(Vector2(94, -7), Vector2(17, 17), 25, 0)
	modern_tower(Vector2(52, 62), Vector2(16, 18), 11, 1)
	modern_tower(Vector2(97, 61), Vector2(14, 17), 19, 2)


func modern_tower(site: Vector2, size: Vector2, floors: int, kind: int) -> void:
	var light: Color = [Color("#d9d9d0"), Color("#d0d0c8"), Color("#d3d8d4")][kind]
	var reveal: Color = [Color("#a9afa8"), Color("#a6a69a"), Color("#929d9a")][kind]
	var trim: Color = reveal.darkened(0.24)
	var base := 0.9
	var floor_height := 3.06
	var h: float = floors * floor_height
	var front: float = site.x - size.x * 0.5
	# Main structural core and secondary wing
	cube("concrete", Vector3(site.x + 0.32, base + h * 0.49, site.y),
		Vector3(size.x - 0.64, h * 0.98, size.y - 0.5), light)
	var wing_x: float = site.x + (0.18 if kind == 1 else 0.34) * size.x
	var wing_z: float = site.y + (0.26 if kind != 2 else -0.28) * size.y
	var wing_h: float = h + (1.9 if kind == 0 else -7.1)
	cube("concrete", Vector3(wing_x, base + wing_h * 0.5, wing_z),
		Vector3(size.x * 0.52, wing_h, size.y * 0.59), light.darkened(0.065))
	# Roof slab, parapet rim, elevator bulkhead, water tanks, and antenna mast
	cube("concrete", Vector3(site.x, base + h, site.y), Vector3(size.x + 0.58, 0.42, size.y + 0.2), light)
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(site.x, base + h + 0.55, site.y + side * (size.y * 0.5 - 0.12)),
			Vector3(size.x + 0.42, 0.72, 0.28), reveal)
		cube("concrete", Vector3(site.x + side * (size.x * 0.5 - 0.04), base + h + 0.55, site.y),
			Vector3(0.28, 0.72, size.y), reveal)
	# Lift machine room bulkhead with dark louver vents
	var bh_pos := Vector3(site.x + 1.25, base + h + 1.35, site.y - size.y * 0.11)
	cube("concrete", bh_pos, Vector3(4.5, 2.7, 4.0), reveal)
	cube("dark", bh_pos + Vector3(-2.27, 0.22, 0.0), Vector3(0.06, 0.75, 2.2), Color("#464d4b"))
	# Twin rooftop water tanks on raised plinths
	for t_idx: int in range(2):
		var tz: float = site.y + size.y * 0.22 + (t_idx - 0.5) * 2.25
		var tx: float = site.x - 1.65
		cube("concrete", Vector3(tx, base + h + 0.50, tz), Vector3(1.5, 0.65, 1.5), trim)
		cube("fixture", Vector3(tx, base + h + 1.55, tz), Vector3(1.65, 1.48, 1.65), Color("#9ea49b"))
	# Rooftop communication mast + red aviation beacon on tall towers
	var mast_h: float = 5.2 if floors >= 17 else 3.2
	var mast_x: float = site.x + 1.25
	var mast_z: float = site.y - size.y * 0.11
	cube("rail", Vector3(mast_x, base + h + 2.7 + mast_h * 0.5, mast_z), Vector3(0.12, mast_h, 0.12), Color("#6d726e"))
	cube("rail", Vector3(mast_x, base + h + 2.7 + mast_h * 0.72, mast_z), Vector3(1.65, 0.06, 0.06), Color("#6d726e"))
	if floors >= 17:
		cube("beacon", Vector3(mast_x, base + h + 2.7 + mast_h + 0.16, mast_z), Vector3(0.26, 0.26, 0.26), Color("#ff3828"))

	# Ground-floor shopfront podium with recessed glazing, warm interior bays, and overhanging awning
	cube("concrete", Vector3(site.x, base + 1.46, site.y), Vector3(size.x + 1.2, 2.9, size.y + 0.65), reveal)
	cube("awning", Vector3(front - 1.15, base + 2.74, site.y), Vector3(1.55, 0.14, size.y * 0.92),
		[Color("#566963"), Color("#6d5b4a"), Color("#4d5c66")][kind], Basis(Vector3.FORWARD, 0.10))
	for bay: int in range(5):
		var gz: float = site.y + (bay - 2) * size.y / 5.25
		var shop_lit: bool = (bay + kind) % 2 == 0
		cube("lit_window" if shop_lit else "window",
			Vector3(front - 0.62, base + 1.25, gz), Vector3(0.08, 2.15, size.y / 6.3),
			WARM_WINDOW_PALETTE[(bay + kind) % WARM_WINDOW_PALETTE.size()] if shop_lit else Color("#3c4b4c"))
		cube("concrete", Vector3(front - 0.72, base + 1.46, gz + size.y / 10.5),
			Vector3(0.32, 2.9, 0.34), light.darkened(0.08))

	# Front vertical flanking piers
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(front - 0.38, base + h * 0.5, site.y + side * (size.y * 0.5 - 0.26)),
			Vector3(0.80, h, 0.67), light)

	for floor_index: int in range(1, floors):
		var y: float = base + floor_index * floor_height
		# Floor slab / balcony soffit projection
		cube("concrete", Vector3(front - 0.20, y, site.y), Vector3(1.65, 0.18, size.y), light)
		for bay: int in range(5):
			var z: float = site.y + (bay - 2) * size.y / 5.25
			var bay_w: float = size.y / 6.95
			var is_lit: bool = (bay * 5 + floor_index * 7 + kind * 3) % 9 == 0 or (bay + floor_index * 3) % 13 == 0
			if is_lit:
				var warm: Color = WARM_WINDOW_PALETTE[(bay + floor_index * 2 + kind) % WARM_WINDOW_PALETTE.size()]
				cube("lit_window", Vector3(front + 0.285, y + 1.46, z), Vector3(0.08, 2.18, bay_w), warm)
			else:
				var window_color: Color = Color("#4d6062").lerp(Color("#82918e"), (bay * 7 + floor_index * 3) % 11 / 14.0)
				cube("window", Vector3(front + 0.285, y + 1.46, z), Vector3(0.08, 2.18, bay_w), window_color)
			# Recessed window frame: center mullion + horizontal transom bar
			cube("rail", Vector3(front + 0.205, y + 1.48, z), Vector3(0.058, 2.20, 0.048), trim)
			cube("rail", Vector3(front + 0.205, y + 2.08, z), Vector3(0.056, 0.048, bay_w), trim)
			# Balcony with side privacy divider fin, tinted glass balustrade, and top handrail
			if (bay + kind + floor_index / 3) % 3 != 0:
				cube("balcony_glass", Vector3(front - 0.94, y + 0.58, z),
					Vector3(0.047, 0.72, size.y / 6.35), Color("#7a999a"))
				cube("rail", Vector3(front - 0.94, y + 0.98, z),
					Vector3(0.075, 0.065, size.y / 6.28), Color("#4c5958"))
				if bay % 2 == 0:
					cube("concrete", Vector3(front - 0.52, y + 1.48, z + size.y / 11.4),
						Vector3(0.84, 2.86, 0.14), reveal)
			# Exterior AC condenser unit with dark fan grille on ledge
			if (bay + floor_index + kind) % 4 == 0:
				cube("fixture", Vector3(front - 0.12, y + 0.34, z + 0.64),
					Vector3(0.44, 0.36, 0.62), light.darkened(0.14))
				cube("dark", Vector3(front - 0.35, y + 0.34, z + 0.64),
					Vector3(0.04, 0.24, 0.40), Color("#464d4b"))
		# Side facades with eyebrow ledges, frames, warm lit bays, and occasional AC condensers
		for side: float in [-1.0, 1.0]:
			var sz: float = site.y + side * (size.y * 0.5 - 0.18)
			if floor_index % 2 == 0:
				cube("concrete", Vector3(site.x, y + 0.12, sz + side * 0.16),
					Vector3(size.x * 0.88, 0.14, 0.34), reveal)
			for bay: int in range(4):
				var x: float = site.x + (bay - 1.5) * size.x / 4.6
				var side_lit: bool = (bay * 3 + floor_index * 5 + int(side + 2.0) + kind) % 10 == 0
				if side_lit:
					cube("lit_window", Vector3(x, y + 1.55, sz), Vector3(size.x / 6.5, 1.90, 0.095),
						WARM_WINDOW_PALETTE[(bay + floor_index) % WARM_WINDOW_PALETTE.size()])
				else:
					cube("window", Vector3(x, y + 1.55, sz),
						Vector3(size.x / 6.5, 1.90, 0.095), Color("#607677").lightened(((bay + floor_index) % 5) * 0.037))
				cube("rail", Vector3(x, y + 1.55, sz + side * 0.065), Vector3(0.05, 1.92, 0.05), trim)
				if (bay + floor_index) % 6 == 0:
					cube("fixture", Vector3(x + 0.42, y + 0.42, sz + side * 0.22),
						Vector3(0.56, 0.34, 0.38), light.darkened(0.15))
		# Rear (+X) facade windows so towers viewed from the rooftop also show full architectural depth
		var rear_x: float = site.x + size.x * 0.5 + 0.04
		for bay: int in range(4):
			var rz: float = site.y + (bay - 1.5) * size.y / 4.8
			var rear_lit: bool = (bay * 7 + floor_index * 3 + kind * 5) % 11 == 0
			if rear_lit:
				cube("lit_window", Vector3(rear_x, y + 1.52, rz), Vector3(0.08, 1.88, size.y / 6.8),
					WARM_WINDOW_PALETTE[(bay + floor_index + 1) % WARM_WINDOW_PALETTE.size()])
			else:
				cube("window", Vector3(rear_x, y + 1.52, rz), Vector3(0.08, 1.88, size.y / 6.8),
					Color("#5a6f70").lightened(((bay + floor_index) % 4) * 0.04))
			cube("rail", Vector3(rear_x + 0.05, y + 1.52, rz), Vector3(0.05, 1.90, 0.05), trim)


func tree_at(root_position: Vector3, size: float) -> void:
	var phase: float = fposmod(root_position.x * 0.177 + root_position.z * 0.241, TAU)
	var species: int = int(absf(root_position.x * 13.7 + root_position.z * 7.3)) % 3
	var rotate := Basis(Vector3.UP, phase)
	var slender: float = 0.80 + 0.34 * absf(sin(phase * 2.1))
	var rise: float = 0.82 + 0.30 * absf(cos(phase * 1.6))
	var bark := Color("#5c4e3d").lerp(Color("#6d5f4b"), fposmod(phase * 0.37, 1.0))

	if species == 2 and size < 1.35:
		# Coastal ornamental / palm-like slender multi-segment trunk + radiating layered crown
		var lean := Vector3(cos(phase) * 0.28, 0.0, sin(phase) * 0.28) * size
		var mid: Vector3 = root_position + Vector3.UP * size * 1.75 * rise + lean * 0.45
		var top: Vector3 = root_position + Vector3.UP * size * 3.35 * rise + lean
		var d1: Vector3 = mid - root_position
		var d2: Vector3 = top - mid
		cube("branches", (root_position + mid) * 0.5, Vector3(0.24, d1.length(), 0.24) * size,
			bark, Basis(Quaternion(Vector3.UP, d1.normalized())))
		cube("branches", (mid + top) * 0.5, Vector3(0.18, d2.length(), 0.18) * size,
			bark.lightened(0.06), Basis(Quaternion(Vector3.UP, d2.normalized())))
		for frond: int in range(6):
			var ang: float = phase + frond * TAU / 6.0
			var dir := Vector3(cos(ang), 0.18 - float(frond % 2) * 0.16, sin(ang))
			var f_pos: Vector3 = top + dir * size * 1.15
			var f_rot := Basis(Vector3.UP, -ang) * Basis(Vector3.FORWARD, 0.28)
			var f_col: Color = Color("#3c5534").lerp(Color("#6b804e"), float(frond % 3) * 0.35)
			cube("canopy", f_pos, Vector3(1.85, 0.62, 1.15) * size, f_col, f_rot)
		cube("canopy", top + Vector3.UP * size * 0.35, Vector3(1.45, 0.85, 1.45) * size, Color("#567044"), rotate)
		return

	# Main tapered trunk
	var trunk_h: float = (2.65 if species == 0 else 3.10) * rise
	var trunk_w: float = (0.36 if species == 0 else 0.28) * size
	cube("branches", root_position + Vector3.UP * trunk_h * 0.5 * size,
		Vector3(trunk_w, trunk_h * size, trunk_w), bark)

	# Multi-layered organic leaf clusters (lower shade tier + mid spreading tier + sunlit upper crown)
	var lumps: Array[Vector3]
	if species == 0:
		# Broad Banyan / Rain Tree spreading umbrella crown
		lumps = [
			Vector3(-1.35, 2.75, -0.30), Vector3(1.25, 2.90, 0.45),
			Vector3(0.20, 2.85, -1.25), Vector3(-0.35, 2.95, 1.20),
			Vector3(-1.05, 3.55, 0.70), Vector3(1.00, 3.60, -0.75),
			Vector3(0.05, 4.15, 0.10), Vector3(-0.65, 3.85, -0.60),
			Vector3(0.75, 3.75, 0.55),
		]
	else:
		# Tall tiered tropical urban tree
		lumps = [
			Vector3(-0.92, 2.95, -0.18), Vector3(0.85, 3.30, 0.42),
			Vector3(0.22, 3.15, -0.84), Vector3(-0.48, 3.65, 0.78),
			Vector3(0.76, 3.85, -0.45), Vector3(-0.18, 4.40, 0.16),
			Vector3(0.40, 4.15, 0.48), Vector3(-0.72, 3.95, -0.42),
		]

	for index: int in range(lumps.size()):
		var local_lump: Vector3 = lumps[index]
		var offset: Vector3 = rotate * (local_lump * Vector3(slender, rise, slender)) * size
		var height_norm: float = clampf((local_lump.y - 2.6) / 1.9, 0.0, 1.0)
		var spread: float = (1.12 if species == 0 else 0.92) * (0.72 + (index % 3) * 0.14)
		var shape := Vector3(1.95 * slender * spread, 1.18 * rise * (0.78 + height_norm * 0.24), 1.82 * slender * spread) * size
		# Darker shade greens underneath, warmer sunlit olive-greens near top
		var shade_green := Color("#2f422c")
		var sun_green := Color("#6a7d50") if species == 0 else Color("#5e7648")
		var tint: float = clampf(height_norm * 0.72 + fposmod(index * 0.23 + phase * 0.14, 0.28), 0.0, 1.0)
		var cluster_rot := rotate * Basis(Vector3.UP, index * 1.17)
		cube("canopy", root_position + offset, shape, shade_green.lerp(sun_green, tint), cluster_rot)
		# Forked primary limbs connecting trunk to lower/mid foliage tiers
		if index < 5 and size > 0.85:
			var start: Vector3 = root_position + Vector3.UP * size * (1.55 + 0.16 * index) * rise
			var tip: Vector3 = root_position + offset * Vector3(0.84, 0.90, 0.84)
			var delta: Vector3 = tip - start
			if delta.length_squared() > 0.04:
				var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
				var width: float = size * (0.15 - index * 0.014)
				cube("branches", (start + tip) * 0.5, Vector3(width, delta.length(), width), bark, frame)


func apartment_block(site: Vector2, width: float, depth: float, floors: int, paint: Color,
		seed_rng: RandomNumberGenerator, detailed: bool = true) -> void:
	var h: float = floors * 3.12
	var x: float = site.x - depth * 0.5
	var base: float = 0.65
	var accents: Color = paint.darkened(0.27)
	# Main massing + roof overhang + parapet coping + stair bulkhead + water tank + antenna
	cube("concrete", Vector3(site.x, base + h / 2.0, site.y), Vector3(depth, h, width), paint)
	cube("concrete", Vector3(site.x, base + h + 0.16, site.y), Vector3(depth + 0.44, 0.34, width + 0.45), paint.lightened(0.12))
	# Rooftop parapet rim
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(site.x + side * (depth * 0.5 + 0.06), base + h + 0.52, site.y),
			Vector3(0.22, 0.46, width + 0.36), paint.darkened(0.10))
		cube("concrete", Vector3(site.x, base + h + 0.52, site.y + side * (width * 0.5 + 0.06)),
			Vector3(depth + 0.36, 0.46, 0.22), paint.darkened(0.10))
	# Stair bulkhead + dark access louver
	var bh_x: float = site.x + depth * 0.16
	var bh_z: float = site.y - width * 0.22
	cube("concrete", Vector3(bh_x, base + h + 1.15, bh_z), Vector3(3.1, 2.25, 3.6), paint.darkened(0.18))
	cube("dark", Vector3(bh_x - 1.57, base + h + 1.05, bh_z), Vector3(0.06, 1.55, 0.92), Color("#484f4c"))
	# Rooftop water tank on raised plinth + slim antenna mast
	var tank_x: float = site.x - depth * 0.18
	var tank_z: float = site.y + width * 0.20
	cube("concrete", Vector3(tank_x, base + h + 0.45, tank_z), Vector3(1.4, 0.55, 1.4), accents)
	cube("fixture", Vector3(tank_x, base + h + 1.32, tank_z), Vector3(1.55, 1.25, 1.55), Color("#989d92"))
	cube("rail", Vector3(bh_x + 0.7, base + h + 3.4, bh_z + 0.6), Vector3(0.07, 2.4, 0.07), Color("#6a706b"))

	# Vertical corner pilasters
	for side: float in [-1.0, 1.0]:
		cube("concrete", Vector3(x - 0.145, base + h / 2.0, site.y + side * (width / 2.0 - 0.27)),
			Vector3(0.43, h, 0.62), accents)

	# Ground-floor shopfront awning on street-facing side
	if floors >= 3:
		var awning_col: Color = [Color("#5d6f66"), Color("#7a5c4b"), Color("#54626d"), Color("#6e6953")][int(absf(site.x + site.y)) % 4]
		cube("awning", Vector3(x - 0.68, base + 2.86, site.y), Vector3(1.25, 0.11, width * 0.88),
			awning_col, Basis(Vector3.FORWARD, 0.12))

	var bays: int = maxi(1, int(width / 2.60))
	for floor_index: int in range(floors):
		var y: float = base + floor_index * 3.12
		# Horizontal floor / sun-shading eyebrow ledge
		cube("concrete", Vector3(x - 0.12, y + 0.66, site.y), Vector3(0.50, 0.17, width), paint.darkened(0.14))
		for bay: int in range(bays):
			var z: float = site.y + (bay - (bays - 1) * 0.5) * 2.48
			var is_ground_shop: bool = floor_index == 0 and floors >= 3
			var is_lit: bool = (is_ground_shop and (bay + int(absf(site.x))) % 2 == 0) \
				or ((bay * 5 + floor_index * 3 + int(absf(site.x + site.y))) % 9 == 0)
			if is_lit:
				var warm: Color = WARM_WINDOW_PALETTE[(bay + floor_index + int(absf(site.y))) % WARM_WINDOW_PALETTE.size()]
				cube("lit_window", Vector3(x - 0.036, y + (1.52 if is_ground_shop else 1.86), z),
					Vector3(0.070, 2.05 if is_ground_shop else 1.45, 1.91), warm)
			else:
				var glass := Color("#4c6260").lerp(Color("#828274"), seed_rng.randf() * 0.75)
				cube("window", Vector3(x - 0.036, y + (1.52 if is_ground_shop else 1.86), z),
					Vector3(0.070, 2.05 if is_ground_shop else 1.45, 1.91), glass)
			# Recessed window frame: center mullion + sill/eyebrow hood
			cube("rail", Vector3(x - 0.082, y + 1.88, z), Vector3(0.058, 1.46, 0.061), Color("#b2b1a0"))
			if detailed and floor_index > 0 and (bay + floor_index) % 3 != 0:
				cube("concrete", Vector3(x - 0.50, y + 0.80, z), Vector3(1.21, 0.20, 2.25), paint.lightened(0.07))
				cube("rail", Vector3(x - 1.04, y + 1.23, z), Vector3(0.081, 0.68, 2.15), accents)
				cube("fixture", Vector3(x - 0.29, y + 1.29, z + 0.67), Vector3(0.41, 0.40, 0.63), Color("#c6c2ad"))
				cube("dark", Vector3(x - 0.51, y + 1.29, z + 0.67), Vector3(0.043, 0.25, 0.43), Color("#464d4b"))
			elif not detailed and floor_index > 0 and (bay + floor_index) % 4 == 0:
				# Exterior AC condenser accent on riverbank / mid-ground blocks
				cube("fixture", Vector3(x - 0.22, y + 1.15, z + 0.68), Vector3(0.38, 0.34, 0.56), Color("#bfbba7"))
				cube("dark", Vector3(x - 0.42, y + 1.15, z + 0.68), Vector3(0.04, 0.22, 0.36), Color("#464d4b"))
			# End facade windows on both south (-Z) and north (+Z) walls
			var end_x: float = site.x + (bay - (bays - 1) * 0.5) * (depth * 0.78 / bays)
			for end_side: float in [-1.0, 1.0]:
				var end_z: float = site.y + end_side * (width * 0.5 + 0.041)
				var end_lit: bool = (bay * 3 + floor_index * 7 + int(absf(site.x)) + int(end_side + 2.0)) % 10 == 0
				if end_lit:
					cube("lit_window", Vector3(end_x, y + 1.82, end_z),
						Vector3(1.08, 1.32, 0.09), WARM_WINDOW_PALETTE[(bay + floor_index) % WARM_WINDOW_PALETTE.size()])
				else:
					var end_glass := Color("#4c6260").lerp(Color("#7c8075"), seed_rng.randf() * 0.7)
					cube("window", Vector3(end_x, y + 1.82, end_z),
						Vector3(1.08, 1.32, 0.09), end_glass.darkened(0.08))
				cube("rail", Vector3(end_x, y + 1.82, end_z + end_side * 0.055), Vector3(0.05, 1.34, 0.05), Color("#a8a797"))
				if bay % 2 == 0:
					cube("fixture", Vector3(end_x + 0.14, y + 0.99, end_z + end_side * 0.12),
						Vector3(0.52, 0.32, 0.31), paint.lightened(0.13))
			# Back (+X) facade windows so buildings viewed from the east/apartment never show blank slabs
			var back_x: float = site.x + depth * 0.5 + 0.036
			var back_lit: bool = (bay * 7 + floor_index * 5 + int(absf(site.y))) % 11 == 0
			if back_lit:
				cube("lit_window", Vector3(back_x, y + 1.84, z), Vector3(0.070, 1.38, 1.72),
					WARM_WINDOW_PALETTE[(bay + floor_index + 2) % WARM_WINDOW_PALETTE.size()])
			else:
				var back_glass := Color("#4e6362").lerp(Color("#7c8277"), seed_rng.randf() * 0.65)
				cube("window", Vector3(back_x, y + 1.84, z), Vector3(0.070, 1.38, 1.72), back_glass)
			cube("rail", Vector3(back_x + 0.048, y + 1.84, z), Vector3(0.05, 1.40, 0.055), Color("#a8a797"))
			if floor_index > 0 and (bay + floor_index) % 4 == 0:
				cube("fixture", Vector3(back_x + 0.18, y + 1.12, z + 0.62), Vector3(0.36, 0.32, 0.54), Color("#bfbba7"))
		cube("concrete", Vector3(site.x + depth * 0.5 + 0.10, y + 0.66, site.y), Vector3(0.36, 0.15, width), paint.darkened(0.14))
		for end_side: float in [-1.0, 1.0]:
			cube("concrete", Vector3(site.x, y + 0.61, site.y + end_side * (width * 0.5 + 0.18)),
				Vector3(depth * 0.86, 0.15, 0.36), paint.darkened(0.15))


func cube(group: String, position_world: Vector3, size: Vector3, color: Color, orientation: Basis = Basis.IDENTITY) -> void:
	if group == "terrain":
		land_footprints.append(Rect2(Vector2(position_world.x, position_world.z) - Vector2(size.x, size.z) * 0.5,
			Vector2(size.x, size.z)))
	if group == "road" and orientation == Basis.IDENTITY and is_equal_approx(position_world.y + size.y * 0.5, CoastalLayout.STREET_Y):
		street_footprints.append(Rect2(Vector2(position_world.x, position_world.z) - Vector2(size.x, size.z) * 0.5,
			Vector2(size.x, size.z)))
	if not batches.has(group):
		batches[group] = []
	batches[group].append([Transform3D(orientation.scaled_local(size), position_world), color])


func make_foliage_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 4 organically offset, slightly flattened low-poly leaf-tuft sub-clusters
	var tufts := [
		[Vector3(0.0, 0.04, 0.0), Vector3(0.50, 0.42, 0.50), 0.0],
		[Vector3(0.24, -0.06, 0.16), Vector3(0.38, 0.32, 0.36), 0.7],
		[Vector3(-0.22, -0.04, 0.18), Vector3(0.36, 0.34, 0.38), 1.9],
		[Vector3(0.02, 0.18, -0.22), Vector3(0.38, 0.33, 0.36), 3.1],
	]
	for tuft: Array in tufts:
		var center: Vector3 = tuft[0]
		var radii: Vector3 = tuft[1]
		var twist: float = tuft[2]
		var rings: int = 3
		var segs: int = 7
		for r: int in range(rings):
			var v0: float = float(r) / float(rings) * PI
			var v1: float = float(r + 1) / float(rings) * PI
			for s: int in range(segs):
				var u0: float = twist + float(s) / float(segs) * TAU
				var u1: float = twist + float(s + 1) / float(segs) * TAU
				var p00: Vector3 = tuft_point(center, radii, v0, u0)
				var p10: Vector3 = tuft_point(center, radii, v1, u0)
				var p11: Vector3 = tuft_point(center, radii, v1, u1)
				var p01: Vector3 = tuft_point(center, radii, v0, u1)
				for pt: Vector3 in [p00, p10, p11, p00, p11, p01]:
					surface.set_normal((pt - Vector3(0.0, -0.15, 0.0)).normalized())
					surface.add_vertex(pt)
	return surface.commit()


func tuft_point(center: Vector3, radii: Vector3, phi: float, theta: float) -> Vector3:
	var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
	var bump: float = 1.0 + 0.14 * sin(theta * 3.0 + phi * 2.0) * cos(phi * 2.5 - theta)
	return center + dir * radii * bump


func flush_batches() -> void:
	for group: String in batches:
		var records: Array = batches[group]
		var shape: Mesh = BoxMesh.new()
		if group == "canopy":
			shape = make_foliage_mesh()
		elif group == "branches":
			var branch := CylinderMesh.new()
			branch.top_radius = 0.30
			branch.bottom_radius = 0.50
			branch.height = 1.0
			branch.radial_segments = 6
			branch.rings = 0
			shape = branch
		var material: Material = configure_finish(group)
		if shape is PrimitiveMesh:
			(shape as PrimitiveMesh).material = material
		elif shape is ArrayMesh and shape.get_surface_count() > 0:
			shape.surface_set_material(0, material)
		var cells: Dictionary[Vector2i, Array] = {}
		for record: Array in records:
			var frame: Transform3D = record[0]
			if group in ["concrete", "distant"]:
				add_structure_footprint(frame)
			var cell := Vector2i.ZERO
			if records.size() >= 128:
				cell = Vector2i((Vector2(frame.origin.x, frame.origin.z) / BATCH_CELL_SIZE).floor())
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(record)
		var casts_shadow: bool = group in ["concrete", "roof", "canopy"]
		for cell: Vector2i in cells:
			var visible_batch: Array = cells[cell]
			var label: String = group.capitalize()
			if cells.size() > 1:
				label += "_%d_%d" % [cell.x, cell.y]
			var margin: float = 3.2 if group == "canopy" else 0.0
			var instances := make_instances(visible_batch.size(), label, shape, casts_shadow, margin)
			for index: int in range(visible_batch.size()):
				instances.set_instance_transform(index, visible_batch[index][0])
				instances.set_instance_color(index, visible_batch[index][1])
	batches.clear()


func configure_finish(group: String) -> Material:
	match group:
		"road":
			if asphalt == null:
				asphalt = make_city_material(1, ASPHALT)
			return asphalt
		"window", "balcony_glass":
			return make_city_material(2, CONCRETE)
		"canopy":
			if canopy_material == null:
				canopy_material = make_foliage_material()
			return canopy_material
		"signage":
			return make_city_material(4, CONCRETE)
		"lit_window":
			return make_city_lights_material(1.85, false, true)
		"streetlamp_glow":
			return make_city_lights_material(4.2, false, false)
		"traffic_light":
			return make_city_lights_material(3.8, false, false)
		"beacon":
			return make_city_lights_material(4.5, true, false)
		"concrete", "distant", "promenade", "terrain", "seawall", "roof", "awning":
			return make_city_material(0, CONCRETE)
		_:
			return make_instance_material()


func make_city_material(finish: int, texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CITY_SHADER
	material.set_shader_parameter("finish", finish)
	material.set_shader_parameter("albedo_map", texture)
	if finish < 2:
		material.set_shader_parameter("relief_map", ASPHALT_NORMAL if finish == 1 else CONCRETE_NORMAL)
		material.set_shader_parameter("roughness_map", ASPHALT_ROUGHNESS if finish == 1 else CONCRETE_ROUGHNESS)
	return material


func make_foliage_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = FOLIAGE_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("simulation_time", 0.0)
	material.set_shader_parameter("wetness", 0.0)
	material.set_shader_parameter("wind_strength", 0.55)
	material.set_shader_parameter("wind_dir", Vector2(0.0, 1.0))
	material.set_shader_parameter("tsunami_active", 0.0)
	material.set_shader_parameter("wave_advance", -3000.0)
	return material


func make_city_lights_material(boost: float, beacon: bool, interior: bool = false) -> ShaderMaterial:
	if city_lights_shader == null:
		city_lights_shader = Shader.new()
		city_lights_shader.code = CITY_LIGHTS_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = city_lights_shader
	material.set_shader_parameter("emission_boost", boost)
	material.set_shader_parameter("is_beacon", 1.0 if beacon else 0.0)
	material.set_shader_parameter("interior_mapping", 1.0 if interior else 0.0)
	material.set_shader_parameter("tsunami_active", 0.0)
	material.set_shader_parameter("wave_advance", -3000.0)
	material.set_shader_parameter("wave_dir", Vector2(0.0, 1.0))
	city_light_materials.append(material)
	return material


func update_city_surfaces(seconds: float) -> void:
	var active: bool = traffic_state != null and traffic_state.tsunami.active
	var wave_dir := Vector2(0.0, 1.0)
	var wave_advance := -3000.0
	var wind_val: float = traffic_state.wind if traffic_state != null else 0.55
	if active:
		wave_dir = traffic_state.tsunami.direction()
		wave_advance = traffic_state.tsunami.speed * (seconds - traffic_state.tsunami.start_time) \
			- traffic_state.tsunami.start_distance
	if canopy_material != null:
		canopy_material.set_shader_parameter("simulation_time", seconds)
		canopy_material.set_shader_parameter("wetness", rain)
		canopy_material.set_shader_parameter("wind_strength", maxf(0.25, wind_val))
		canopy_material.set_shader_parameter("wind_dir", wave_dir)
		canopy_material.set_shader_parameter("tsunami_active", 1.0 if active else 0.0)
		canopy_material.set_shader_parameter("wave_advance", wave_advance)
	for mat: ShaderMaterial in city_light_materials:
		mat.set_shader_parameter("sim_time", seconds)
		mat.set_shader_parameter("tsunami_active", 1.0 if active else 0.0)
		mat.set_shader_parameter("wave_advance", wave_advance)
		mat.set_shader_parameter("wave_dir", wave_dir)
	if not active or not flood_latched:
		wetness = 0.0
	else:
		var platform_xz := Vector2(ROAD_CENTER, 40.0)
		var height: float = traffic_state.elevation_at(platform_xz, seconds)
		var age_after_arrival: float = maxf(0.0, -traffic_state.tsunami.signed_distance(platform_xz, seconds)
			/ traffic_state.tsunami.speed)
		var residual: float = 1.0 - smoothstep(traffic_state.tsunami.surge_duration + 100.0,
			traffic_state.tsunami.surge_duration + traffic_state.tsunami.recession_duration + 80.0, age_after_arrival)
		wetness = maxf(smoothstep(ROAD_HEIGHT - 0.2, ROAD_HEIGHT + 0.6, height), residual * 0.84)
	var effective_wet: float = maxf(wetness, rain * 0.92)
	if asphalt != null:
		asphalt.set_shader_parameter("wetness", effective_wet)
	if headlight_glow_material != null:
		headlight_glow_material.set_shader_parameter("wet_boost", effective_wet)


func make_instance_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.88
	return material


func make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.22
	return material


func make_instances(count: int, label: String, shape: Mesh = null,
		casts_shadow := false, cull_margin := 0.0) -> MultiMesh:
	var mesh: Mesh = shape
	if mesh == null:
		var box := BoxMesh.new()
		box.material = make_instance_material()
		mesh = box
	elif mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material == null:
		(mesh as PrimitiveMesh).material = make_instance_material()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = count
	var renderer := MultiMeshInstance3D.new()
	renderer.name = label
	renderer.multimesh = instances
	renderer.extra_cull_margin = cull_margin
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(renderer)
	return instances


func build_traffic() -> void:
	var lane_count: int = 6
	var per_lane: int = vehicles_per_lane
	var total: int = lane_count * per_lane
	vehicle_bodies = make_instances(total, "Vehicles")
	vehicle_roofs = make_instances(total, "VehicleCabins")
	var wheel_shape := CylinderMesh.new()
	wheel_shape.top_radius = 0.35
	wheel_shape.bottom_radius = 0.35
	wheel_shape.height = 0.28
	wheel_shape.radial_segments = 10
	wheel_shape.rings = 1
	vehicle_wheels = make_instances(4 * total, "VehicleWheels", wheel_shape)
	for index: int in range(vehicle_wheels.instance_count):
		vehicle_wheels.set_instance_color(index, Color("#343736"))

	var head_mesh := BoxMesh.new()
	head_mesh.material = make_emissive_material(Color("#ffefc8"), 4.4)
	vehicle_headlights = make_instances(2 * total, "VehicleHeadlights", head_mesh)

	var tail_mesh := BoxMesh.new()
	tail_mesh.material = districts.make_vehicle_signal_material(5.6)
	vehicle_taillights = make_instances(2 * total, "VehicleTaillights", tail_mesh)

	var glow_shader := Shader.new()
	glow_shader.code = HEADLIGHT_GLOW_SHADER_CODE
	headlight_glow_material = ShaderMaterial.new()
	headlight_glow_material.shader = glow_shader
	var glow_mesh := PlaneMesh.new()
	glow_mesh.size = Vector2(2.8, 7.2)
	glow_mesh.material = headlight_glow_material
	vehicle_glows = make_instances(total, "VehicleHeadlightGlows", glow_mesh)
	districts.build_traffic_panic(total, glow_shader)

	for lane: int in range(lane_count):
		var side: float = -1.0 if lane < 3 else 1.0
		var x: float = ROAD_CENTER + (2.05 + lane % 3 * 3.35) * side
		for index: int in range(per_lane):
			var speed: float = side * (13.0 + lane % 3 * 2.3 + index * 0.18)
			vehicle_origins.append(Vector4(fposmod(index * CoastalLayout.HIGHWAY_LENGTH / maxf(1.0, per_lane) + lane * 11.0, CoastalLayout.HIGHWAY_LENGTH), x, speed, 4.4 + 3.3 * float((index + lane) % 7 == 0)))
			var slot: int = lane * per_lane + index
			vehicle_bodies.set_instance_color(slot, TRAFFIC_PALETTE[(index * 3 + lane) % TRAFFIC_PALETTE.size()])
			vehicle_roofs.set_instance_color(slot, Color("#4c5558"))
			vehicle_glows.set_instance_color(slot, Color("#ffdf9e"))
	reset_traffic()
	update_traffic(0.0)


func configure_water(state: OceanState) -> void:
	traffic_state = state
	state.event_changed.connect(on_event_changed)


func building_footprints() -> Array[Rect2]:
	return structure_footprints


func add_structure_footprint(frame: Transform3D) -> void:
	var dimensions: Vector3 = frame.basis.get_scale().abs()
	if dimensions.x < 4.0 or dimensions.z < 4.0 or dimensions.y < 5.0:
		return
	var center := Vector2(frame.origin.x, frame.origin.z)
	var extent := Vector2(dimensions.x, dimensions.z)
	structure_footprints.append(Rect2(center - extent * 0.5, extent))


func on_event_changed() -> void:
	if not traffic_state.tsunami.active:
		reset_traffic()
		update_traffic(traffic_state.sim_time)


func reset_traffic() -> void:
	vehicle_stops.resize(vehicle_origins.size())
	vehicle_stops.fill(-1.0)
	vehicle_travel.resize(vehicle_origins.size())
	vehicle_travel.fill(0.0)
	vehicle_removed.resize(vehicle_origins.size())
	vehicle_removed.fill(0)
	visible_vehicle_count = vehicle_origins.size()
	traffic_sample_time = 0.0
	traffic_render_time = -1.0
	flood_latched = false
	if districts != null:
		districts.clear_traffic_panic()


func vehicle_z(config: Vector4, seconds: float) -> float:
	return CoastalLayout.HIGHWAY_START + fposmod(config.x + config.z * seconds, CoastalLayout.HIGHWAY_LENGTH)


func vehicle_z_current(index: int, config: Vector4, seconds: float) -> float:
	if traffic_state == null or not traffic_state.tsunami.active:
		return vehicle_z(config, seconds)
	var base_offset: float = config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index]
	if vehicle_stops[index] < 0.0 and seconds > traffic_sample_time:
		var rem: float = seconds - traffic_sample_time
		var est_z: float = CoastalLayout.HIGHWAY_START + fposmod(base_offset, CoastalLayout.HIGHWAY_LENGTH)
		var panic: float = districts.panic_factor_at(traffic_state, Vector2(config.y, est_z), seconds)
		base_offset += config.z * lerpf(1.0, 0.08, panic * panic) * rem
	return CoastalLayout.HIGHWAY_START + fposmod(base_offset, CoastalLayout.HIGHWAY_LENGTH)


func accumulate_inundation(seconds: float) -> void:
	if traffic_state == null or not traffic_state.tsunami.active:
		return
	if seconds < traffic_sample_time - TRAFFIC_STEP:
		reset_traffic()
	traffic_sample_time = maxf(traffic_sample_time, traffic_state.tsunami.start_time)
	while traffic_sample_time + TRAFFIC_STEP <= seconds and visible_vehicle_count > 0:
		traffic_sample_time += TRAFFIC_STEP
		for index: int in range(vehicle_origins.size()):
			if vehicle_removed[index] != 0:
				continue
			var config: Vector4 = vehicle_origins[index]
			var parked: bool = vehicle_stops[index] >= 0.0
			var base_offset: float = config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index]
			var at_z: float = CoastalLayout.HIGHWAY_START + fposmod(base_offset, CoastalLayout.HIGHWAY_LENGTH)
			if not parked:
				var panic: float = districts.panic_factor_at(traffic_state, Vector2(config.y, at_z), traffic_sample_time)
				vehicle_travel[index] += config.z * lerpf(1.0, 0.08, panic * panic) * TRAFFIC_STEP
				at_z = CoastalLayout.HIGHWAY_START + fposmod(
					config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index],
					CoastalLayout.HIGHWAY_LENGTH)
			var depth: float = traffic_state.elevation_at(Vector2(config.y, at_z), traffic_sample_time) - ROAD_HEIGHT
			if depth > 0.22:
				flood_latched = true
				if not parked:
					vehicle_stops[index] = traffic_sample_time
			if depth > (1.90 if config.w > 5.0 else 1.44):
				vehicle_removed[index] = 1
				visible_vehicle_count -= 1


func update_traffic(seconds: float) -> void:
	if seconds == traffic_render_time:
		return
	accumulate_inundation(seconds)
	traffic_render_time = seconds
	update_city_surfaces(seconds)
	if districts != null:
		districts.update_seabirds(traffic_state, seconds)
		districts.update_flood_debris(traffic_state, seconds)
	if visible_vehicle_count == 0:
		vehicle_bodies.visible_instance_count = 0
		vehicle_roofs.visible_instance_count = 0
		vehicle_wheels.visible_instance_count = 0
		vehicle_headlights.visible_instance_count = 0
		vehicle_taillights.visible_instance_count = 0
		vehicle_glows.visible_instance_count = 0
		if districts != null:
			districts.clear_traffic_panic()
		return
	var slot: int = 0
	for index: int in range(vehicle_origins.size()):
		if vehicle_removed[index] != 0:
			continue
		var config: Vector4 = vehicle_origins[index]
		var stopped: bool = vehicle_stops[index] >= 0.0
		var z: float = vehicle_z_current(index, config, seconds)
		var panic: float = districts.panic_factor_at(traffic_state, Vector2(config.y, z), seconds) if districts != null else 0.0
		var braking: bool = stopped or panic > 0.08
		var dir: float = signf(config.z)
		var van: bool = config.w > 5.0
		var ride_height: float = 0.85 if van else 0.58
		vehicle_bodies.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(1.78, ride_height, config.w)),
			Vector3(config.y, ROAD_HEIGHT + ride_height * 0.54, z)))
		vehicle_bodies.set_instance_color(slot, TRAFFIC_PALETTE[(index * 3 + index / maxi(1, vehicles_per_lane)) % TRAFFIC_PALETTE.size()])
		vehicle_roofs.set_instance_transform(slot, Transform3D(
			Basis.from_scale(Vector3(1.55, 0.46 if van else 0.33, config.w * 0.60)),
			Vector3(config.y, ROAD_HEIGHT + ride_height + 0.14, z + dir * 0.18)))
		for axle: int in range(2):
			for side: int in range(2):
				var wheel_x: float = config.y + (side * 2.0 - 1.0) * 0.81
				var wheel_z: float = z + (axle * 2.0 - 1.0) * config.w * 0.30
				vehicle_wheels.set_instance_transform(slot * 4 + axle * 2 + side, Transform3D(
					Basis(Vector3.FORWARD, PI / 2.0), Vector3(wheel_x, ROAD_HEIGHT + 0.31, wheel_z)))
		# Headlights (front) and taillights/brake lights (rear)
		var front_z: float = z + dir * (config.w * 0.50 + 0.03)
		var rear_z: float = z - dir * (config.w * 0.50 + 0.03)
		var light_y: float = ROAD_HEIGHT + (0.58 if van else 0.44)
		var brake_boost: float = 1.0 if stopped else clampf(panic * 1.4, 0.0, 1.0)
		var tail_col: Color = Color(0.52, 0.07, 0.05).lerp(Color(1.65, 0.16, 0.09), brake_boost)
		var tail_scale := Vector3(0.50 if braking else 0.34, 0.22 if braking else 0.15, 0.12 if braking else 0.08)
		for side: int in range(2):
			var lx: float = config.y + (side * 2.0 - 1.0) * 0.64
			vehicle_headlights.set_instance_transform(slot * 2 + side, Transform3D(
				Basis.from_scale(Vector3(0.32, 0.16, 0.08)),
				Vector3(lx, light_y, front_z)))
			vehicle_headlights.set_instance_color(slot * 2 + side, Color("#ffefc8"))
			vehicle_taillights.set_instance_transform(slot * 2 + side, Transform3D(
				Basis.from_scale(tail_scale),
				Vector3(lx, light_y + 0.04, rear_z)))
			vehicle_taillights.set_instance_color(slot * 2 + side, tail_col)
		if districts != null:
			districts.update_traffic_panic_vehicle(slot, index, config.y, z, dir, config.w,
				light_y, ROAD_HEIGHT, panic, stopped, seconds)
		# Forward headlight road sheen pool
		var glow_basis := Basis(Vector3.UP, 0.0 if dir > 0.0 else PI)
		vehicle_glows.set_instance_transform(slot, Transform3D(
			glow_basis, Vector3(config.y, ROAD_HEIGHT + 0.035, front_z + dir * 3.1)))
		vehicle_glows.set_instance_color(slot, Color("#403424") if stopped else Color("#ffdf9e"))
		slot += 1
	vehicle_bodies.visible_instance_count = slot
	vehicle_roofs.visible_instance_count = slot
	vehicle_wheels.visible_instance_count = 4 * slot
	vehicle_headlights.visible_instance_count = 2 * slot
	vehicle_taillights.visible_instance_count = 2 * slot
	vehicle_glows.visible_instance_count = slot
	if districts != null:
		districts.finalize_traffic_panic(slot, maxf(wetness, rain * 0.92))
