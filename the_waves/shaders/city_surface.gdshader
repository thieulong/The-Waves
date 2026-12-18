shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_detail_road = false;

uniform int finish;
uniform float uv_scale = 0.28;
uniform float albedo_blend = 0.52;
uniform float normal_strength = 0.65;
uniform float metalness = 0.0;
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
	float surface_roughness = 0.85;
	float surface_specular = finish == 2 ? 0.18 : 0.26;
	float wet = clamp(wetness, 0.0, 1.0);

	if (finish == 0) {
		vec2 uv = world_point.xz;
		bool is_wall = normal_axis.y < 0.8;
		if (is_wall) {
			uv = normal_axis.x > normal_axis.z ? world_point.zy : world_point.xy;
		}
		vec2 map_uv = uv * uv_scale;
		vec3 tex_alb = texture(albedo_map, map_uv).rgb;
		vec3 tex_nor = texture(relief_map, map_uv).rgb;
		float tex_rgh = texture(roughness_map, map_uv).r;
		float tex_ao = texture(ao_map, map_uv).r;

		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, tex_nor, normal_strength);
		surface_roughness = mix(0.84, tex_rgh, 0.72);
		float tex_luma = max(dot(tex_alb, vec3(0.30, 0.59, 0.11)), 0.08);
		// Blend rich 2K PBR albedo color & contrast with the authored per-building palette tint.
		vec3 tinted_pbr = base * (tex_alb / clamp(tex_luma, 0.22, 0.85));
		vec3 modulated = mix(base * (0.62 + 0.76 * tex_luma), tinted_pbr, albedo_blend);

		float grime = city_fbm(uv * vec2(0.14, 0.09));
		float wall_dirt = 1.0 - smoothstep(0.34, 0.80, grime);
		// Rain-streaked vertical concrete/plaster staining on facades and damp runoff darkening.
		float rain_streak = 0.0;
		if (is_wall) {
			float vertical_drip = city_fbm(vec2(uv.x * 1.45, uv.y * 0.12 + grime * 0.8));
			float fine_drip = city_noise(vec2(uv.x * 4.8 + vertical_drip * 1.2, uv.y * 0.24));
			float ledge_band = smoothstep(0.55, 0.95, fract(uv.y * 0.333));
			rain_streak = smoothstep(0.46, 0.84, vertical_drip * 0.65 + fine_drip * 0.35)
				* (0.55 + 0.45 * ledge_band);
			surface_roughness = mix(surface_roughness, 0.48, rain_streak * 0.45);
		} else {
			// Damp darkening & specular sheen on horizontal sidewalks, roofs, and promenades.
			surface_roughness = mix(surface_roughness, 0.34, wet * 0.65);
			surface_specular = mix(surface_specular, 0.44, wet * 0.55);
		}
		float wet_dark = mix(1.0, 0.76, wet * (is_wall ? 0.42 : 0.72));
		color = modulated * (1.0 - 0.09 * wall_dirt - 0.14 * rain_streak) * wet_dark;
		AO = clamp(mix(1.0, tex_ao, 0.78) * (0.98 - wall_dirt * 0.10 - rain_streak * 0.09), 0.48, 1.0);
		METALLIC = metalness;
	} else if (finish == 1) {
		vec2 uv = world_point.xz;
		vec2 map_uv = uv * uv_scale;
		vec3 paving = texture(albedo_map, map_uv).rgb;
		vec3 road_nor = texture(relief_map, map_uv).rgb;
		float road_rgh = texture(roughness_map, map_uv).r;
		float road_ao = texture(ao_map, map_uv).r;

		// Blend cracked/worn road_damaged 2K PBR detail organically across weathered urban arterials.
		if (use_detail_road) {
			vec2 det_uv = uv * (uv_scale * 0.72);
			float patch_mask = smoothstep(0.38, 0.72, city_fbm(uv * 0.045 + vec2(3.1, 7.7)));
			vec3 det_alb = texture(detail_albedo_map, det_uv).rgb;
			vec3 det_nor = texture(detail_relief_map, det_uv).rgb;
			paving = mix(paving, det_alb, patch_mask * 0.42);
			road_nor = normalize(mix(road_nor, det_nor, patch_mask * 0.48));
		}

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
		float n_str = mix(normal_strength, 0.24, wet) * (1.0 - curb_pool * 0.78);
		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, road_nor, n_str);
		float grain = dot(paving, vec3(0.30, 0.59, 0.11));
		float wet_darken = 1.0 - wet * (0.28 + broad_wet * 0.22 + curb_pool * 0.24);
		color = mix(base * (0.58 + grain * 1.65), paving * base * 2.4, 0.42) * wet_darken;
		AO = clamp(mix(1.0, road_ao, 0.65), 0.55, 1.0);
		float dry_roughness = mix(0.76, road_rgh, 0.68);
		float damp_roughness = mix(dry_roughness, 0.42, wet);
		damp_roughness = mix(damp_roughness, 0.25, tire_sheen * 0.58);
		surface_roughness = mix(damp_roughness, 0.09, curb_pool * 0.88);
		surface_specular = mix(0.26, 0.60, max(curb_pool, tire_sheen * 0.5) * wet);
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
