shader_type spatial;

#include "res://dreams/the_waves/shaders/surface_normals.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int finish;
uniform float wetness = 0.0;
uniform float simulation_time = 0.0;
varying vec3 world_point;
varying vec3 world_normal;

float block_hash(vec2 point) {
	vec3 key = fract(vec3(point.xyx) * 0.1031);
	key += dot(key, key.yzx + 33.33);
	return fract((key.x + key.y) * key.z);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (finish == 3) {
		float gust = sin(world_point.x * 0.31 + world_point.z * 0.17 + simulation_time * 1.12);
		vec3 tip = VERTEX * vec3(12.0, 15.0, 12.0);
		float lobes = sin(tip.x + cos(tip.z)) * sin(tip.y - tip.z);
		VERTEX *= 1.0 + lobes * 0.23;
		VERTEX.x += gust * (0.022 + VERTEX.y * 0.035);
		VERTEX.z += gust * 0.022;
	}
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.18));
	vec3 normal_axis = abs(world_normal);
	vec3 color = base;
	float surface_roughness = 0.87;
	if (finish == 0) {
		vec2 uv = world_point.xz;
		if (normal_axis.y < 0.8) {
			uv = normal_axis.x > normal_axis.z ? world_point.zy : world_point.xy;
		}
		vec2 map_uv = uv * vec2(0.56, 0.86);
		vec3 mineral = texture(albedo_map, map_uv).rgb;
		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, texture(relief_map, map_uv).rgb, 0.32);
		surface_roughness = mix(0.88, texture(roughness_map, map_uv).r, 0.34);
		float mineral_value = dot(mineral, vec3(0.30, 0.59, 0.11));
		vec2 area = uv * vec2(0.18, 0.10);
		vec2 block = floor(area);
		vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(area));
		float dirt = mix(mix(block_hash(block), block_hash(block + vec2(1, 0)), blend.x),
			mix(block_hash(block + vec2(0, 1)), block_hash(block + vec2(1, 1)), blend.x), blend.y);
		float wall_dirt = 1.0 - smoothstep(0.37, 0.84, dirt);
		float streak = sin(uv.x * 3.3 + wall_dirt * 2.4) * 0.014;
		color *= 0.88 + 0.27 * mineral_value - 0.043 * wall_dirt + streak;
		AO = 0.97 - wall_dirt * 0.08;
	} else if (finish == 1) {
		vec2 uv = world_point.xz;
		vec2 map_uv = uv * 0.28;
		vec3 paving = texture(albedo_map, map_uv).rgb;
		NORMAL = projected_normal(NORMAL, VERTEX, map_uv, texture(relief_map, map_uv).rgb, mix(0.55, 0.20, wetness));
		float grain = dot(paving, vec3(0.30, 0.59, 0.11));
		float patch = smoothstep(0.26, 0.82, (sin(uv.x * 0.42 + uv.y * 0.19)
			* cos(uv.y * 0.43 - uv.x * 0.15)) * 0.5 + 0.5);
		float puddle = smoothstep(0.69, 0.96, patch) * smoothstep(0.17, 0.46, wetness);
		color *= (0.65 + grain * 1.8) * (1.0 - (0.18 + patch * 0.38) * wetness);
		float dry_roughness = mix(0.77, texture(roughness_map, map_uv).r, 0.57);
		surface_roughness = mix(mix(dry_roughness, 0.51, wetness), 0.19, puddle * 0.72);
	} else if (finish == 2) {
		float facing = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
		vec3 grey_sky = vec3(0.37, 0.46, 0.49);
		color = mix(base * 0.72, grey_sky, 0.08 + facing * 0.43);
		surface_roughness = 0.34;
		METALLIC = 0.027;
		// A few warm bays supply simple interior light, aligned with the artistry.
		EMISSION = base * smoothstep(0.025, 0.15, base.r - base.b) * 0.52;
	} else if (finish == 3) {
		float crown = sin(world_point.x * 17.3 + sin(world_point.z * 11.0))
			* sin(world_point.y * 20.6 + world_point.z * 17.3);
		float distance_fade = 1.0 - smoothstep(0.35, 1.5, length(fwidth(world_point * 16.0)));
		color *= 0.74 + crown * distance_fade * 0.26 + normal_axis.y * 0.27;
		AO = 0.67 + normal_axis.y * 0.31;
		surface_roughness = mix(0.92, 0.64, wetness);
	} else if (finish == 4) {
		EMISSION = base * 0.43;
		surface_roughness = 0.57;
	}
	ALBEDO = color;
	ROUGHNESS = surface_roughness;
	SPECULAR = finish == 2 ? 0.14 : 0.25;
}
