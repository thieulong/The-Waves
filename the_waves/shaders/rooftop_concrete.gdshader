shader_type spatial;

#include "res://the_waves/shaders/surface_normals.gdshaderinc"

uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 conc_uv = p * 0.42;
	vec2 bit_uv = p * 0.36;
	vec3 conc_tex = texture(concrete, conc_uv).rgb;
	float conc_ao = texture(ao_map, conc_uv).r;
	float pores = dot(conc_tex, vec3(0.22, 0.67, 0.11));
	vec3 mineral = mix(vec3(0.085, 0.092, 0.098), vec3(0.24, 0.228, 0.208), pores) * mix(0.76, 1.04, conc_ao);
	float wall = max(abs(p.x) / footprint.x, abs(p.y) / footprint.y);
	float seams = 1.0 - smoothstep(0.008, 0.026, min(abs(fract(p.x * 0.25 + 0.5) - 0.5),
		abs(fract(p.y * 0.25 + 0.5) - 0.5)));
	// Weathered bitumen waterproofing patches & tarred expansion seams over damaged concrete.
	float tar_patch = smoothstep(0.54, 0.80, roof_noise(p * 0.24 + vec2(3.7, -2.1)) * 0.68
		+ roof_noise(p * 0.65 - 1.4) * 0.32);
	float bitumen_mask = clamp(tar_patch * 0.42 + seams * 0.72 + smoothstep(0.82, 0.99, wall) * 0.36, 0.0, 0.85);
	vec3 bit_col = texture(bitumen_albedo, bit_uv).rgb * vec3(0.42, 0.43, 0.44);
	mineral = mix(mineral, bit_col, bitumen_mask);
	mineral *= 0.93 + irregular(p * 0.33) * 0.075 - seams * 0.15 - smoothstep(0.76, 0.99, wall) * 0.22;

	// Drainage staining near parapet edges, around the 6 deck drains, and beside service pads.
	float drain_stain = 0.0;
	for (int i = 0; i < 3; i++) {
		float dx = (i == 0) ? -5.2 : ((i == 1) ? -2.9 : 4.8);
		float d_north = length((p - vec2(dx, -9.16)) * vec2(0.65, 1.15));
		float d_south = length((p - vec2(dx, 9.16)) * vec2(0.65, 1.15));
		drain_stain = max(drain_stain, exp(-min(d_north, d_south) * 1.15));
	}
	float streak_noise = roof_noise(p * vec2(0.85, 0.35) + vec2(0.0, roof_noise(p * 0.5) * 1.4));
	float grime_patch = roof_noise(p * 0.42 + vec2(5.2, 1.8)) * 0.65 + roof_noise(p * 1.15 - 3.7) * 0.35;
	float parapet_runoff = smoothstep(0.62, 0.98, wall) * (0.48 + 0.52 * streak_noise);
	float hvac_stain = smoothstep(2.9, 0.2, length((p - vec2(-6.1, 5.4)) * vec2(0.82, 0.36)));
	float tank_stain = smoothstep(2.4, 0.2, length((p - vec2(-6.3, -4.2)) * vec2(0.75, 0.75)));
	float bulkhead_stain = smoothstep(2.4, 0.2, length((p - vec2(4.7, 2.7)) * vec2(0.55, 1.15)));
	float mildew = smoothstep(0.42, 0.82, grime_patch) * (0.28 + 0.72 * smoothstep(0.55, 0.96, wall));
	float stain = clamp(drain_stain * 0.56 + parapet_runoff * 0.44 + hvac_stain * 0.32 + tank_stain * 0.30 + bulkhead_stain * 0.26 + mildew * 0.32, 0.0, 0.82);
	mineral = mix(mineral, mineral * vec3(0.50, 0.55, 0.48), stain * 0.72);
	// Subtle Kowloon iron-rust runoff near chiller rails, water tank frame, and parapet flashing.
	float rust_zone = clamp(hvac_stain * 0.55 + tank_stain * 0.50 + smoothstep(0.84, 0.99, wall) * smoothstep(0.52, 0.86, streak_noise) * 0.45, 0.0, 1.0);
	mineral = mix(mineral, mineral * vec3(0.86, 0.60, 0.44), rust_zone * 0.42);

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
	float amber_pool = exp(-lamp_dist * 0.46) * (0.35 + 0.65 * fresnel) * max(puddle, wet * 0.45);
	vec3 sky_sheen = vec3(0.11, 0.15, 0.19) * fresnel * puddle * 0.46;

	vec3 wet_concrete = mineral * (1.0 - 0.34 * wet - 0.16 * puddle) + sky_sheen;
	ALBEDO = mix(wet_concrete, vec3(0.09, 0.19, 0.21), film * 0.49);
	ALBEDO = mix(ALBEDO, vec3(0.68, 0.75, 0.72), clamp(foam * 0.84 + caustic * 0.22, 0.0, 0.86));
	EMISSION = vec3(1.0, 0.64, 0.26) * amber_pool * 0.20;

	float conc_rough = texture(roughness_map, conc_uv).r;
	float bit_rough = texture(bitumen_roughness, bit_uv).r;
	float base_rough = mix(0.88, mix(conc_rough, bit_rough, bitumen_mask), 0.52);
	ROUGHNESS = mix(mix(base_rough, 0.36, wet), 0.23, puddle * (1.0 - foam * 0.8));
	SPECULAR = mix(mix(0.24, 0.34, wet), 0.38, puddle);
	if (quality > 0) {
		vec3 concrete_relief = mix(texture(relief_map, conc_uv).rgb, texture(bitumen_normal, bit_uv).rgb, bitumen_mask * 0.65);
		float flatten = max(film * 0.77, puddle * 0.88);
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
		NORMAL = projected_normal(NORMAL, VERTEX, conc_uv, concrete_relief, 0.62);
	}
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndotl * ATTENUATION * LIGHT_COLOR / PI;

	// Energy-clamped wet concrete specular: prevents Godot's large angular-distance
	// DirectionalLight3D area specular from blowing out past AgX HDR bloom into white squares,
	// while keeping soft overcast sky sheen and warm amber bulkhead reflections natural.
	vec3 half_vec = normalize(VIEW + LIGHT);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float ndotv = max(dot(NORMAL, VIEW), 0.001);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(half_vec, VIEW), 0.0, 1.0), 5.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float r = max(ROUGHNESS, 0.42);
		float shininess = mix(42.0, 6.0, r);
		float lobe = pow(ndoth, shininess) * (0.14 + 0.36 * (1.0 - r));
		float spec = min(lobe * fres * ndotl * SPECULAR_AMOUNT * 1.4, 0.14);
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
	} else {
		float r = max(ROUGHNESS, 0.22);
		float shininess = mix(96.0, 10.0, r);
		float lobe = pow(ndoth, shininess) * (0.35 + 0.85 * (1.0 - r)) / max(0.35, ndotv);
		float spec = min(lobe * fres * ndotl * SPECULAR_AMOUNT * 1.8, 0.55);
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
	}
}
