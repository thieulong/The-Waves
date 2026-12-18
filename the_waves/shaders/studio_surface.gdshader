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
	float height_ao = mix(0.91, 1.0, smoothstep(0.0, 0.38, max(world_point.y - 33.0, 0.0)));
	if (detail_kind != 0) {
		vec3 alignment = abs(local_normal);
		vec2 axes = alignment.y > 0.58 ? local_point.xz :
			(alignment.x > alignment.z ? local_point.zy : local_point.xy);
		vec2 uv_scale = vec2(4.2);
		if (detail_kind == 1) {
			uv_scale = vec2(4.4);
		} else if (detail_kind == 2) {
			uv_scale = vec2(1.6, 0.72);
		} else if (detail_kind == 3) {
			uv_scale = vec2(3.8);
		} else if (detail_kind == 4) {
			uv_scale = vec2(0.85);
		} else if (detail_kind == 5) {
			uv_scale = vec2(2.6);
		}
		vec2 uv = axes * uv_scale;
		vec3 shade = texture(surface_color, uv).rgb;
		float value = dot(shade, vec3(0.2126, 0.7152, 0.0722));
		float wear = studio_noise(local_point * 1.6);
		float tint = 0.72 + value * 0.74;
		if (detail_kind == 1) {
			tint = 0.86 + value * 0.28;
		} else if (detail_kind == 2) {
			tint = 0.64 + value * 0.78;
		} else if (detail_kind == 4) {
			tint = 0.90 + value * 0.18;
		} else if (detail_kind == 5) {
			tint = 0.62 + value * 0.68;
		}
		float ao_factor = detail_kind == 1 ? 1.0 : height_ao;
		vec3 albedo_out = base_color.rgb * (tint + (wear - 0.5) * 0.06) * ao_factor;
		if (detail_kind == 5) {
			albedo_out = mix(albedo_out, shade * base_color.rgb * 1.38 * ao_factor, 0.52);
		}
		float raw_rough = texture(surface_roughness, uv).r;
		float rough_mix = detail_kind == 4 ? 0.45 : 0.62;
		float min_r = detail_kind == 2 ? 0.28 : (detail_kind == 4 ? 0.76 : 0.72);
		ROUGHNESS = clamp(mix(roughness, raw_rough, rough_mix), min_r, 1.0);
		METALLIC = metallic;
		float normal_strength = 0.62;
		if (detail_kind == 1) {
			normal_strength = 0.64;
		} else if (detail_kind == 2) {
			normal_strength = 0.56;
		} else if (detail_kind == 3) {
			normal_strength = 0.72;
		} else if (detail_kind == 4) {
			normal_strength = 0.36;
		} else if (detail_kind == 5) {
			normal_strength = 0.80;
		}
		NORMAL = projected_normal(NORMAL, VERTEX, uv, texture(surface_normal, uv).rgb, normal_strength);
		if (detail_kind == 3 || detail_kind == 5) {
			float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			albedo_out += base_color.rgb * (grazing * 0.14);
		}
		ALBEDO = albedo_out;
		SPECULAR = detail_kind == 2 ? 0.34 : (detail_kind == 4 ? 0.18 : 0.22);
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
