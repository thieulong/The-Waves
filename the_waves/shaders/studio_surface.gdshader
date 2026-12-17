shader_type spatial;
render_mode cull_disabled;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform int detail_kind = 0;
uniform sampler2D surface_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_point;
varying vec3 local_normal;
varying vec3 world_point;

float studio_hash(vec3 cell) {
	cell = fract(cell * 0.1031);
	cell += dot(cell, cell.yzx + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

float studio_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 u = smoothstep(vec3(0.0), vec3(1.0), fract(point));
	vec4 lower = vec4(studio_hash(cell), studio_hash(cell + vec3(1, 0, 0)),
		studio_hash(cell + vec3(0, 1, 0)), studio_hash(cell + vec3(1, 1, 0)));
	vec4 upper = vec4(studio_hash(cell + vec3(0, 0, 1)), studio_hash(cell + vec3(1, 0, 1)),
		studio_hash(cell + vec3(0, 1, 1)), studio_hash(cell + vec3(1, 1, 1)));
	vec4 layer = mix(lower, upper, u.z);
	return mix(mix(layer.x, layer.y, u.x), mix(layer.z, layer.w, u.x), u.y);
}

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float height_ao = mix(0.92, 1.0, smoothstep(0.0, 0.35, max(world_point.y - 33.0, 0.0)));
	if (detail_kind != 0) {
		vec3 alignment = abs(local_normal);
		vec2 axes = alignment.y > 0.58 ? local_point.xz :
			(alignment.x > alignment.z ? local_point.zy : local_point.xy);
		vec2 uv = axes * (detail_kind == 2 ? vec2(1.8, 0.65) :
			(detail_kind == 1 ? vec2(5.6) : vec2(4.2)));
		vec3 shade = texture(surface_color, uv).rgb;
		float value = dot(shade, vec3(0.2126, 0.7152, 0.0722));
		float wear = studio_noise(local_point * 1.8);
		float tint = detail_kind == 1 ? 0.88 + value * 0.23 : 0.68 + value * 0.82;
		float ao_factor = detail_kind == 1 ? 1.0 : height_ao;
		ALBEDO = base_color.rgb * (tint + wear * 0.09) * ao_factor;
		ROUGHNESS = clamp(mix(roughness, texture(surface_roughness, uv).r, 0.42), 0.30, 1.0);
		METALLIC = metallic;
		float normal_strength = detail_kind == 1 ? 0.52 : 0.62;
		NORMAL = projected_normal(NORMAL, VERTEX, uv, texture(surface_normal, uv).rgb, normal_strength);
		SPECULAR = detail_kind == 2 ? 0.28 : 0.21;
	} else {
		vec3 grain = local_point * 9.0;
		float band_limit = 1.0 - smoothstep(0.27, 1.02, length(fwidth(grain)));
		float micro = (studio_noise(grain) - 0.5) * band_limit;
		float coarse = (studio_noise(local_point * 4.0) - 0.5) * 0.045;
		ALBEDO = base_color.rgb * (1.0 + micro * 0.038 + coarse) * height_ao;
		ROUGHNESS = roughness;
		METALLIC = metallic;
		SPECULAR = mix(0.23, 0.48, metallic);
	}
	if (emission_energy > 0.001) {
		float shade_grad = 0.86 + 0.24 * sin(clamp(local_point.y * 8.0 + 1.5, 0.0, 3.14159));
		EMISSION = emission_color * emission_energy * shade_grad;
	}
}
