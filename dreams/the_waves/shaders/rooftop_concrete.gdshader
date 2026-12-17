shader_type spatial;

#include "res://dreams/the_waves/shaders/surface_normals.gdshaderinc"

uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 footprint;
uniform vec2 center;
uniform vec3 wash;
uniform vec2 flow = vec2(0.0, 1.0);
uniform float rain;
uniform float simulation_time;
uniform int quality = 1;
varying vec3 local_point;

float irregular(vec2 p) {
	return sin(p.x * 1.91 + cos(p.y * 0.83)) * sin(p.y * 1.61 + cos(p.x * 0.67));
}

void vertex() {
	local_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = local_point.xz - center;
	float pores = dot(texture(concrete, p * 0.67).rgb, vec3(0.22, 0.67, 0.11));
	vec3 mineral = mix(vec3(0.065, 0.071, 0.074), vec3(0.23, 0.216, 0.191), pores);
	float wall = max(abs(p.x) / footprint.x, abs(p.y) / footprint.y);
	float seams = 1.0 - smoothstep(0.008, 0.023, min(abs(fract(p.x * 0.25 + 0.5) - 0.5),
		abs(fract(p.y * 0.25 + 0.5) - 0.5)));
	mineral *= 0.93 + irregular(p * 0.33) * 0.075 - seams * 0.17 - smoothstep(0.79, 0.99, wall) * 0.17;

	float fracture = abs(fract(p.x * 0.57 - p.y * 0.33 + 0.061 * sin(p.y * 5.0 + cos(p.x * 4.0))) - 0.5);
	float chips = (1.0 - smoothstep(0.004, 0.016, fracture)) * smoothstep(0.39, 0.83, irregular(p * 0.71));
	float age = smoothstep(0.04, 0.72, irregular(p * vec2(0.32, 0.55)));
	mineral *= 1.0 - chips * 0.34 - age * 0.20;

	vec2 right = vec2(flow.y, -flow.x);
	vec2 run = vec2(dot(p, right), dot(p, flow));
	float front = -(abs(flow.x) * footprint.x + abs(flow.y) * footprint.y);
	float reach = 1.1 + wash.x * (5.9 + 1.9 * sin(run.x * 0.85));
	float curtain = 1.0 - smoothstep(reach - 1.7, reach + 0.8, run.y - front);
	float eddy = 0.54 + 0.42 * irregular(vec2(run.x * 0.78 + 0.3, run.y * 0.60 - simulation_time * 1.9));
	float film = curtain * smoothstep(0.19, 0.69, eddy) * wash.x;
	float pocket = smoothstep(0.27, 0.82, irregular(p * vec2(1.06, 1.41)))
		* (smoothstep(0.39, 0.88, wall) * 0.68 + 0.22) * wash.z;
	float ordinary_wet = rain * (0.38 + smoothstep(0.17, 0.83, irregular(p * 0.93)) * 0.46);
	float wet = clamp(max(ordinary_wet, max(film, pocket + wash.z * curtain * 0.22)), 0.0, 1.0);
	float ripple = sin(run.y * 15.0 - simulation_time * 12.2 + sin(run.x * 4.7) * 1.5)
		* cos(run.x * 7.3 + run.y * 4.2 - simulation_time * 2.9);
	float caustic = smoothstep(0.22, 0.87, ripple) * film;
	float turbulent = smoothstep(0.23, 0.71, irregular(vec2(run.x * 2.5, run.y * 5.0 - simulation_time * 8.0)));
	float foam = turbulent * film * (wash.y * 0.95 + wash.x * 0.25);
	float edge = smoothstep(0.18, 0.63, eddy) * (1.0 - smoothstep(0.1, 0.47, abs(run.y - front - reach + 1.25)));
	foam += edge * wash.x * (0.22 + wash.y * 0.72);
	ALBEDO = mix(mineral * (1.0 - 0.39 * wet), vec3(0.09, 0.19, 0.20), film * 0.49);
	ALBEDO = mix(ALBEDO, vec3(0.66, 0.73, 0.70), clamp(foam * 0.82 + caustic * 0.21, 0.0, 0.85));
	ROUGHNESS = mix(mix(0.87, texture(roughness_map, p * 0.67).r, 0.45), 0.31, wet);
	SPECULAR = mix(0.28, 0.43, wet);
	if (quality > 0) {
		vec3 concrete_relief = texture(relief_map, p * 0.67).rgb;
		concrete_relief.xy = mix(concrete_relief.xy, vec2(0.5), film * 0.77);
		concrete_relief.xy += vec2(ripple * 0.06, sin(run.x * 7.1 + run.y * 4.0) * 0.05) * film;
		if (quality >= 2 && rain > 0.01) {
			vec2 grid = p * 6.4;
			vec2 cell = floor(grid);
			float seed = fract(sin(dot(cell, vec2(71.73, 23.27))) * 1758.516);
			vec2 drop = fract(grid) - vec2(0.5) - (vec2(seed, fract(seed * 7.31)) - 0.5) * 0.44;
			float life = fract(simulation_time * (0.88 + seed * 0.21) + seed * 9.0);
			float radius = length(drop);
			float ring = exp(-pow((radius - life * 0.28) * 39.0, 2.0)) * (1.0 - life);
			concrete_relief.xy += drop / max(0.018, radius) * ring * rain * wet * 0.19;
		}
		NORMAL = projected_normal(NORMAL, VERTEX, p * 0.67, concrete_relief, 0.6);
	}
}
