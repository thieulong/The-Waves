extends Node3D

## Exterior visible from the shared apartment. Positions are in world metres.
const ROAD_CENTER := CoastalLayout.HIGHWAY_X
const ROAD_HEIGHT := CoastalLayout.ROAD_HEIGHT
const TRAFFIC_STEP := 0.25
const BATCH_CELL_SIZE := 384.0
const TRAFFIC_PALETTE := [
	Color("#b8c0c4"), Color("#3e4c59"), Color("#c4b9a6"), Color("#8e3430"),
	Color("#4b5a4e"), Color("#2c343c"), Color("#9e8b6a"), Color("#566f80"),
]
const BUS_PALETTE := [Color("#b8332a"), Color("#2d6e52"), Color("#2c5882"), Color("#c48a2b")]
const WARM_WINDOW_PALETTE := [
	Color("#f5ca82"), Color("#e8aa5e"), Color("#dfd2b0"), Color("#f0b86e"),
	Color("#e6e2d0"), Color("#cde0ee"), Color("#f7d996"),
]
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
uniform float daylight_factor = 0.18;
uniform float day_min_emission = 0.05;

varying vec3 world_pos;
varying vec3 world_norm;
varying vec2 room_uv;
varying vec3 room_seed_pos;

float grid_hash(vec2 cell) {
	vec3 p3 = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash31(vec3 p) {
	vec3 p3 = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

	float day_t = clamp(daylight_factor, 0.0, 1.0);
	float night_weight = 1.0 - smoothstep(0.28, 0.72, day_t);
	float deep_night_boost = 1.0 + (1.0 - smoothstep(0.0, 0.16, day_t)) * 0.22;
	float daylight_scale = mix(day_min_emission, deep_night_boost, night_weight);
	float effective_power = power * daylight_scale;

	vec3 lit_rgb = base;
	if (interior_mapping > 0.5 && effective_power > 0.01 && abs(world_norm.y) < 0.5) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, world_pos);
		float im_blend = 1.0 - smoothstep(115.0, 205.0, cam_dist);
		if (im_blend > 0.01) {
			vec3 N = normalize(world_norm);
			vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N));
			vec3 B = vec3(0.0, 1.0, 0.0);
			vec3 ray_world = normalize(world_pos - CAMERA_POSITION_WORLD);
			vec3 rd = vec3(dot(ray_world, T), dot(ray_world, B), max(dot(ray_world, -N), 0.12));

			vec3 q_seed = floor(room_seed_pos * 2.0 + 0.5);
			float s1 = hash31(q_seed * vec3(1.13, 1.71, 2.37) + vec3(17.3, 41.7, 9.1));
			float s2 = hash31(q_seed.yzx * vec3(1.91, 1.29, 2.63) + vec3(53.1, 13.7, 29.3));
			float s3 = hash31(q_seed.zxy * vec3(2.17, 1.57, 1.83) + vec3(7.9, 61.3, 43.1));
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
	vec3 sky_refl = mix(vec3(0.24, 0.31, 0.35), vec3(0.48, 0.60, 0.72), smoothstep(0.20, 0.85, day_t));
	vec3 dark_glass = mix(base * 0.14, sky_refl, 0.12 + facing * (0.35 + 0.22 * day_t));
	float lit_blend = clamp(effective_power, 0.0, 1.0);
	ALBEDO = mix(dark_glass, mix(lit_rgb * 0.85, dark_glass, facing * 0.30), lit_blend);
	EMISSION = lit_rgb * emission_boost * effective_power;
	ROUGHNESS = mix(0.20, 0.42, lit_blend);
	SPECULAR = 0.28;
}
"""

const FOLIAGE_SHADER_CODE := """
shader_type spatial;
render_mode cull_back;

uniform float simulation_time = 0.0;
uniform float wetness = 0.0;
uniform float wind_strength = 0.55;
uniform float gust_turbulence = 0.35;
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
	float turb = gust_turbulence;
	if (tsunami_active > 0.5) {
		float dist_ahead = dot(wind_dir, wp.xz) - wave_advance;
		float squall = 1.0 - smoothstep(-60.0, 480.0, dist_ahead);
		local_wind += squall * 1.9;
		turb += squall * 0.85;
	}
	float phase = wp.x * 0.23 + wp.z * 0.19;
	float gust = sin(phase - simulation_time * (1.35 + local_wind * 1.25));
	float gust_surge = sin(wp.x * 0.07 - wp.z * 0.09 - simulation_time * (0.72 + turb * 0.95));
	float cross_gust = cos(wp.x * 0.31 - wp.z * 0.27 + simulation_time * (0.95 + local_wind * 0.85));
	float flutter = sin(wp.x * 3.7 + wp.y * 4.3 + simulation_time * (3.8 + local_wind * 2.8));
	vec3 tip = VERTEX * vec3(9.5, 11.5, 9.5);
	float lobes = sin(tip.x + cos(tip.z)) * sin(tip.y - tip.z);
	VERTEX *= 1.0 + lobes * 0.16;
	float gust_envelope = 0.45 + 0.55 * gust + gust_surge * 0.38 * turb;
	float bend = (0.045 + crown_height * 0.13) * local_wind;
	VERTEX.x += (wind_dir.x * gust_envelope + cross_gust * (0.32 + 0.22 * turb)) * bend + flutter * (0.014 + 0.010 * turb) * local_wind;
	VERTEX.z += (wind_dir.y * gust_envelope - cross_gust * (0.24 + 0.18 * turb)) * bend + flutter * (0.014 + 0.010 * turb) * local_wind;
	VERTEX.y -= abs(gust_envelope) * 0.028 * local_wind * crown_height;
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
uniform float daylight_factor = 0.18;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.15)) * vec2(2.2, 1.25);
	float d = length(p);
	float core = exp(-d * d * 4.5) * smoothstep(1.0, 0.1, d);
	float beam = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.15, UV.y);
	float night_weight = 1.0 - smoothstep(0.26, 0.68, clamp(daylight_factor, 0.0, 1.0));
	float alpha = core * beam * (0.28 + wet_boost * 0.42) * mix(0.03, 1.0, night_weight);
	ALBEDO = COLOR.rgb * alpha;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
