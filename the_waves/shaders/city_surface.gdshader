shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int finish;
uniform float wetness = 0.0;
uniform float simulation_time = 0.0;
uniform float daylight_factor = 0.18;
uniform float wind_strength = 0.55;
varying vec3 world_point;
varying vec3 world_normal;

float block_hash(vec2 point) {
	vec3 key = fract(vec3(point.xyx) * 0.1031);
	key += dot(key, key.yzx + 33.33);
	return fract((key.x + key.y) * key.z);
}

float city_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(
		mix(block_hash(cell), block_hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(block_hash(cell + vec2(0.0, 1.0)), block_hash(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

float city_fbm(vec2 point) {
	float value = 0.0;
	float weight = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		value += city_noise(point) * weight;
		point = rot * point * 2.04 + vec2(7.3, 13.7);
		weight *= 0.5;
	}
	return value;
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (finish == 3) {
		float w = max(wind_strength, 0.15);
		float gust = sin(world_point.x * 0.31 + world_point.z * 0.17 + simulation_time * (0.95 + w * 0.65));
		vec3 tip = VERTEX * vec3(12.0, 15.0, 12.0);
		float lobes = sin(tip.x + cos(tip.z)) * sin(tip.y - tip.z);
		VERTEX *= 1.0 + lobes * 0.23;
		VERTEX.x += gust * (0.022 + VERTEX.y * 0.035) * (0.65 + w * 0.85);
		VERTEX.z += gust * 0.022 * (0.65 + w * 0.85);
	}
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.18));
	vec3 normal_axis = abs(world_normal);
	vec3 color = base;
	float surface_roughness = 0.87;
	float surface_specular = finish == 2 ? 0.18 : 0.25;
	if (finish == 0) {
		vec2 uv = world_point.xz;
		bool is_wall = normal_axis.y < 0.8;
		if (is_wall) {
			uv = normal_axis.x > normal_axis.z ? world_point.zy : world_point.xy;
		}
		vec2 map_uv = uv * vec2(0.56, 0.86);
		vec3 mineral = texture(albedo_map, map_uv).rgb;
		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, texture(relief_map, map_uv).rgb, 0.34);
		surface_roughness = mix(0.88, texture(roughness_map, map_uv).r, 0.36);
		float mineral_value = dot(mineral, vec3(0.30, 0.59, 0.11));
		float grime = city_fbm(uv * vec2(0.14, 0.09));
		float wall_dirt = 1.0 - smoothstep(0.34, 0.80, grime);
		// Rain-streaked vertical concrete staining on facades and damp runoff darkening.
		float rain_streak = 0.0;
		if (is_wall) {
			float vertical_drip = city_fbm(vec2(uv.x * 1.45, uv.y * 0.12 + grime * 0.8));
			float fine_drip = city_noise(vec2(uv.x * 4.8 + vertical_drip * 1.2, uv.y * 0.24));
			float ledge_band = smoothstep(0.55, 0.95, fract(uv.y * 0.333));
			rain_streak = smoothstep(0.46, 0.84, vertical_drip * 0.65 + fine_drip * 0.35)
				* (0.55 + 0.45 * ledge_band);
			surface_roughness = mix(surface_roughness, 0.54, rain_streak * 0.45);
		}
		color *= 0.87 + 0.26 * mineral_value - 0.055 * wall_dirt - 0.11 * rain_streak;
		AO = clamp(0.97 - wall_dirt * 0.09 - rain_streak * 0.08, 0.65, 1.0);
	} else if (finish == 1) {
		vec2 uv = world_point.xz;
		vec2 map_uv = uv * 0.28;
		vec3 paving = texture(albedo_map, map_uv).rgb;
		float wet = clamp(wetness, 0.0, 1.0);
		// Organic domain-warped wet streaks and irregular drainage patches (no circular sin*cos spots).
		vec2 warp = vec2(city_noise(uv * 0.065 + vec2(4.2, 1.9)), city_noise(uv * 0.065 + vec2(17.1, 9.3))) - 0.5;
		vec2 organic_uv = uv + warp * 9.5;
		float broad_wet = city_fbm(organic_uv * 0.085);
		float streak_ns = city_fbm(vec2(organic_uv.x * 0.28, organic_uv.y * 0.045));
		float streak_ew = city_fbm(vec2(organic_uv.x * 0.045, organic_uv.y * 0.28));
		// Directional tire-track sheen along highway and side-street axes, broken up by organic noise.
		float track_ns = smoothstep(0.58, 0.88, abs(sin(uv.x * 1.15 + warp.x * 0.9))) * (0.45 + 0.55 * streak_ns);
		float track_ew = smoothstep(0.58, 0.88, abs(sin(uv.y * 1.15 + warp.y * 0.9))) * (0.45 + 0.55 * streak_ew);
		float tire_sheen = max(track_ns, track_ew) * smoothstep(0.28, 0.78, broad_wet) * wet;
		// Curb-side and low-spot organic pooling: darker, low-roughness wet film that reflects sky naturally.
		float pool_field = broad_wet * 0.58 + max(streak_ns, streak_ew) * 0.42;
		float curb_pool = smoothstep(0.56, 0.80, pool_field) * smoothstep(0.14, 0.55, wet);
		// Flatten asphalt normal smoothly in standing water puddles.
		float normal_strength = mix(0.55, 0.22, wet) * (1.0 - curb_pool * 0.78);
		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, texture(relief_map, map_uv).rgb, normal_strength);
		float grain = dot(paving, vec3(0.30, 0.59, 0.11));
		float wet_darken = 1.0 - wet * (0.28 + broad_wet * 0.22 + curb_pool * 0.24);
		color *= (0.68 + grain * 1.55) * wet_darken;
		float dry_roughness = mix(0.78, texture(roughness_map, map_uv).r, 0.55);
		float damp_roughness = mix(dry_roughness, 0.44, wet);
		damp_roughness = mix(damp_roughness, 0.26, tire_sheen * 0.58);
		surface_roughness = mix(damp_roughness, 0.10, curb_pool * 0.88);
		surface_specular = mix(0.25, 0.58, max(curb_pool, tire_sheen * 0.5) * wet);
	} else if (finish == 2) {
		float facing = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.6);
		float day_t = clamp(daylight_factor, 0.0, 1.0);
		float night_weight = 1.0 - smoothstep(0.28, 0.72, day_t);
		vec3 stormy_sky = mix(vec3(0.17, 0.23, 0.29), vec3(0.46, 0.58, 0.70), smoothstep(0.20, 0.85, day_t));
		color = mix(base * mix(0.62, 0.84, day_t), stormy_sky, 0.12 + facing * (0.48 + 0.14 * day_t));
		surface_roughness = 0.22;
		METALLIC = 0.04;
		// Richer warm tungsten/amber interior window glow at dusk/night, dimming naturally in bright midday sun.
		float warmth = smoothstep(0.020, 0.14, base.r - base.b);
		vec3 warm_tint = mix(base, vec3(1.0, 0.72, 0.36), 0.35);
		EMISSION = warm_tint * warmth * 1.18 * mix(0.04, 1.0, night_weight);
	} else if (finish == 3) {
		float crown = sin(world_point.x * 17.3 + sin(world_point.z * 11.0))
			* sin(world_point.y * 20.6 + world_point.z * 17.3);
		float distance_fade = 1.0 - smoothstep(0.35, 1.5, length(fwidth(world_point * 16.0)));
		color *= 0.72 + crown * distance_fade * 0.26 + normal_axis.y * 0.24;
		AO = 0.65 + normal_axis.y * 0.31;
		surface_roughness = mix(0.92, 0.58, wetness);
	} else if (finish == 4) {
		float night_weight = 1.0 - smoothstep(0.28, 0.72, clamp(daylight_factor, 0.0, 1.0));
		EMISSION = base * 0.68 * mix(0.12, 1.15, night_weight);
		surface_roughness = 0.52;
	}
	ALBEDO = color;
	ROUGHNESS = surface_roughness;
	SPECULAR = surface_specular;
}
