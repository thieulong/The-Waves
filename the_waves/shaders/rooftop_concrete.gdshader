shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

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

float roof_hash(vec2 cell) {
	vec3 m = fract(vec3(cell.xyx) * 0.1031);
	m += dot(m, m.yzx + 33.33);
	return fract((m.x + m.y) * m.z);
}

float roof_noise(vec2 p) {
	vec2 c = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = roof_hash(c);
	float b = roof_hash(c + vec2(1.0, 0.0));
	float d = roof_hash(c + vec2(0.0, 1.0));
	float e = roof_hash(c + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

void vertex() {
	local_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = local_point.xz - center;
	float pores = dot(texture(concrete, p * 0.67).rgb, vec3(0.22, 0.67, 0.11));
	vec3 mineral = mix(vec3(0.085, 0.092, 0.098), vec3(0.24, 0.226, 0.205), pores);
	float wall = max(abs(p.x) / footprint.x, abs(p.y) / footprint.y);
	float seams = 1.0 - smoothstep(0.008, 0.023, min(abs(fract(p.x * 0.25 + 0.5) - 0.5),
		abs(fract(p.y * 0.25 + 0.5) - 0.5)));
	mineral *= 0.93 + irregular(p * 0.33) * 0.075 - seams * 0.17 - smoothstep(0.76, 0.99, wall) * 0.22;

	// Drainage staining near parapet edges, around the 6 deck drains, and beside service pads.
	float drain_stain = 0.0;
	for (int i = 0; i < 3; i++) {
		float dx = (i == 0) ? -5.2 : ((i == 1) ? -2.9 : 4.8);
		float d_north = length((p - vec2(dx, -9.16)) * vec2(0.65, 1.15));
		float d_south = length((p - vec2(dx, 9.16)) * vec2(0.65, 1.15));
		drain_stain = max(drain_stain, exp(-min(d_north, d_south) * 1.15));
	}
	float streak_noise = roof_noise(p * vec2(0.85, 0.35) + vec2(0.0, roof_noise(p * 0.5) * 1.4));
	float parapet_runoff = smoothstep(0.66, 0.98, wall) * (0.45 + 0.55 * streak_noise);
	float hvac_stain = smoothstep(2.6, 0.2, length((p - vec2(-6.1, 5.4)) * vec2(0.85, 0.38)));
	float bulkhead_stain = smoothstep(2.2, 0.2, length((p - vec2(4.7, 2.7)) * vec2(0.55, 1.2)));
	float stain = clamp(drain_stain * 0.52 + parapet_runoff * 0.36 + hvac_stain * 0.28 + bulkhead_stain * 0.24, 0.0, 0.72);
	mineral = mix(mineral, mineral * vec3(0.58, 0.62, 0.56), stain * 0.65);

	float fracture = abs(fract(p.x * 0.57 - p.y * 0.33 + 0.061 * sin(p.y * 5.0 + cos(p.x * 4.0))) - 0.5);
	float chips = (1.0 - smoothstep(0.004, 0.016, fracture)) * smoothstep(0.39, 0.83, irregular(p * 0.71));
	float age = smoothstep(0.04, 0.72, irregular(p * vec2(0.32, 0.55)));
	mineral *= 1.0 - chips * 0.34 - age * 0.18;

	vec2 right = vec2(flow.y, -flow.x);
	vec2 run = vec2(dot(p, right), dot(p, flow));
	float front = -(abs(flow.x) * footprint.x + abs(flow.y) * footprint.y);
	float reach = 1.1 + wash.x * (5.9 + 1.9 * sin(run.x * 0.85));
	float curtain = 1.0 - smoothstep(reach - 1.7, reach + 0.8, run.y - front);
	float eddy = 0.54 + 0.42 * irregular(vec2(run.x * 0.78 + 0.3, run.y * 0.60 - simulation_time * 1.9));
	float film = curtain * smoothstep(0.19, 0.69, eddy) * wash.x;
	float pocket = smoothstep(0.27, 0.82, irregular(p * vec2(1.06, 1.41)))
		* (smoothstep(0.39, 0.88, wall) * 0.68 + 0.22) * wash.z;

	// Organic wet concrete puddle basins (domain-warped noise, pooled near drains and low spots).
	vec2 warp = vec2(roof_noise(p * 0.28 + 3.1), roof_noise(p * 0.28 + vec2(9.4, 1.7))) * 1.65;
	float basin_field = roof_noise(p * 0.24 + warp) * 0.65 + roof_noise(p * 0.62 - warp * 0.5) * 0.35;
	float wet_drive = clamp(max(rain * 1.15, max(wash.z, wash.x)), 0.0, 1.0);
	float puddle = smoothstep(0.50 - wet_drive * 0.14, 0.78 - wet_drive * 0.08,
		basin_field + drain_stain * 0.16 + smoothstep(0.70, 0.94, wall) * 0.08) * smoothstep(0.08, 0.40, wet_drive);
	float ordinary_wet = rain * (0.42 + smoothstep(0.17, 0.83, irregular(p * 0.93)) * 0.46);
	float wet = clamp(max(max(ordinary_wet, puddle), max(film, pocket + wash.z * curtain * 0.22)), 0.0, 1.0);

	float ripple = sin(run.y * 15.0 - simulation_time * 12.2 + sin(run.x * 4.7) * 1.5)
		* cos(run.x * 7.3 + run.y * 4.2 - simulation_time * 2.9);
	float caustic = smoothstep(0.22, 0.87, ripple) * film;
	float turbulent = smoothstep(0.23, 0.71, irregular(vec2(run.x * 2.5, run.y * 5.0 - simulation_time * 8.0)));
	float foam = turbulent * film * (wash.y * 0.95 + wash.x * 0.25);
	float edge = smoothstep(0.18, 0.63, eddy) * (1.0 - smoothstep(0.1, 0.47, abs(run.y - front - reach + 1.25)));
	foam += edge * wash.x * (0.22 + wash.y * 0.72);

	// Grazing sky & warm amber bulkhead light reflection in wet puddles.
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
	float lamp_dist = length(p - vec2(3.92, 2.78));
	float amber_pool = exp(-lamp_dist * 0.48) * (0.35 + 0.65 * fresnel) * max(puddle, wet * 0.45);
	vec3 sky_sheen = vec3(0.14, 0.18, 0.22) * fresnel * puddle * 0.55;

	vec3 wet_concrete = mineral * (1.0 - 0.34 * wet - 0.18 * puddle) + sky_sheen;
	ALBEDO = mix(wet_concrete, vec3(0.09, 0.19, 0.21), film * 0.49);
	ALBEDO = mix(ALBEDO, vec3(0.68, 0.75, 0.72), clamp(foam * 0.84 + caustic * 0.22, 0.0, 0.86));
	EMISSION = vec3(1.0, 0.64, 0.26) * amber_pool * 0.22;

	float base_rough = mix(0.87, texture(roughness_map, p * 0.67).r, 0.45);
	ROUGHNESS = mix(mix(base_rough, 0.32, wet), 0.18, puddle * (1.0 - foam * 0.8));
	SPECULAR = mix(mix(0.26, 0.40, wet), 0.48, puddle);
	if (quality > 0) {
		vec3 concrete_relief = texture(relief_map, p * 0.67).rgb;
		float flatten = max(film * 0.77, puddle * 0.92);
		concrete_relief.xy = mix(concrete_relief.xy, vec2(0.5), flatten);
		concrete_relief.xy += vec2(ripple * 0.06, sin(run.x * 7.1 + run.y * 4.0) * 0.05) * film;
		// Isotropic, band-limited micro-ripples in puddles (no 1D sin(p.y) grazing bands).
		vec2 rp = p * 2.3;
		float ripple_aa = 1.0 - smoothstep(0.15, 0.55, length(fwidth(rp)));
		float rx = roof_noise(rp + vec2(simulation_time * 0.55, -simulation_time * 0.72)) - 0.5;
		float ry = roof_noise(rp * 1.45 + vec2(-simulation_time * 0.61, simulation_time * 0.48) + 7.3) - 0.5;
		concrete_relief.xy += vec2(rx, ry) * 0.022 * puddle * ripple_aa;
		if (quality >= 2 && rain > 0.01) {
			vec2 grid = p * 6.4;
			float drop_aa = 1.0 - smoothstep(0.18, 0.62, length(fwidth(grid)));
			vec2 cell = floor(grid);
			float seed = fract(sin(dot(cell, vec2(71.73, 23.27))) * 1758.516);
			vec2 drop = fract(grid) - vec2(0.5) - (vec2(seed, fract(seed * 7.31)) - 0.5) * 0.44;
			float life = fract(simulation_time * (0.88 + seed * 0.21) + seed * 9.0);
			float radius = length(drop);
			float ring = exp(-pow((radius - life * 0.28) * 39.0, 2.0)) * (1.0 - life);
			concrete_relief.xy += drop / max(0.018, radius) * ring * rain * max(wet, puddle) * mix(0.19, 0.30, puddle) * drop_aa;
		}
		NORMAL = projected_normal(NORMAL, VERTEX, p * 0.67, concrete_relief, 0.6);
	}
}
