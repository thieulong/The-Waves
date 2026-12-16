shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 samples[13];
uniform float wet_marks[13];
uniform float sim_time;
uniform float wall_seed;
uniform float visual_flow;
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
	float ring = 1.0 - smoothstep(aa * 0.6, aa * 2.1 + 0.022, abs(distance_to_edge - radius));
	return ring * step(0.45, seed) * (0.49 + 0.51 * smoothstep(-0.12, 0.19, delta.y));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float param = clamp(UV.x * 12.0, 0.0, 11.999);
	int index = int(floor(param));
	vec3 interaction = mix(samples[index], samples[index + 1], fract(param));
	float wave_depth = interaction.x - world_position.y;
	float submersion = smoothstep(-0.017, 0.026, wave_depth);
	float impact = smoothstep(0.16, 3.2, max(interaction.y, 0.0))
		* smoothstep(-0.14, 0.12, wave_depth);
	float velocity_detail = smoothstep(0.02, 1.3, abs(interaction.y));
	float swell_detail = smoothstep(0.022, 0.22, interaction.z);
	float motion = max(impact, 0.22 + 0.40 * max(swell_detail, velocity_detail));
	vec2 p = vec2(UV.x * 6.0, world_position.y);
	float graze = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 4.0);

	// Optical distance through the water next to the window is a bounded approximation.
	float optical_path = max(wave_depth, 0.0) * mix(0.42, 1.30, graze);
	float absorption = 1.0 - exp(-optical_path * 0.54);
	vec3 tint = mix(vec3(0.040, 0.139, 0.146), vec3(0.017, 0.050, 0.062), absorption);
	float alpha = mix(0.024 + 0.105 * graze, 0.55 + absorption * 0.32, submersion);

	float scrawl = sin(p.x * 13.0 + p.y * 19.0 - sim_time * (4.0 + visual_flow))
		* sin(p.x * 7.7 - p.y * 24.0 + sim_time * 3.3 + wall_seed);
	float light_streak = pow(max(scrawl * 0.6 + 0.4, 0.0), 3.0) * submersion * motion;
	tint += light_streak * vec3(0.049, 0.083, 0.078);

	float along = p.x * 11.2 + wall_seed - sim_time * visual_flow;
	float patch = smoothstep(-0.66, 0.7, sin(along * 0.31) + 0.41 * sin(along * 0.81 - sim_time * 2.1));
	float cluster = smoothstep(0.16, 0.79, sin(along * 0.12 + p.y * 6.4)
		* cos(along * 0.24 - p.y * 3.7 - sim_time * 0.81) * 0.46 + impact * 0.36 + 0.38);
	float rough_line = wave_depth + sin(along * 0.99 + sim_time * 2.7) * mix(0.023, 0.083, impact);
	float at_line = 1.0 - smoothstep(0.014, 0.16 + impact * 0.10, abs(rough_line));
	float foam = at_line * (0.13 + patch * 0.78) * motion;
	float bubbles = bubble_pattern(vec2(p.x * 9.0 - sim_time * visual_flow * 0.55,
		(p.y - sim_time * 0.34) * 7.0) + wall_seed);
	if (quality > 0) {
		bubbles = max(bubbles, bubble_pattern(vec2(p.x * 14.8 + wall_seed,
			(p.y - sim_time * 0.49) * 12.5)) * 0.53);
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
	float bright = clamp(max(foam, bubbles * 0.68) + splash + drip * 0.14, 0.0, 0.84);
	vec3 glaze = mix(vec3(0.49, 0.55, 0.55), tint, submersion);
	ALBEDO = mix(glaze, vec3(0.77, 0.83, 0.80), bright);
	ALPHA = min(0.94, alpha + bright * 0.58);
}
