shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform vec4 timber : source_color = vec4(0.29, 0.16, 0.10, 1.0);
uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int boards = 0; // 1: decking, 2: hull strakes, 3: tile roof
uniform float spray = 0.0;
uniform float rain = 0.0;
uniform float voyage_time = 0.0;
varying vec3 plank_point;
varying vec3 timber_normal;

float timber_hash(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * 0.1031);
	key += dot(key, key.yzx + 33.33);
	return fract((key.x + key.y) * key.z);
}

void vertex() {
	plank_point = VERTEX;
	timber_normal = NORMAL;
}

void fragment() {
	vec2 p = abs(timber_normal.y) > 0.63 || boards == 1 ? plank_point.xz : vec2(plank_point.y, plank_point.z + plank_point.x * 0.7);
	float w = p.x * (boards == 1 ? 3.62 : 6.35);
	if (boards == 2) {
		w = plank_point.y * 2.55;
		p.y = plank_point.z;
	}
	float row = floor(w);
	float across = fract(w);
	float seam = 1.0 - smoothstep(0.008, 0.048, min(across, 1.0 - across));
	float bevel = smoothstep(0.03, 0.14, min(across, 1.0 - across));
	float joint = 1.0 - smoothstep(0.006, 0.019, abs(fract(p.y * 0.318 + timber_hash(vec2(row, 1.0))) - 0.50));
	float knot = pow(0.5 + 0.5 * sin(p.y * 1.27 + row * 3.9), 14.0);
	float grain = sin(p.x * 98.0 + sin(p.y * 1.78 + row) * 2.1 + knot * 8.5) * sin(p.x * 31.0 - p.y * 2.6);
	float wide_grain = sin(p.x * 37.0 - sin(p.y * 0.63) * 1.8 + knot * 4.0);
	float plank_seed = timber_hash(vec2(row, floor(p.y * 0.32)));
	float exposure = 0.76 + 0.34 * plank_seed;
	float mark = boards == 0 ? 0.0 : seam * 0.38 + joint * 0.16;
	vec2 uv = p * vec2(1.13, 0.36);
	vec3 sampled = texture(wood_color, uv).rgb;
	float wood_value = dot(sampled, vec3(0.213, 0.715, 0.072));
	// Salt-bleached weathering and foot-traffic wear along the center deck walkway.
	float salt_wear = smoothstep(0.55, 0.92, wood_value + plank_seed * 0.22) * (boards == 1 || boards == 2 ? 0.18 : 0.08);
	float foot_wear = boards == 1 ? (1.0 - smoothstep(0.6, 3.2, abs(plank_point.x))) * 0.12 : 0.0;
	vec3 tone = timber.rgb * (0.44 + 1.38 * wood_value)
		* (exposure - mark + grain * 0.058 + wide_grain * 0.046) * mix(0.86, 1.0, bevel);
	tone = mix(tone, vec3(0.32, 0.30, 0.27) * (0.75 + 0.4 * wood_value), salt_wear);
	tone *= 1.0 - foot_wear * 0.18;
	float wet_band = smoothstep(0.42, 0.82, abs(plank_point.x) / 6.5) * spray;
	if (boards == 1) {
		float exposed = max(smoothstep(3.8, 5.55, abs(plank_point.x)),
			smoothstep(10.8, 13.8, abs(plank_point.z)));
		wet_band = max(wet_band, rain * (0.18 + exposed * 0.68));
	}
	float runoff = sin(p.y * 8.0 - voyage_time * 7.0 + sin(p.x * 6.2));
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.2);
	ALBEDO = mix(tone, tone * 0.46 + vec3(0.022, 0.032, 0.038) + vec3(0.07, 0.09, 0.11) * fresnel, wet_band);
	ROUGHNESS = mix(mix(0.84 - foot_wear * 0.22, texture(wood_roughness, uv).r, 0.56), 0.22, wet_band);
	SPECULAR = mix(0.22, 0.52, wet_band);
	vec3 relief = texture(wood_normal, uv).rgb;
	relief.x += (grain * 0.045 + (across < 0.08 ? -0.14 : (across > 0.92 ? 0.14 : 0.0)) * float(boards != 0))
		+ wet_band * runoff * 0.045;
	NORMAL = projected_normal(NORMAL, VERTEX, uv, relief, mix(0.72, 0.36, wet_band));
}