"""

@export_range(0, 12, 1) var vehicles_per_lane: int = 5

var batches: Dictionary[String, Array] = {}
var vehicle_bodies: MultiMesh
var vehicle_roofs: MultiMesh
var vehicle_vans: MultiMesh
var vehicle_van_glass: MultiMesh
var vehicle_buses: MultiMesh
var vehicle_bus_glass: MultiMesh
var vehicle_wheels: MultiMesh
var vehicle_headlights: MultiMesh
var vehicle_taillights: MultiMesh
var vehicle_glows: MultiMesh
var vehicle_origins: Array[Vector4] = []
var vehicle_routes: Array[Dictionary] = []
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
var city_surface_materials: Array[ShaderMaterial] = []
var vehicle_headlight_material: StandardMaterial3D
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
	# Foreground & midground HK/SG glass-and-concrete CBD skyline flanking the highway and avenues.
	# Carefully keeps the coastal tsunami approach corridor and Rooftop north sightline readable.
	# Two iconic mid-rise foreground towers with glowing rooftop helipads visible slightly below our 34m apartment window (Image 1!)
	hk_skyscraper(Vector2(-32, -88), Vector2(18, 20), 7, 0, -0.05, true, "CENTRAL PLAZA")
	hk_skyscraper(Vector2(54, -46), Vector2(19, 21), 8, 1, 0.05, true, "GLOBAL FINANCIAL")
	# East foreground across the highway (x = 46..69, between green x=34 and Financial Blvd x=79)
	hk_skyscraper(Vector2(54, -14), Vector2(18, 20), 22, 0, 0.05, true, "PACIFIC CENTRE")
	hk_skyscraper(Vector2(55, 16), Vector2(17, 18), 9, 1, -0.04, true, "")
	hk_skyscraper(Vector2(56, 48), Vector2(18, 20), 26, 2, 0.07, true, "")
	hk_skyscraper(Vector2(56, -92), Vector2(18, 22), 34, 1, 0.04, false, "HARBOUR TOWER")
	hk_skyscraper(Vector2(55, -138), Vector2(19, 20), 24, 2, -0.08, true, "")
	hk_skyscraper(Vector2(57, -186), Vector2(20, 22), 38, 0, 0.05, false, "VICTORIA GATE")
	hk_skyscraper(Vector2(56, -238), Vector2(18, 20), 30, 1, -0.05, true, "")
	hk_skyscraper(Vector2(58, -296), Vector2(20, 22), 42, 2, 0.06, false, "")
	hk_skyscraper(Vector2(56, 86), Vector2(17, 19), 20, 1, -0.05, false, "")
	hk_skyscraper(Vector2(57, 126), Vector2(18, 20), 24, 0, 0.04, false, "")

	# East second tier (x = 95..112, east of Financial Blvd x=79; stays west of rooftop sightline x=113..141)
	hk_skyscraper(Vector2(98, -8), Vector2(19, 20), 32, 2, -0.06, true, "OCEAN EXCHANGE")
	hk_skyscraper(Vector2(99, 28), Vector2(18, 19), 24, 0, 0.05, false, "")
	hk_skyscraper(Vector2(97, -48), Vector2(20, 22), 40, 1, 0.08, false, "")
	hk_skyscraper(Vector2(100, -96), Vector2(19, 21), 36, 0, -0.05, true, "")
	hk_skyscraper(Vector2(98, -148), Vector2(20, 22), 46, 2, 0.06, false, "")
	hk_skyscraper(Vector2(101, -206), Vector2(19, 20), 34, 1, -0.07, false, "")
	hk_skyscraper(Vector2(99, -268), Vector2(21, 22), 48, 0, 0.04, false, "")
	hk_skyscraper(Vector2(100, -326), Vector2(18, 20), 38, 2, -0.05, false, "")

	# Far-east high-rise backdrop (x = 178..240, east of Kowloon East Arterial x=159)
	hk_skyscraper(Vector2(184, -36), Vector2(22, 24), 44, 0, 0.09, false, "")
	hk_skyscraper(Vector2(188, -104), Vector2(20, 22), 52, 2, -0.07, false, "")
	hk_skyscraper(Vector2(182, -176), Vector2(22, 22), 40, 1, 0.06, false, "")
	hk_skyscraper(Vector2(190, -248), Vector2(22, 24), 56, 0, -0.08, false, "")
	hk_skyscraper(Vector2(186, -314), Vector2(20, 22), 44, 2, 0.05, false, "")
	hk_skyscraper(Vector2(228, -72), Vector2(24, 24), 48, 1, -0.10, false, "")
	hk_skyscraper(Vector2(232, -162), Vector2(22, 24), 54, 0, 0.08, false, "")
	hk_skyscraper(Vector2(226, -264), Vector2(24, 22), 46, 2, -0.06, false, "")

	# West CBD skyline flanking West Central Ave (x=-54) and West Harbour Arterial (x=-113)
	# Creates the dramatic Image 1 canyon framing both sides of the coastward view!
	hk_skyscraper(Vector2(-76, -18), Vector2(19, 20), 26, 1, -0.06, true, "WEST HARBOUR")
	hk_skyscraper(Vector2(-78, 24), Vector2(18, 20), 22, 0, 0.05, false, "")
	hk_skyscraper(Vector2(-76, -62), Vector2(20, 22), 36, 2, 0.07, true, "MARINA TOWER")
	hk_skyscraper(Vector2(-79, -112), Vector2(19, 21), 42, 0, -0.05, false, "")
	hk_skyscraper(Vector2(-75, -164), Vector2(20, 22), 32, 1, 0.08, true, "")
	hk_skyscraper(Vector2(-78, -218), Vector2(21, 22), 48, 2, -0.06, false, "")
	hk_skyscraper(Vector2(-76, -276), Vector2(19, 21), 38, 0, 0.04, false, "")
	hk_skyscraper(Vector2(-79, -328), Vector2(20, 22), 44, 1, -0.07, false, "")
	hk_skyscraper(Vector2(-136, -34), Vector2(21, 22), 40, 2, 0.08, false, "")
	hk_skyscraper(Vector2(-140, -96), Vector2(22, 24), 52, 0, -0.09, false, "")
	hk_skyscraper(Vector2(-135, -168), Vector2(20, 22), 44, 1, 0.06, false, "")
	hk_skyscraper(Vector2(-142, -242), Vector2(22, 24), 56, 2, -0.05, false, "")
	hk_skyscraper(Vector2(-138, -312), Vector2(21, 22), 46, 0, 0.07, false, "")
	hk_skyscraper(Vector2(-186, -124), Vector2(22, 24), 48, 1, -0.11, false, "")
	hk_skyscraper(Vector2(-190, -220), Vector2(24, 24), 54, 0, 0.09, false, "")


static func _mix32(x: int) -> int:
	var h: int = x & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	h = (h ^ (h >> 16)) & 0xffffffff
	return h


func building_seed_from_site(site: Vector2) -> int:
	var ix: int = int(roundf(site.x * 10.0))
	var iy: int = int(roundf(site.y * 10.0))
	return _mix32(ix * 73856093 ^ _mix32(iy * 19349663))


func window_hash_f(col: int, row: int, face: int, building_seed: int, channel: int = 0) -> float:
	var h: int = _mix32(col + _mix32(row + _mix32(face + _mix32(building_seed + channel * 97))))
	return float(h & 0x00ffffff) / 16777216.0


func pick_lit_window_color(col: int, row: int, face: int, building_seed: int, is_office_tower: bool = false) -> Color:
	# Natural color temperature distribution: warm tungsten 2700K, soft neutral 3800K, occasional cool office 5500K.
	var temp_r: float = window_hash_f(col, row, face, building_seed, 1)
	var shade_r: float = window_hash_f(col, row, face, building_seed, 2)
	var bright_r: float = window_hash_f(col, row, face, building_seed, 3)
	var base_col: Color
	if is_office_tower:
		if temp_r < 0.48:
			base_col = Color("#f6ba6a").lerp(Color("#f8d492"), shade_r) # 2700K warm tungsten
		elif temp_r < 0.82:
			base_col = Color("#efe0be").lerp(Color("#e8e4d4"), shade_r) # 3800K soft neutral
		else:
			base_col = Color("#c4dff6").lerp(Color("#dceeff"), shade_r) # 5500K cool office
	else:
		if temp_r < 0.62:
			base_col = Color("#f2b462").lerp(Color("#f8d38e"), shade_r) # 2700K warm tungsten
		elif temp_r < 0.90:
			base_col = Color("#eee0be").lerp(Color("#e6e2d0"), shade_r) # 3800K soft neutral
		else:
			base_col = Color("#c8dff2").lerp(Color("#d8ecfa"), shade_r) # 5500K cool office/TV
	var lum: float = lerpf(0.80, 1.08, bright_r)
	return Color(clampf(base_col.r * lum, 0.0, 1.0), clampf(base_col.g * lum, 0.0, 1.0), clampf(base_col.b * lum, 0.0, 1.0), 1.0)


func pick_unlit_window_color(col: int, row: int, face: int, building_seed: int, dark_a: Color, dark_b: Color) -> Color:
	return dark_a.lerp(dark_b, window_hash_f(col, row, face, building_seed, 4))


func cube_local(origin: Vector3, rot: Basis, group: String, local_pos: Vector3,
		size: Vector3, color: Color, extra_rot: Basis = Basis.IDENTITY) -> void:
	cube(group, origin + rot * local_pos, size, color, rot * extra_rot)


func hk_skyscraper(site: Vector2, size: Vector2, floors: int, style: int, yaw: float = 0.0,
		has_helipad: bool = false, crown_name: String = "") -> void:
	var rot := Basis(Vector3.UP, yaw)
	var base: float = CoastalLayout.GROUND_Y
	var origin := Vector3(site.x, base, site.y)
	var floor_h: float = 3.28
	var total_h: float = float(floors) * floor_h
	var podium_h: float = minf(11.5, total_h * 0.22)
	var setback_y: float = total_h * (0.68 if style == 0 else (0.76 if style == 1 else 0.62))
	var upper_h: float = maxf(6.0, total_h - setback_y)

	var body_tones := [Color("#42505c"), Color("#5a6368"), Color("#394854")]
	var trim_tones := [Color("#98a4ac"), Color("#b8b4a8"), Color("#7c8c96")]
	var crown_colors := [Color("#ffe3a8"), Color("#d6ecff"), Color("#ffcf82")]
	var body_col: Color = body_tones[style % 3]
	var trim_col: Color = trim_tones[style % 3]
	var crown_col: Color = crown_colors[style % 3]

	# Wide architectural podium with warm lit street-level lobby
	cube_local(origin, rot, "concrete", Vector3(0.0, podium_h * 0.5, 0.0),
		Vector3(size.x + 2.8, podium_h, size.y + 2.8), trim_col.darkened(0.22))
	for face_idx: int in range(4):
		var f_rot := Basis(Vector3.UP, face_idx * PI * 0.5)
		var f_dist: float = (size.x if face_idx % 2 == 1 else size.y) * 0.5 + 1.44
		var f_span: float = (size.y if face_idx % 2 == 1 else size.x) + 1.2
		cube_local(origin, rot * f_rot, "lit_window", Vector3(0.0, podium_h * 0.42, f_dist),
			Vector3(f_span * 0.84, podium_h * 0.62, 0.12), Color("#f4c982"))

	# Lower shaft + stepped upper setback shaft
	cube_local(origin, rot, "concrete", Vector3(0.0, setback_y * 0.5, 0.0),
		Vector3(size.x, setback_y, size.y), body_col)
	var up_x: float = size.x * (0.80 if style != 2 else 0.72)
	var up_y: float = size.y * (0.82 if style != 1 else 0.74)
	var up_off := Vector3(size.x * 0.06 if style == 0 else 0.0, setback_y + upper_h * 0.5,
		-size.y * 0.05 if style == 2 else 0.0)
	cube_local(origin, rot, "concrete", up_off, Vector3(up_x, upper_h, up_y), body_col.lightened(0.06))

	# Vertical structural fins / corner curtain-wall mullions
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			cube_local(origin, rot, "concrete", Vector3(sx * size.x * 0.5, setback_y * 0.5, sz * size.y * 0.5),
				Vector3(0.65, setback_y, 0.65), trim_col)
			cube_local(origin, rot, "concrete", Vector3(up_off.x + sx * up_x * 0.5, setback_y + upper_h * 0.5, up_off.z + sz * up_y * 0.5),
				Vector3(0.52, upper_h, 0.52), trim_col.lightened(0.08))

	# Illuminated curtain-wall window bands on all 4 sides (dense HK/SG glitter + 3D interior mapping)
	# Uses uncorrelated 32-bit bit-mixed hashing per (col, row, face, building_seed) for zero zig-zag/diagonal striping.
	var seed_base: int = building_seed_from_site(site)
	var tower_occupancy: float = lerpf(0.36, 0.50, window_hash_f(0, 0, 9, seed_base, 0))
	var step_floors: int = 1 if floors <= 28 else 2
	for f: int in range(3, floors, step_floors):
		var y: float = float(f) * floor_h
		var is_upper: bool = y >= setback_y - 0.5
		var cur_x: float = up_x if is_upper else size.x
		var cur_y: float = up_y if is_upper else size.y
		var cx: float = up_off.x if is_upper else 0.0
		var cz: float = up_off.z if is_upper else 0.0
		var win_h: float = 2.15 if step_floors == 1 else 3.85
		var floor_bias: float = (window_hash_f(0, f, 7, seed_base, 0) - 0.5) * 0.14

		# Horizontal spandrel ledge every 4 floors
		if f % 4 == 0:
			cube_local(origin, rot, "concrete", Vector3(cx, y - floor_h * 0.45, cz),
				Vector3(cur_x + 0.36, 0.28, cur_y + 0.36), trim_col.darkened(0.10))

		# X-facing facades (-X and +X)
		var bays_z: int = maxi(3, int(cur_y / 3.8))
		for side: float in [-1.0, 1.0]:
			var face_id: int = 0 if side < 0.0 else 1
			var wx: float = cx + side * (cur_x * 0.5 + 0.05)
			for b: int in range(bays_z):
				var wz: float = cz + (float(b) - (bays_z - 1) * 0.5) * (cur_y * 0.86 / float(bays_z))
				var is_lit: bool = window_hash_f(b, f, face_id, seed_base, 0) < clampf(tower_occupancy + floor_bias, 0.18, 0.68)
				var w_col: Color = pick_lit_window_color(b, f, face_id, seed_base, true) if is_lit \
					else pick_unlit_window_color(b, f, face_id, seed_base, Color("#2d3e48"), Color("#4c6470"))
				cube_local(origin, rot, "lit_window" if is_lit else "window",
					Vector3(wx, y, wz), Vector3(0.10, win_h, cur_y * 0.72 / float(bays_z)), w_col)

		# Z-facing facades (-Z and +Z)
		var bays_x: int = maxi(3, int(cur_x / 3.8))
		for side: float in [-1.0, 1.0]:
			var face_id: int = 2 if side < 0.0 else 3
			var wz: float = cz + side * (cur_y * 0.5 + 0.05)
			for b: int in range(bays_x):
				var wx: float = cx + (float(b) - (bays_x - 1) * 0.5) * (cur_x * 0.86 / float(bays_x))
				var is_lit: bool = window_hash_f(b, f, face_id, seed_base, 0) < clampf(tower_occupancy - 0.02 + floor_bias, 0.18, 0.68)
				var w_col: Color = pick_lit_window_color(b, f, face_id, seed_base, true) if is_lit \
					else pick_unlit_window_color(b, f, face_id, seed_base, Color("#2c3c46"), Color("#506874"))
				cube_local(origin, rot, "lit_window" if is_lit else "window",
					Vector3(wx, y, wz), Vector3(cur_x * 0.72 / float(bays_x), win_h, 0.10), w_col)

	# Crown parapet + glowing architectural crown accent strips (participates in power outage!)
	var roof_center := Vector3(up_off.x, total_h, up_off.z)
	cube_local(origin, rot, "concrete", roof_center + Vector3(0.0, 0.5, 0.0),
		Vector3(up_x + 0.55, 1.0, up_y + 0.55), trim_col.darkened(0.08))
	for s: float in [-1.0, 1.0]:
		cube_local(origin, rot, "crown_glow", roof_center + Vector3(0.0, 0.96, s * (up_y * 0.5 + 0.28)),
			Vector3(up_x + 0.58, 0.34, 0.18), crown_col)
		cube_local(origin, rot, "crown_glow", roof_center + Vector3(s * (up_x * 0.5 + 0.28), 0.96, 0.0),
			Vector3(0.18, 0.34, up_y + 0.58), crown_col)

	# Glowing rooftop helipad OR sculpted spire/mechanical crown
	if has_helipad:
		rooftop_helipad(origin, rot, roof_center + Vector3(0.0, 1.05, 0.0), minf(up_x, up_y) * 0.40)
	else:
		# Stepped mechanical penthouse + twin spire/antenna with red aviation beacon
		var pent_h: float = 3.8 + float(style) * 1.4
		cube_local(origin, rot, "concrete", roof_center + Vector3(0.0, pent_h * 0.5 + 0.8, 0.0),
			Vector3(up_x * 0.56, pent_h, up_y * 0.56), trim_col.darkened(0.16))
		if style == 2:
			# Architectural angled crown fin
			cube_local(origin, rot, "concrete", roof_center + Vector3(0.0, pent_h + 4.2, 0.0),
				Vector3(up_x * 0.48, 8.2, 1.2), trim_col, Basis(Vector3.RIGHT, 0.18))
		var spire_h: float = 12.0 if floors >= 36 else 7.5
		var spire_base: float = total_h + pent_h + 0.8
		cube_local(origin, rot, "rail", Vector3(up_off.x, spire_base + spire_h * 0.5, up_off.z),
			Vector3(0.28, spire_h, 0.28), Color("#8c969c"))
		cube_local(origin, rot, "beacon", Vector3(up_off.x, spire_base + spire_h + 0.35, up_off.z),
			Vector3(0.46, 0.46, 0.46), Color("#ff3426"))

	# Illuminated crown corporate nameplate facing the apartment (-X or +Z)
	if not crown_name.is_empty():
		var label := Label3D.new()
		var face_offset := Vector3(-up_x * 0.5 - 0.42, total_h - 1.9, 0.0) if site.x > 0.0 else Vector3(up_x * 0.5 + 0.42, total_h - 1.9, 0.0)
		label.position = origin + rot * (Vector3(up_off.x, 0.0, up_off.z) + face_offset)
		label.rotation.y = yaw + (-PI * 0.5 if site.x > 0.0 else PI * 0.5)
		label.text = crown_name
		label.font_size = 44
		label.pixel_size = 0.042
		label.modulate = Color("#fff4dc")
		label.outline_size = 4
		label.outline_modulate = Color("#1e262c")
		label.shaded = false
		add_child(label)


func rooftop_helipad(origin: Vector3, rot: Basis, center: Vector3, radius: float) -> void:
	var r: float = clampf(radius, 4.2, 7.4)
	# Dark elevated landing pad deck
	cube_local(origin, rot, "dark", center + Vector3(0.0, 0.16, 0.0),
		Vector3(r * 2.1, 0.32, r * 2.1), Color("#262d32"))
	# Octagonal glowing yellow-gold perimeter ring
	var ring_col := Color("#ffd966")
	for seg: int in range(8):
		var ang: float = float(seg) * TAU / 8.0
		var pos := center + Vector3(cos(ang) * r * 0.82, 0.35, sin(ang) * r * 0.82)
		cube_local(origin, rot, "helipad_glow", pos,
			Vector3(0.32, 0.08, r * 0.66), ring_col, Basis(Vector3.UP, -ang))
	# Glowing center "H"
	var h_col := Color("#fff0b5")
	cube_local(origin, rot, "helipad_glow", center + Vector3(-r * 0.24, 0.36, 0.0),
		Vector3(0.34, 0.08, r * 0.72), h_col)
	cube_local(origin, rot, "helipad_glow", center + Vector3(r * 0.24, 0.36, 0.0),
		Vector3(0.34, 0.08, r * 0.72), h_col)
	cube_local(origin, rot, "helipad_glow", center + Vector3(0.0, 0.36, 0.0),
		Vector3(r * 0.52, 0.08, 0.34), h_col)
	# 4 corner green perimeter deck lights
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			cube_local(origin, rot, "helipad_glow", center + Vector3(sx * r * 0.96, 0.42, sz * r * 0.96),
				Vector3(0.28, 0.22, 0.28), Color("#62f09c"))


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
	var tower_seed: int = building_seed_from_site(site) ^ _mix32(kind + 19)
	for bay: int in range(5):
		var gz: float = site.y + (bay - 2) * size.y / 5.25
		var shop_lit: bool = window_hash_f(bay, 0, 0, tower_seed, 0) < 0.55
		cube("lit_window" if shop_lit else "window",
			Vector3(front - 0.62, base + 1.25, gz), Vector3(0.08, 2.15, size.y / 6.3),
			pick_lit_window_color(bay, 0, 0, tower_seed, false) if shop_lit else Color("#3c4b4c"))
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
			var is_lit: bool = window_hash_f(bay, floor_index, 0, tower_seed, 0) < 0.22
			if is_lit:
				var warm: Color = pick_lit_window_color(bay, floor_index, 0, tower_seed, false)
				cube("lit_window", Vector3(front + 0.285, y + 1.46, z), Vector3(0.08, 2.18, bay_w), warm)
			else:
				var window_color: Color = pick_unlit_window_color(bay, floor_index, 0, tower_seed, Color("#4d6062"), Color("#82918e"))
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
				var face_id: int = 1 if side < 0.0 else 2
				var x: float = site.x + (bay - 1.5) * size.x / 4.6
				var side_lit: bool = window_hash_f(bay, floor_index, face_id, tower_seed, 0) < 0.14
				if side_lit:
					cube("lit_window", Vector3(x, y + 1.55, sz), Vector3(size.x / 6.5, 1.90, 0.095),
						pick_lit_window_color(bay, floor_index, face_id, tower_seed, false))
				else:
					cube("window", Vector3(x, y + 1.55, sz),
						Vector3(size.x / 6.5, 1.90, 0.095), pick_unlit_window_color(bay, floor_index, face_id, tower_seed, Color("#566c6d"), Color("#788d8e")))
				cube("rail", Vector3(x, y + 1.55, sz + side * 0.065), Vector3(0.05, 1.92, 0.05), trim)
				if (bay + floor_index) % 6 == 0:
					cube("fixture", Vector3(x + 0.42, y + 0.42, sz + side * 0.22),
						Vector3(0.56, 0.34, 0.38), light.darkened(0.15))
		# Rear (+X) facade windows so towers viewed from the rooftop also show full architectural depth
		var rear_x: float = site.x + size.x * 0.5 + 0.04
		for bay: int in range(4):
			var rz: float = site.y + (bay - 1.5) * size.y / 4.8
			var rear_lit: bool = window_hash_f(bay, floor_index, 3, tower_seed, 0) < 0.14
			if rear_lit:
				cube("lit_window", Vector3(rear_x, y + 1.52, rz), Vector3(0.08, 1.88, size.y / 6.8),
					pick_lit_window_color(bay, floor_index, 3, tower_seed, false))
			else:
				cube("window", Vector3(rear_x, y + 1.52, rz), Vector3(0.08, 1.88, size.y / 6.8),
					pick_unlit_window_color(bay, floor_index, 3, tower_seed, Color("#546869"), Color("#748889")))
			cube("rail", Vector3(rear_x + 0.05, y + 1.52, rz), Vector3(0.05, 1.90, 0.05), trim)


func tree_at(root_position: Vector3, size: float) -> void:
	var s: float = size * 1.24
	var phase: float = fposmod(root_position.x * 0.177 + root_position.z * 0.241, TAU)
	var species: int = int(absf(root_position.x * 13.7 + root_position.z * 7.3)) % 4
	var rotate := Basis(Vector3.UP, phase)
	var slender: float = 0.86 + 0.32 * absf(sin(phase * 2.1))
	var rise: float = 0.88 + 0.30 * absf(cos(phase * 1.6))
	var bark := Color("#544535").lerp(Color("#6b5c47"), fposmod(phase * 0.37, 1.0))

	if species == 2 and s < 2.0:
		# Tall coastal royal / coconut palm with curved ringed trunk + 8 radiating arching fronds
		var lean := Vector3(cos(phase) * 0.42, 0.0, sin(phase) * 0.42) * s
		var mid: Vector3 = root_position + Vector3.UP * s * 2.20 * rise + lean * 0.45
		var top: Vector3 = root_position + Vector3.UP * s * 4.30 * rise + lean
		var d1: Vector3 = mid - root_position
		var d2: Vector3 = top - mid
		cube("branches", (root_position + mid) * 0.5, Vector3(0.28, d1.length(), 0.28) * s,
			bark, Basis(Quaternion(Vector3.UP, d1.normalized())))
		cube("branches", (mid + top) * 0.5, Vector3(0.20, d2.length(), 0.20) * s,
			bark.lightened(0.06), Basis(Quaternion(Vector3.UP, d2.normalized())))
		for frond: int in range(8):
			var ang: float = phase + frond * TAU / 8.0
			var dir := Vector3(cos(ang), 0.16 - float(frond % 2) * 0.18, sin(ang))
			var f_pos: Vector3 = top + dir * s * 1.35
			var f_rot := Basis(Vector3.UP, -ang) * Basis(Vector3.FORWARD, 0.32)
			var f_col: Color = Color("#2e4f2c").lerp(Color("#668548"), float(frond % 3) * 0.36)
			cube("canopy", f_pos, Vector3(2.25, 0.68, 1.25) * s, f_col, f_rot)
		cube("canopy", top + Vector3.UP * s * 0.42, Vector3(1.65, 0.95, 1.65) * s, Color("#4c6f3e"), rotate)
		return

	# Main tapered trunk (wider flared base for mature banyans)
	var trunk_h: float = (2.85 if species == 0 else (3.35 if species == 1 else 2.45)) * rise
	var trunk_w: float = (0.44 if species == 0 else 0.34) * s
	cube("branches", root_position + Vector3.UP * trunk_h * 0.5 * s,
		Vector3(trunk_w, trunk_h * s, trunk_w), bark)

	# Rich multi-layered lush leaf crowns
	var lumps: Array[Vector3]
	if species == 0:
		# Broad mature Banyan / Rain Tree umbrella crown
		lumps = [
			Vector3(-1.65, 2.95, -0.35), Vector3(1.55, 3.10, 0.50),
			Vector3(0.22, 3.05, -1.55), Vector3(-0.40, 3.15, 1.48),
			Vector3(-1.30, 3.85, 0.88), Vector3(1.25, 3.90, -0.92),
			Vector3(-0.85, 4.15, -0.78), Vector3(0.95, 4.05, 0.72),
			Vector3(0.06, 4.55, 0.10), Vector3(-0.35, 3.55, -0.15),
		]
	elif species == 1:
		# Tall lush tropical boulevard tree
		lumps = [
			Vector3(-1.12, 3.20, -0.22), Vector3(1.05, 3.55, 0.48),
			Vector3(0.28, 3.40, -1.04), Vector3(-0.56, 3.95, 0.95),
			Vector3(0.88, 4.15, -0.55), Vector3(-0.22, 4.85, 0.18),
			Vector3(0.48, 4.50, 0.58), Vector3(-0.85, 4.30, -0.52),
		]
	else:
		# Dense multi-stem tropical fig with full lower & upper foliage
		lumps = [
			Vector3(-1.25, 2.45, 0.42), Vector3(1.20, 2.55, -0.38),
			Vector3(0.15, 2.65, 1.18), Vector3(-0.28, 2.60, -1.15),
			Vector3(-0.88, 3.45, -0.52), Vector3(0.92, 3.55, 0.60),
			Vector3(0.0, 4.05, 0.05),
		]

	for index: int in range(lumps.size()):
		var local_lump: Vector3 = lumps[index]
		var offset: Vector3 = rotate * (local_lump * Vector3(slender, rise, slender)) * s
		var height_norm: float = clampf((local_lump.y - 2.4) / 2.4, 0.0, 1.0)
		var spread: float = (1.26 if species == 0 else 1.06) * (0.76 + (index % 3) * 0.14)
		var shape := Vector3(2.20 * slender * spread, 1.32 * rise * (0.80 + height_norm * 0.24), 2.05 * slender * spread) * s
		var shade_green := Color("#233b24")
		var sun_green := Color("#5f8246") if species == 0 else (Color("#4f7842") if species == 1 else Color("#68884c"))
		var tint: float = clampf(height_norm * 0.72 + fposmod(index * 0.23 + phase * 0.14, 0.28), 0.0, 1.0)
		var cluster_rot := rotate * Basis(Vector3.UP, index * 1.17)
		cube("canopy", root_position + offset, shape, shade_green.lerp(sun_green, tint), cluster_rot)
		# Spreading forked branches connecting trunk to foliage tiers
		if index < 5 and s > 0.90:
			var start: Vector3 = root_position + Vector3.UP * s * (1.65 + 0.18 * index) * rise
			var tip: Vector3 = root_position + offset * Vector3(0.84, 0.90, 0.84)
			var delta: Vector3 = tip - start
			if delta.length_squared() > 0.04:
				var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
				var width: float = s * (0.17 - index * 0.015)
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

	var block_seed: int = building_seed_from_site(site)
	var bays: int = maxi(1, int(width / 2.60))
	for floor_index: int in range(floors):
		var y: float = base + floor_index * 3.12
		# Horizontal floor / sun-shading eyebrow ledge
		cube("concrete", Vector3(x - 0.12, y + 0.66, site.y), Vector3(0.50, 0.17, width), paint.darkened(0.14))
		for bay: int in range(bays):
			var z: float = site.y + (bay - (bays - 1) * 0.5) * 2.48
			var is_ground_shop: bool = floor_index == 0 and floors >= 3
			var is_lit: bool = window_hash_f(bay, floor_index, 0, block_seed, 0) < (0.52 if is_ground_shop else 0.16)
			if is_lit:
				var warm: Color = pick_lit_window_color(bay, floor_index, 0, block_seed, false)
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
				var end_face: int = 1 if end_side < 0.0 else 2
				var end_z: float = site.y + end_side * (width * 0.5 + 0.041)
				var end_lit: bool = window_hash_f(bay, floor_index, end_face, block_seed, 0) < 0.14
				if end_lit:
					cube("lit_window", Vector3(end_x, y + 1.82, end_z),
						Vector3(1.08, 1.32, 0.09), pick_lit_window_color(bay, floor_index, end_face, block_seed, false))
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
			var back_lit: bool = window_hash_f(bay, floor_index, 3, block_seed, 0) < 0.14
			if back_lit:
				cube("lit_window", Vector3(back_x, y + 1.84, z), Vector3(0.070, 1.38, 1.72),
					pick_lit_window_color(bay, floor_index, 3, block_seed, false))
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
		var rings: int = 2
		var segs: int = 5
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
		var casts_shadow: bool = group in ["concrete", "roof"]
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
			return make_city_lights_material(2.05, false, true, 0.04)
		"streetlamp_glow":
			return make_city_lights_material(4.2, false, false, 0.02)
		"helipad_glow":
			return make_city_lights_material(3.6, false, false, 0.14)
		"crown_glow":
			return make_city_lights_material(3.1, false, false, 0.08)
		"traffic_light":
			return make_city_lights_material(3.8, false, false, 0.45)
		"beacon":
			return make_city_lights_material(4.5, true, false, 0.55)
		"concrete", "distant", "promenade", "terrain", "seawall", "roof", "awning", "tarp", "corrugated":
			return make_city_material(0, CONCRETE)
		_:
			return make_instance_material()


func make_city_material(finish: int, texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CITY_SHADER
	material.set_shader_parameter("finish", finish)
	material.set_shader_parameter("albedo_map", texture)
	material.set_shader_parameter("daylight_factor", 0.18)
	material.set_shader_parameter("wind_strength", 0.55)
	if finish < 2:
		material.set_shader_parameter("relief_map", ASPHALT_NORMAL if finish == 1 else CONCRETE_NORMAL)
		material.set_shader_parameter("roughness_map", ASPHALT_ROUGHNESS if finish == 1 else CONCRETE_ROUGHNESS)
	if finish >= 2:
		city_surface_materials.append(material)
	return material


func make_foliage_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = FOLIAGE_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("simulation_time", 0.0)
	material.set_shader_parameter("wetness", 0.0)
	material.set_shader_parameter("wind_strength", 0.55)
	material.set_shader_parameter("gust_turbulence", 0.35)
	material.set_shader_parameter("wind_dir", Vector2(0.0, 1.0))
	material.set_shader_parameter("tsunami_active", 0.0)
	material.set_shader_parameter("wave_advance", -3000.0)
	return material


func make_city_lights_material(boost: float, beacon: bool, interior: bool = false, day_min: float = 0.05) -> ShaderMaterial:
	if city_lights_shader == null:
		city_lights_shader = Shader.new()
		city_lights_shader.code = CITY_LIGHTS_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = city_lights_shader
	material.set_shader_parameter("emission_boost", boost)
	material.set_shader_parameter("is_beacon", 1.0 if beacon else 0.0)
	material.set_shader_parameter("interior_mapping", 1.0 if interior else 0.0)
	material.set_shader_parameter("daylight_factor", 0.18)
	material.set_shader_parameter("day_min_emission", day_min)
	material.set_shader_parameter("tsunami_active", 0.0)
	material.set_shader_parameter("wave_advance", -3000.0)
	material.set_shader_parameter("wave_dir", Vector2(0.0, 1.0))
	city_light_materials.append(material)
	return material


func _read_daylight_factor() -> float:
	if traffic_state == null:
		return 0.18
	var val: Variant = traffic_state.get("daylight_factor")
	return clampf(float(val), 0.0, 1.0) if val != null else 0.18


func update_city_surfaces(seconds: float) -> void:
	var active: bool = traffic_state != null and traffic_state.tsunami.active
	var wave_dir := Vector2(0.0, 1.0)
	var wave_advance := -3000.0
	var daylight: float = _read_daylight_factor()
	var wind_params: Vector2 = districts.effective_wind_params(traffic_state, seconds) if districts != null \
		else Vector2(traffic_state.wind if traffic_state != null else 0.55, 0.35)
	var wind_val: float = wind_params.x
	var gust_turb: float = wind_params.y
	if active:
		wave_dir = traffic_state.tsunami.direction()
		wave_advance = traffic_state.tsunami.speed * (seconds - traffic_state.tsunami.start_time) \
			- traffic_state.tsunami.start_distance
	if canopy_material != null:
		canopy_material.set_shader_parameter("simulation_time", seconds)
		canopy_material.set_shader_parameter("wetness", rain)
		canopy_material.set_shader_parameter("wind_strength", maxf(0.14, wind_val))
		canopy_material.set_shader_parameter("gust_turbulence", gust_turb)
		canopy_material.set_shader_parameter("wind_dir", wave_dir)
		canopy_material.set_shader_parameter("tsunami_active", 1.0 if active else 0.0)
		canopy_material.set_shader_parameter("wave_advance", wave_advance)
	for mat: ShaderMaterial in city_light_materials:
		mat.set_shader_parameter("sim_time", seconds)
		mat.set_shader_parameter("daylight_factor", daylight)
		mat.set_shader_parameter("tsunami_active", 1.0 if active else 0.0)
		mat.set_shader_parameter("wave_advance", wave_advance)
		mat.set_shader_parameter("wave_dir", wave_dir)
	for mat: ShaderMaterial in city_surface_materials:
		mat.set_shader_parameter("daylight_factor", daylight)
		mat.set_shader_parameter("wind_strength", maxf(0.14, wind_val))
	if vehicle_headlight_material != null:
		var night_w: float = 1.0 - smoothstep(0.26, 0.68, daylight)
		vehicle_headlight_material.emission_energy_multiplier = lerpf(0.35, 4.4, night_w)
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
		headlight_glow_material.set_shader_parameter("daylight_factor", daylight)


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
	if label.begins_with("Fixture"):
		renderer.visibility_range_end = 360.0
	elif label.begins_with("Rail"):
		renderer.visibility_range_end = 420.0
	elif label.begins_with("Trim"):
		renderer.visibility_range_end = 460.0
	add_child(renderer)
	return instances


func _add_prism_box(st: SurfaceTool, center: Vector3, size: Vector3, top_inset_x: float = 0.0,
		front_inset_z: float = 0.0, rear_inset_z: float = 0.0) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var thx: float = maxf(0.05, hx - top_inset_x)
	var b0 := center + Vector3(-hx, -hy, -hz)
	var b1 := center + Vector3(hx, -hy, -hz)
	var b2 := center + Vector3(hx, -hy, hz)
	var b3 := center + Vector3(-hx, -hy, hz)
	var t0 := center + Vector3(-thx, hy, -hz + rear_inset_z)
	var t1 := center + Vector3(thx, hy, -hz + rear_inset_z)
	var t2 := center + Vector3(thx, hy, hz - front_inset_z)
	var t3 := center + Vector3(-thx, hy, hz - front_inset_z)
	var quads := [
		[t0, t1, t2, t3], # top
		[b3, b2, b1, b0], # bottom
		[b3, t3, t2, b2], # front (+Z)
		[b1, t1, t0, b0], # rear (-Z)
		[b0, t0, t3, b3], # left (-X)
		[b2, t2, t1, b1], # right (+X)
	]
	for q: Array in quads:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var c: Vector3 = q[2]
		var d: Vector3 = q[3]
		var n: Vector3 = (b - a).cross(c - a).normalized()
		if n.length_squared() < 0.01:
			n = Vector3.UP
		for v: Vector3 in [a, b, c, a, c, d]:
			st.set_normal(n)
			st.add_vertex(v)


func make_vehicle_paint_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = 0.35
	mat.roughness = 0.28
	return mat


func make_vehicle_glass_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = 0.18
	mat.roughness = 0.14
	return mat


func make_sedan_body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lower sculpted chassis with tapered front hood & rear deck
	_add_prism_box(st, Vector3(0.0, 0.50, 0.0), Vector3(1.82, 0.56, 4.46), 0.06, 0.16, 0.10)
	# Front & rear bumpers
	_add_prism_box(st, Vector3(0.0, 0.34, 2.22), Vector3(1.76, 0.24, 0.16), 0.04, 0.04, 0.0)
	_add_prism_box(st, Vector3(0.0, 0.36, -2.22), Vector3(1.78, 0.26, 0.16), 0.04, 0.0, 0.04)
	# Roof cap over greenhouse
	_add_prism_box(st, Vector3(0.0, 1.24, -0.14), Vector3(1.42, 0.10, 1.88), 0.06, 0.08, 0.08)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_paint_material())
	return mesh


func make_sedan_glass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sloped windshield, side windows & rear window greenhouse
	_add_prism_box(st, Vector3(0.0, 1.00, -0.14), Vector3(1.58, 0.46, 2.48), 0.12, 0.46, 0.42)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_glass_material())
	return mesh


func make_van_body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lower van / SUV body
	_add_prism_box(st, Vector3(0.0, 0.62, 0.0), Vector3(1.98, 0.76, 5.20), 0.05, 0.18, 0.06)
	# Upper cargo / roof shell
	_add_prism_box(st, Vector3(0.0, 1.66, -0.26), Vector3(1.80, 0.16, 3.68), 0.08, 0.10, 0.06)
	# Bumpers
	_add_prism_box(st, Vector3(0.0, 0.36, 2.58), Vector3(1.92, 0.28, 0.18), 0.04, 0.04, 0.0)
	_add_prism_box(st, Vector3(0.0, 0.38, -2.58), Vector3(1.92, 0.28, 0.16), 0.04, 0.0, 0.04)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_paint_material())
	return mesh


func make_van_glass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tall sloped windshield & wraparound cabin windows
	_add_prism_box(st, Vector3(0.0, 1.30, -0.18), Vector3(1.86, 0.62, 4.18), 0.09, 0.48, 0.16)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_glass_material())
	return mesh


func make_bus_body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lower bus skirt & chassis
	_add_prism_box(st, Vector3(0.0, 0.72, 0.0), Vector3(2.38, 0.92, 9.40), 0.03, 0.08, 0.04)
	# Mid belt rail between lower & upper decks (HK/SG double-decker silhouette)
	_add_prism_box(st, Vector3(0.0, 1.96, 0.0), Vector3(2.36, 0.34, 9.28), 0.02, 0.06, 0.04)
	# Roof deck & rooftop AC pod
	_add_prism_box(st, Vector3(0.0, 3.16, 0.0), Vector3(2.30, 0.22, 9.10), 0.08, 0.12, 0.08)
	_add_prism_box(st, Vector3(0.0, 3.42, -0.45), Vector3(1.62, 0.30, 3.80), 0.10, 0.18, 0.18)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_paint_material())
	return mesh


func make_bus_glass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lower deck panoramic glass
	_add_prism_box(st, Vector3(0.0, 1.48, 0.02), Vector3(2.30, 0.68, 9.18), 0.02, 0.08, 0.04)
	# Upper deck panoramic glass
	_add_prism_box(st, Vector3(0.0, 2.58, 0.02), Vector3(2.26, 0.92, 9.02), 0.04, 0.12, 0.05)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, make_vehicle_glass_material())
	return mesh


func _append_arterial_lane(axis: int, lane_coord: float, start_pos: float, span: float,
		road_y: float, speed: float, count: int, seed_offset: int, force_sedan_first_two: bool = false) -> void:
	for i: int in range(count):
		var offset: float = fposmod(float(i) * span / maxf(1.0, float(count)) + float(seed_offset) * 11.0, span)
		var kind: int = 0
		if not (force_sedan_first_two and i < 2):
			var roll: int = (i * 5 + seed_offset * 3) % 10
			if roll == 0:
				kind = 2 # City bus
			elif roll <= 3:
				kind = 1 # Van / SUV
			else:
				kind = 0 # Sedan
		var length: float = 9.4 if kind == 2 else (5.2 if kind == 1 else 4.46)
		var width: float = 2.38 if kind == 2 else (1.98 if kind == 1 else 1.82)
		var col: Color = BUS_PALETTE[(i + seed_offset) % BUS_PALETTE.size()] if kind == 2 \
			else TRAFFIC_PALETTE[(i * 3 + seed_offset) % TRAFFIC_PALETTE.size()]
		vehicle_origins.append(Vector4(offset, lane_coord, speed, length))
		vehicle_routes.append({
			"axis": axis,
			"lane_coord": lane_coord,
			"start_pos": start_pos,
			"span": span,
			"road_y": road_y,
			"speed": speed,
			"kind": kind,
			"length": length,
			"width": width,
			"color": col,
		})


func build_traffic() -> void:
	vehicle_origins.clear()
	vehicle_routes.clear()

	# 1. Primary 6-lane elevated coastal highway (indices 0..29; index 1 is guaranteed Sedan on HIGHWAY_X)
	var per_lane: int = vehicles_per_lane
	for lane: int in range(6):
		var side: float = -1.0 if lane < 3 else 1.0
		var x: float = ROAD_CENTER + (2.05 + float(lane % 3) * 3.35) * side
		var speed: float = side * (13.0 + float(lane % 3) * 2.3)
		_append_arterial_lane(0, x, CoastalLayout.HIGHWAY_START, CoastalLayout.HIGHWAY_LENGTH,
			ROAD_HEIGHT, speed, per_lane, lane, lane == 0)

	# 2. All major N-S connected arterial avenues (live traffic on every avenue!)
	var ns_arterials := [
		[-54.0, -830.0, 1290.0, 6],
		[-113.0, -830.0, 1290.0, 5],
		[79.0, -830.0, 1290.0, 6],
		[159.0, -830.0, 1290.0, 5],
	]
	for a_idx: int in range(ns_arterials.size()):
		var spec: Array = ns_arterials[a_idx]
		var ax: float = spec[0]
		var z0: float = spec[1]
		var span: float = spec[2]
		var cnt: int = spec[3]
		for dir_i: int in range(2):
			var side: float = -1.0 if dir_i == 0 else 1.0
			_append_arterial_lane(0, ax + side * 2.45, z0, span, CoastalLayout.STREET_Y,
				side * (10.5 + float(a_idx % 2) * 1.6), cnt, 10 + a_idx * 4 + dir_i)

	# 3. All major E-W connected arterial boulevards & river bridge!
	var ew_arterials := [
		[-370.0, -232.0, 580.0, 6],   # Midtown Ring Blvd
		[-515.0, -432.0, 780.0, 5],   # Lower River Bridge Arterial (traffic crossing the curved river!)
		[-842.0, -232.0, 580.0, 4],   # Waterfront Corniche
	]
	for e_idx: int in range(ew_arterials.size()):
		var spec: Array = ew_arterials[e_idx]
		var az: float = spec[0]
		var x0: float = spec[1]
		var span: float = spec[2]
		var cnt: int = spec[3]
		for dir_i: int in range(2):
			var side: float = -1.0 if dir_i == 0 else 1.0
			_append_arterial_lane(1, az + side * 2.45, x0, span, CoastalLayout.STREET_Y,
				side * (10.2 + float(e_idx % 2) * 1.4), cnt, 40 + e_idx * 4 + dir_i)

	var total: int = vehicle_origins.size()
	var sedan_count: int = 0
	var van_count: int = 0
	var bus_count: int = 0
	for route: Dictionary in vehicle_routes:
		match int(route.kind):
			0: sedan_count += 1
			1: van_count += 1
			2: bus_count += 1

	vehicle_bodies = make_instances(maxi(1, sedan_count), "Vehicles", make_sedan_body_mesh())
	vehicle_roofs = make_instances(maxi(1, sedan_count), "VehicleCabins", make_sedan_glass_mesh())
	vehicle_vans = make_instances(maxi(1, van_count), "VehicleVans", make_van_body_mesh())
	vehicle_van_glass = make_instances(maxi(1, van_count), "VehicleVanGlass", make_van_glass_mesh())
	vehicle_buses = make_instances(maxi(1, bus_count), "VehicleBuses", make_bus_body_mesh())
	vehicle_bus_glass = make_instances(maxi(1, bus_count), "VehicleBusGlass", make_bus_glass_mesh())

	var wheel_shape := CylinderMesh.new()
	wheel_shape.top_radius = 0.36
	wheel_shape.bottom_radius = 0.36
	wheel_shape.height = 0.28
	wheel_shape.radial_segments = 10
	wheel_shape.rings = 1
	vehicle_wheels = make_instances(4 * total, "VehicleWheels", wheel_shape)
	for index: int in range(vehicle_wheels.instance_count):
		vehicle_wheels.set_instance_color(index, Color("#2a2d2e"))

	var head_mesh := BoxMesh.new()
	vehicle_headlight_material = make_emissive_material(Color("#ffefc8"), 4.4)
	head_mesh.material = vehicle_headlight_material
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


func vehicle_coord_current(index: int, config: Vector4, route: Dictionary, seconds: float) -> float:
	var start_pos: float = route.start_pos
	var span: float = route.span
	if traffic_state == null or not traffic_state.tsunami.active:
		return start_pos + fposmod(config.x + config.z * seconds, span)
	var base_offset: float = config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index]
	if vehicle_stops[index] < 0.0 and seconds > traffic_sample_time:
		var rem: float = seconds - traffic_sample_time
		var est_coord: float = start_pos + fposmod(base_offset, span)
		var est_xz := Vector2(route.lane_coord, est_coord) if int(route.axis) == 0 else Vector2(est_coord, route.lane_coord)
		var panic: float = districts.panic_factor_at(traffic_state, est_xz, seconds)
		base_offset += config.z * lerpf(1.0, 0.08, panic * panic) * rem
	return start_pos + fposmod(base_offset, span)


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
			var route: Dictionary = vehicle_routes[index]
			var start_pos: float = route.start_pos
			var span: float = route.span
			var axis: int = route.axis
			var lane_coord: float = route.lane_coord
			var road_y: float = route.road_y
			var parked: bool = vehicle_stops[index] >= 0.0
			var base_offset: float = config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index]
			var coord: float = start_pos + fposmod(base_offset, span)
			var at_xz := Vector2(lane_coord, coord) if axis == 0 else Vector2(coord, lane_coord)
			if not parked:
				var panic: float = districts.panic_factor_at(traffic_state, at_xz, traffic_sample_time)
				vehicle_travel[index] += config.z * lerpf(1.0, 0.08, panic * panic) * TRAFFIC_STEP
				coord = start_pos + fposmod(
					config.x + config.z * traffic_state.tsunami.start_time + vehicle_travel[index],
					span)
				at_xz = Vector2(lane_coord, coord) if axis == 0 else Vector2(coord, lane_coord)
			var depth: float = traffic_state.elevation_at(at_xz, traffic_sample_time) - road_y
			if depth > 0.22:
				flood_latched = true
				if not parked:
					vehicle_stops[index] = traffic_sample_time
			var kind: int = route.kind
			var submerge_depth: float = 2.25 if kind == 2 else (1.90 if kind == 1 else 1.44)
			if depth > submerge_depth:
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
		vehicle_vans.visible_instance_count = 0
		vehicle_van_glass.visible_instance_count = 0
		vehicle_buses.visible_instance_count = 0
		vehicle_bus_glass.visible_instance_count = 0
		vehicle_wheels.visible_instance_count = 0
		vehicle_headlights.visible_instance_count = 0
		vehicle_taillights.visible_instance_count = 0
		vehicle_glows.visible_instance_count = 0
		if districts != null:
			districts.clear_traffic_panic()
		return
	var slot: int = 0
	var sedan_slot: int = 0
	var van_slot: int = 0
	var bus_slot: int = 0
	for index: int in range(vehicle_origins.size()):
		if vehicle_removed[index] != 0:
			continue
		var config: Vector4 = vehicle_origins[index]
		var route: Dictionary = vehicle_routes[index]
		var axis: int = route.axis
		var lane_coord: float = route.lane_coord
		var road_y: float = route.road_y
		var kind: int = route.kind
		var v_len: float = route.length
		var v_wid: float = route.width
		var paint: Color = route.color
		var stopped: bool = vehicle_stops[index] >= 0.0
		var coord: float = vehicle_coord_current(index, config, route, seconds)
		var pos_xz := Vector2(lane_coord, coord) if axis == 0 else Vector2(coord, lane_coord)
		var dir: float = signf(config.z)
		var forward_xz := Vector2(0.0, dir) if axis == 0 else Vector2(dir, 0.0)
		var right_xz := Vector2(forward_xz.y, -forward_xz.x)
		var yaw: float = atan2(forward_xz.x, forward_xz.y)
		var rot := Basis(Vector3.UP, yaw)
		var panic: float = districts.panic_factor_at(traffic_state, pos_xz, seconds) if districts != null else 0.0
		var braking: bool = stopped or panic > 0.08

		var base_pos := Vector3(pos_xz.x, road_y, pos_xz.y)
		var glass_col := Color("#232d34") if kind != 2 else Color("#28363e")
		if kind == 0:
			vehicle_bodies.set_instance_transform(sedan_slot, Transform3D(rot, base_pos))
			vehicle_bodies.set_instance_color(sedan_slot, paint)
			vehicle_roofs.set_instance_transform(sedan_slot, Transform3D(rot, base_pos))
			vehicle_roofs.set_instance_color(sedan_slot, glass_col)
			sedan_slot += 1
		elif kind == 1:
			vehicle_vans.set_instance_transform(van_slot, Transform3D(rot, base_pos))
			vehicle_vans.set_instance_color(van_slot, paint)
			vehicle_van_glass.set_instance_transform(van_slot, Transform3D(rot, base_pos))
			vehicle_van_glass.set_instance_color(van_slot, glass_col)
			van_slot += 1
		else:
			vehicle_buses.set_instance_transform(bus_slot, Transform3D(rot, base_pos))
			vehicle_buses.set_instance_color(bus_slot, paint)
			vehicle_bus_glass.set_instance_transform(bus_slot, Transform3D(rot, base_pos))
			vehicle_bus_glass.set_instance_color(bus_slot, glass_col)
			bus_slot += 1

		var wheel_basis := rot * Basis(Vector3.FORWARD, PI * 0.5)
		var wheel_lat: float = v_wid * 0.45
		var wheel_long: float = v_len * 0.30
		for axle: int in range(2):
			for side: int in range(2):
				var w_xz: Vector2 = pos_xz + right_xz * ((side * 2.0 - 1.0) * wheel_lat) + forward_xz * ((axle * 2.0 - 1.0) * wheel_long)
				vehicle_wheels.set_instance_transform(slot * 4 + axle * 2 + side, Transform3D(
					wheel_basis, Vector3(w_xz.x, road_y + 0.35, w_xz.y)))

		# Headlights (front) and taillights/brake lights (rear)
		var front_xz: Vector2 = pos_xz + forward_xz * (v_len * 0.50 + 0.04)
		var rear_xz: Vector2 = pos_xz - forward_xz * (v_len * 0.50 + 0.04)
		var light_y: float = road_y + (0.72 if kind == 2 else (0.58 if kind == 1 else 0.46))
		var light_lat: float = v_wid * 0.36
		var brake_boost: float = 1.0 if stopped else clampf(panic * 1.4, 0.0, 1.0)
		var tail_col: Color = Color(0.52, 0.07, 0.05).lerp(Color(1.65, 0.16, 0.09), brake_boost)
		var tail_scale := Vector3(0.50 if braking else 0.34, 0.22 if braking else 0.15, 0.12 if braking else 0.08)
		for side: int in range(2):
			var lat_off: Vector2 = right_xz * ((side * 2.0 - 1.0) * light_lat)
			var h_xz: Vector2 = front_xz + lat_off
			var t_xz: Vector2 = rear_xz + lat_off
			vehicle_headlights.set_instance_transform(slot * 2 + side, Transform3D(
				rot.scaled_local(Vector3(0.34, 0.16, 0.08)),
				Vector3(h_xz.x, light_y, h_xz.y)))
			vehicle_headlights.set_instance_color(slot * 2 + side, Color("#ffefc8"))
			vehicle_taillights.set_instance_transform(slot * 2 + side, Transform3D(
				rot.scaled_local(tail_scale),
				Vector3(t_xz.x, light_y + 0.04, t_xz.y)))
			vehicle_taillights.set_instance_color(slot * 2 + side, tail_col)

		if districts != null:
			districts.update_traffic_panic_vehicle_oriented(slot, index, pos_xz, forward_xz, right_xz, yaw,
				v_len, v_wid, light_y, road_y, panic, stopped, seconds)

		# Forward headlight road sheen pool
		var glow_xz: Vector2 = front_xz + forward_xz * 3.2
		vehicle_glows.set_instance_transform(slot, Transform3D(
			rot, Vector3(glow_xz.x, road_y + 0.035, glow_xz.y)))
		vehicle_glows.set_instance_color(slot, Color("#403424") if stopped else Color("#ffdf9e"))
		slot += 1

	vehicle_bodies.visible_instance_count = sedan_slot
	vehicle_roofs.visible_instance_count = sedan_slot
	vehicle_vans.visible_instance_count = van_slot
	vehicle_van_glass.visible_instance_count = van_slot
	vehicle_buses.visible_instance_count = bus_slot
	vehicle_bus_glass.visible_instance_count = bus_slot
	vehicle_wheels.visible_instance_count = 4 * slot
	vehicle_headlights.visible_instance_count = 2 * slot
	vehicle_taillights.visible_instance_count = 2 * slot
	vehicle_glows.visible_instance_count = slot
	if districts != null:
		districts.finalize_traffic_panic(slot, maxf(wetness, rain * 0.92), _read_daylight_factor())
