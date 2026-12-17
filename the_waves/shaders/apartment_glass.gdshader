shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 samples[13];
uniform float wet_marks[13];
uniform float sim_time;
uniform float wall_seed;
uniform float visual_flow;
uniform float rain;
uniform int quality = 1;

varying vec3 world_position;

float cell_hash(vec2 point) {
	vec3 mixed = fract(vec3(point.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

float bubble_pattern(vec2 point) {
	vec2 tile = floor(point);
	float seed = cell_hash(tile);
	vec2 center = vec2(0.24 + 0.50 * seed, 0.19 + 0.61 * cell_hash(tile + 19.4));
	vec2 delta = fract(point) - center;
	float radius = 0.04 + 0.135 * seed * seed;
	float distance_to_edge = length(delta * vec2(1.0, 0.78));
	float aa = clamp(fwidth(distance_to_edge), 0.007, 0.030);
	float bubble = 1.0 - smoothstep(radius * 0.28, radius + aa, distance_to_edge);
	float sheen = 1.0 - smoothstep(radius * 0.21, radius * 0.69 + aa,
		length(delta * vec2(1.05, 0.82) + vec2(radius * 0.39, radius * 0.37)));
	return (bubble * 0.43 + sheen * 0.57) * step(0.44, seed);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float param = clamp(UV.x * 12.0, 0.0, 11.999);
	int index = int(floor(param));
	vec3 interaction = mix(samples[index], samples[index + 1], fract(param));
	float wave_depth = interaction.x - world_position.y;
	float submersion = smoothstep(-0.028, 0.095, wave_depth);
	float impact = smoothstep(0.16, 3.2, max(interaction.y, 0.0))
		* smoothstep(-0.14, 0.12, wave_depth);
	float velocity_detail = smoothstep(0.02, 1.3, abs(interaction.y));
	float swell_detail = smoothstep(0.022, 0.22, interaction.z);
	float motion = max(impact, 0.14 + 0.30 * max(swell_detail, velocity_detail));
	vec2 p = vec2(UV.x * 6.0, world_position.y);
	float graze = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 4.0);

	// Optical distance through the water next to the window is a bounded approximation.
	float optical_path = max(wave_depth, 0.0) * mix(0.54, 1.59, graze);
	float absorption = 1.0 - exp(-optical_path * 0.77);
	vec3 tint = mix(vec3(0.036, 0.117, 0.124), vec3(0.010, 0.031, 0.039), absorption);
	float alpha = mix(0.024 + 0.105 * graze, 0.46 + absorption * 0.44, submersion);

	float meander = sin(p.y * 2.6 + p.x * 1.54 + wall_seed) * 4.3
		+ cos(p.y * 4.1 - p.x * 2.3) * 2.4;
	float scrawl = sin(p.x * 13.0 + p.y * 19.0 - sim_time * (4.0 + visual_flow) + meander)
		* sin(p.x * 7.7 - p.y * 24.0 + sim_time * 3.3 + wall_seed - meander * 0.50);
	float light_streak = pow(max(scrawl * 0.6 + 0.4, 0.0), 3.0) * submersion * motion * (1.0 - absorption * 0.65);
	tint += light_streak * vec3(0.049, 0.083, 0.078);

	float along = p.x * 11.2 + wall_seed - sim_time * visual_flow;
	float long_patch = sin(along * 0.23 + sin(along * 0.11 + sim_time * 0.59) * 1.22);
	float patch = smoothstep(-0.64, 0.63, long_patch + 0.42 * sin(along * 0.86 - sim_time * 2.12));
	float cluster = smoothstep(0.16, 0.79, sin(along * 0.12 + p.y * 6.4)
		* cos(along * 0.24 - p.y * 3.7 - sim_time * 0.81) * 0.46 + impact * 0.36 + 0.38);
	float rough_line = wave_depth + sin(along * 0.79 + sim_time * 2.1) * mix(0.018, 0.071, impact);
	float at_line = 1.0 - smoothstep(0.028, 0.14 + impact * (0.17 + patch * 0.28), abs(rough_line));
	float foam_lace = 0.70 + 0.29 * sin(p.x * 46.0 + p.y * 29.0 + sim_time * 3.3)
		* sin(p.x * 27.0 - p.y * 36.0);
	float foam = at_line * (0.19 + patch * 0.84) * mix(0.52, foam_lace, impact)
		* max(motion, impact * 1.26);
	if (quality > 1 && impact > 0.03) {
		float pull = p.y + sin(along * 0.51 + sim_time * 2.7) * 0.10;
		float lace = bubble_pattern(vec2(along * 1.58, pull * 36.0));
		float torn = bubble_pattern(vec2(along * 0.66 + cos(pull * 4.0), pull * 19.0 - sim_time * 3.7));
		float intermittent = smoothstep(0.18, 0.77, patch * 0.55 + cluster * 0.45);
		foam += (lace * 0.55 + torn * 0.46) * impact * intermittent
			* (1.0 - smoothstep(0.15, 0.80, abs(wave_depth))) * 0.88;
	}
	vec2 turbulent_drift = vec2(sin(p.y * 8.2 + p.x * 3.0 + sim_time * 1.4),
		cos(p.x * 4.2 + p.y * 3.4 - sim_time * 1.9)) * (0.31 + impact * 0.31);
	float bubbles = bubble_pattern(vec2(p.x * 11.0 - sim_time * visual_flow * 0.55,
		(p.y - sim_time * 0.34) * 9.0) + wall_seed + turbulent_drift);
	if (quality > 0) {
		bubbles = max(bubbles, bubble_pattern(vec2(p.x * 24.8 + wall_seed - sim_time * visual_flow,
			(p.y - sim_time * 0.53) * 20.5) + turbulent_drift * 1.7) * 0.48);
	}
	bubbles *= submersion * exp(-max(wave_depth, 0.0) * 0.83) * motion * cluster * 0.66;

	float splash = bubble_pattern(vec2(p.x * 17.0 - sim_time * 1.7, (p.y + sim_time * 0.54) * 14.5)
		+ wall_seed) * smoothstep(0.26, 2.4, interaction.y) * (1.0 - submersion)
		* smoothstep(-0.37, -0.09, wave_depth) * patch * cluster * 0.42;
	float residual = mix(wet_marks[index], wet_marks[index + 1], fract(param)) - world_position.y;
	vec2 drop_cells = vec2(p.x * 21.0 + wall_seed, (p.y + sim_time * 0.038) * 15.0);
	vec2 drop = fract(drop_cells) - vec2(0.50, 0.56);
	float drip = (1.0 - smoothstep(0.04, 0.17, length(drop * vec2(1.85, 0.64)))) *
		step(0.83, cell_hash(floor(drop_cells))) * smoothstep(0.0, 0.53, residual) * (1.0 - submersion);
	float run_column = cell_hash(vec2(floor(drop_cells.x * 0.68), wall_seed));
	float streak = 1.0 - smoothstep(0.035, 0.12,
		abs(fract(drop_cells.x * 0.68 + run_column * 0.21) - 0.51));
	streak *= smoothstep(0.71, 0.94, run_column) * (0.42 + 0.58 * sin(drop_cells.y * 0.071 + run_column * 9.4))
		* smoothstep(0.02, 0.85, residual) * (1.0 - submersion);
	float bright = clamp(max(foam, bubbles * 0.77) + splash + drip * 0.16 + max(0.0, streak) * 0.12, 0.0, 0.91);
	vec3 glaze = mix(vec3(0.49, 0.55, 0.55), tint, submersion);
	float line_cell = floor(UV.x * 144.0);
	float seed_rain = cell_hash(vec2(line_cell, wall_seed + 9.0));
	float trail = fract(UV.y * (4.0 + 9.0 * seed_rain) - sim_time * (0.15 + seed_rain * 0.35) + seed_rain);
	float rain_line = (1.0 - smoothstep(0.022, 0.076, abs(fract(UV.x * 144.0) - seed_rain)))
		* smoothstep(0.53, 0.90, trail) * step(0.61, seed_rain) * rain * (1.0 - submersion);
	if (quality >= 2) {
		vec2 pane = UV * vec2(54.0, 23.0);
		vec2 cell = floor(pane);
		float bead_seed = cell_hash(cell + wall_seed);
		vec2 bead_center = vec2(0.18 + 0.63 * bead_seed, 0.19 + 0.58 * cell_hash(cell - wall_seed - 1.0));
		vec2 bead = (fract(pane) - bead_center) * vec2(1.8, 1.0);
		float life = fract(sim_time * (0.21 + 0.29 * bead_seed) + bead_seed * 12.67);
		float ripple = 1.0 - smoothstep(0.032, 0.098, length(bead - vec2(0.020, -0.026)));
		float edge_highlight = ripple * smoothstep(0.05, 0.24, life) * (1.0 - smoothstep(0.73, 1.0, life));
		rain_line += edge_highlight * smoothstep(0.71, 0.96, bead_seed) * rain * (1.0 - submersion) * 0.47;
	}
	bright = max(bright, rain_line * 0.56);
	alpha += rain_line * 0.25;
	ALBEDO = mix(glaze, vec3(0.77, 0.83, 0.80), bright);
	ALPHA = min(0.94, alpha + bright * 0.58);
}
