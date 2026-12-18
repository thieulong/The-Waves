shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform vec4 timber : source_color = vec4(0.85, 0.78, 0.72, 1.0);
uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_ao : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 uv = boards == 1 ? vec2(p.y * 0.30, p.x * 0.56) : p * vec2(0.58, 0.34);
	vec3 sampled = texture(wood_color, uv).rgb;
	float sampled_ao = texture(wood_ao, uv).r;
	float wood_value = dot(sampled, vec3(0.213, 0.715, 0.072));
	// Salt-bleached weathering and foot-traffic wear along the center deck walkway.
	float salt_wear = smoothstep(0.55, 0.92, wood_value + plank_seed * 0.22) * (boards == 1 || boards == 2 ? 0.14 : 0.06);
	float foot_wear = boards == 1 ? (1.0 - smoothstep(0.6, 3.2, abs(plank_point.x))) * 0.10 : 0.0;
	vec3 base_albedo = mix(sampled, timber.rgb * (0.48 + 1.28 * wood_value), 0.35) * sampled_ao;
	vec3 tone = base_albedo
		* (exposure - mark * 0.65 + grain * 0.032 + wide_grain * 0.024) * mix(0.90, 1.0, bevel);
	if (boards == 2) {
		// Classic 18th/19th-century hull livery: dark tarred timber with ochre/cream gunport stripe
		// and dark-framed gunport squares (matching historic frigate reference).
		float stripe_band = smoothstep(-1.72, -1.62, plank_point.y)
			* (1.0 - smoothstep(-0.58, -0.48, plank_point.y));
		float amidships = smoothstep(-25.5, -22.0, plank_point.z)
			* (1.0 - smoothstep(23.5, 26.8, plank_point.z));
		float stripe = stripe_band * amidships;
		float gold_trim = (smoothstep(-1.76, -1.70, plank_point.y) * (1.0 - smoothstep(-1.62, -1.56, plank_point.y))
			+ smoothstep(-0.56, -0.50, plank_point.y) * (1.0 - smoothstep(-0.42, -0.36, plank_point.y))) * amidships;
		vec3 painted_ochre = vec3(0.66, 0.54, 0.37) * (0.72 + 0.45 * wood_value) * mix(0.90, 1.0, bevel);
		vec3 dark_tar = tone * 0.54;
		// Evenly spaced dark gunport squares along the painted stripe.
		float port_cell = fract((plank_point.z + 22.0) / 4.2);
		float port_z = smoothstep(0.28, 0.32, port_cell) * (1.0 - smoothstep(0.56, 0.60, port_cell));
		float port_y = smoothstep(-1.46, -1.41, plank_point.y) * (1.0 - smoothstep(-0.80, -0.75, plank_point.y));
		float gunport = port_z * port_y * smoothstep(-21.5, -19.5, plank_point.z)
			* (1.0 - smoothstep(19.0, 21.5, plank_point.z));
		// Darker wet waterline band below y = -4.2.
		float waterline = 1.0 - smoothstep(-4.6, -3.5, plank_point.y);
		tone = mix(dark_tar, painted_ochre, stripe * 0.88);
		tone = mix(tone, vec3(0.11, 0.09, 0.08), gunport * 0.92);
		tone = mix(tone, vec3(0.48, 0.38, 0.24) * (0.8 + 0.35 * wood_value), gold_trim * 0.45);
		tone = mix(tone, tone * 0.52 + vec3(0.03, 0.04, 0.035), waterline * 0.65);
	}
	tone = mix(tone, vec3(0.32, 0.30, 0.27) * (0.75 + 0.4 * wood_value), salt_wear);
	tone *= 1.0 - foot_wear * 0.18;
	float wet_band = smoothstep(0.42, 0.82, abs(plank_point.x) / 6.5) * spray;
	if (boards == 1) {
		// Inside the sheltered stern cabin (z > 16.5, y < 1.2) keep planks dry; open waist deck gets rain.
		float in_cabin = smoothstep(16.0, 17.0, plank_point.z) * (1.0 - smoothstep(1.2, 2.0, plank_point.y));
		float exposed = (1.0 - in_cabin) * (0.55 + 0.45 * max(smoothstep(3.2, 5.5, abs(plank_point.x)),
			smoothstep(8.0, 14.0, abs(plank_point.z))));
		wet_band = max(wet_band * (1.0 - in_cabin), rain * exposed * 0.82);
	}
	float runoff = sin(p.y * 8.0 - voyage_time * 7.0 + sin(p.x * 6.2));
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.2);
	ALBEDO = mix(tone, tone * 0.46 + vec3(0.022, 0.032, 0.038) + vec3(0.07, 0.09, 0.11) * fresnel, wet_band);
	ROUGHNESS = mix(mix(0.84 - foot_wear * 0.22, texture(wood_roughness, uv).r, 0.68), 0.22, wet_band);
	AO = sampled_ao;
	SPECULAR = mix(0.22, 0.52, wet_band);
	vec3 relief = texture(wood_normal, uv).rgb;
	relief.x += (grain * 0.045 + (across < 0.08 ? -0.14 : (across > 0.92 ? 0.14 : 0.0)) * float(boards != 0))
		+ wet_band * runoff * 0.045;
	NORMAL = projected_normal(NORMAL, VERTEX, uv, relief, mix(0.72, 0.36, wet_band));
}
