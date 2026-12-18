shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 samples[13];
uniform float wet_marks[13];
uniform float sim_time;
uniform float wall_seed;
uniform float visual_flow;
uniform float rain;
uniform float wall_impact = 0.0;
uniform float window_floor = 33.08;
uniform float reduced_motion = 0.0;
uniform int quality = 1;

varying vec3 world_position;
varying vec3 world_normal;

float cell_hash(vec2 point) {
	vec3 mixed = fract(vec3(point.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

float glass_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	float a = cell_hash(cell);
	float b = cell_hash(cell + vec2(1.0, 0.0));
	float c = cell_hash(cell + vec2(0.0, 1.0));
	float d = cell_hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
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
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float param = clamp(UV.x * 12.0, 0.0, 11.999);
	int index = int(floor(param));
	vec3 interaction = mix(samples[index], samples[index + 1], fract(param));
	float wave_depth = interaction.x - world_position.y;
	float submersion = smoothstep(-0.032, 0.095, wave_depth);
	float impact = max(wall_impact * 0.65, smoothstep(0.16, 3.2, max(interaction.y, 0.0)))
		* smoothstep(-0.18, 0.14, wave_depth);
	float velocity_detail = smoothstep(0.02, 1.3, abs(interaction.y));
	float swell_detail = smoothstep(0.022, 0.22, interaction.z);
	float motion = max(impact, 0.14 + 0.34 * max(swell_detail, velocity_detail));
	vec2 p = vec2(UV.x * 6.0, world_position.y);
	float height_frac = clamp((world_position.y - window_floor) / 2.84, 0.0, 1.0);
	float graze = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.6);

	// Optical distance through the water next to the window is a bounded approximation.
	float optical_path = max(wave_depth, 0.0) * mix(0.58, 1.65, graze);
	float absorption = 1.0 - exp(-optical_path * 0.85);
	vec3 tint = mix(vec3(0.024, 0.092, 0.102), vec3(0.007, 0.023, 0.031), absorption);
	float alpha = mix(0.030 + 0.125 * graze, 0.50 + absorption * 0.43, submersion);

	// Turbulent submerged light streaks & foaming press under crest load.
	float meander = sin(p.y * 2.6 + p.x * 1.54 + wall_seed) * 4.3
		+ cos(p.y * 4.1 - p.x * 2.3) * 2.4;
	float scrawl = sin(p.x * 13.0 + p.y * 19.0 - sim_time * (4.2 + visual_flow) + meander)
		* sin(p.x * 7.7 - p.y * 24.0 + sim_time * 3.5 + wall_seed - meander * 0.50);
	float light_streak = pow(max(scrawl * 0.6 + 0.4, 0.0), 2.8) * submersion * motion * (1.0 - absorption * 0.62);
	tint += light_streak * vec3(0.052, 0.089, 0.084);

	float along = p.x * 11.2 + wall_seed - sim_time * visual_flow;
	float long_patch = sin(along * 0.23 + sin(along * 0.11 + sim_time * 0.59) * 1.22);
	float patch = smoothstep(-0.64, 0.63, long_patch + 0.42 * sin(along * 0.86 - sim_time * 2.12));
	float cluster = smoothstep(0.14, 0.78, sin(along * 0.12 + p.y * 6.4)
		* cos(along * 0.24 - p.y * 3.7 - sim_time * 0.81) * 0.46 + impact * 0.40 + 0.38);

	// Thicker, churning waterline meniscus with dark underside lip and bright aerated crest.
	float meniscus_wave = sin(along * 0.79 + sim_time * 2.3) * mix(0.024, 0.086, impact)
		+ cos(along * 1.93 - sim_time * 4.1) * mix(0.008, 0.032, impact);
	float rough_line = wave_depth + meniscus_wave;
	float meniscus_band = 1.0 - smoothstep(0.036, 0.20 + impact * (0.24 + patch * 0.34), abs(rough_line));
	float meniscus_lip = 1.0 - smoothstep(0.008, 0.045 + impact * 0.035, abs(rough_line - 0.022));
	float under_lip = (1.0 - smoothstep(0.015, 0.095, abs(rough_line + 0.045))) * submersion;
	tint *= 1.0 - under_lip * 0.38;

	float foam_lace = 0.68 + 0.32 * sin(p.x * 46.0 + p.y * 29.0 + sim_time * 3.5)
		* sin(p.x * 27.0 - p.y * 36.0);
	float foam = meniscus_band * (0.26 + patch * 0.88) * mix(0.56, foam_lace, impact)
		* max(motion, impact * 1.32) + meniscus_lip * (0.34 + impact * 0.45);

	// Turbulent foaming press plastered against the submerged glass during impact/surge.
	vec2 press_uv = vec2(p.x * 3.8 - sim_time * (0.45 * visual_flow + 0.35),
		p.y * 4.6 - sim_time * (0.85 + impact * 1.2));
	float churn_a = glass_noise(press_uv + vec2(sin(p.y * 3.2 + sim_time), cos(p.x * 2.4 - sim_time)) * 0.45);
	float churn_b = glass_noise(press_uv * 2.35 + vec2(wall_seed, -sim_time * 1.4));
	float foam_press = smoothstep(0.46, 0.86, churn_a * 0.62 + churn_b * 0.45)
		* submersion * exp(-max(wave_depth, 0.0) * 0.42) * (0.24 * motion + 0.72 * impact);
	foam += foam_press * 0.76;

	if (quality > 1 && impact > 0.03) {
		float pull = p.y + sin(along * 0.51 + sim_time * 2.7) * 0.11;
		float lace = bubble_pattern(vec2(along * 1.58, pull * 36.0));
		float torn = bubble_pattern(vec2(along * 0.66 + cos(pull * 4.0), pull * 19.0 - sim_time * 3.7));
		float intermittent = smoothstep(0.16, 0.76, patch * 0.55 + cluster * 0.45);
		foam += (lace * 0.58 + torn * 0.48) * impact * intermittent
			* (1.0 - smoothstep(0.18, 0.90, abs(wave_depth))) * 0.94;
	}
	vec2 turbulent_drift = vec2(sin(p.y * 8.2 + p.x * 3.0 + sim_time * 1.5),
		cos(p.x * 4.2 + p.y * 3.4 - sim_time * 2.0)) * (0.33 + impact * 0.36);
	float bubbles = bubble_pattern(vec2(p.x * 11.0 - sim_time * visual_flow * 0.55,
		(p.y - sim_time * 0.36) * 9.0) + wall_seed + turbulent_drift);
	if (quality > 0) {
		bubbles = max(bubbles, bubble_pattern(vec2(p.x * 24.8 + wall_seed - sim_time * visual_flow,
			(p.y - sim_time * 0.56) * 20.5) + turbulent_drift * 1.8) * 0.52);
	}
	bubbles *= submersion * exp(-max(wave_depth, 0.0) * 0.75) * motion * cluster * 0.74;

	float splash = bubble_pattern(vec2(p.x * 17.0 - sim_time * 1.7, (p.y + sim_time * 0.54) * 14.5)
		+ wall_seed) * smoothstep(0.24, 2.4, interaction.y) * (1.0 - submersion)
		* smoothstep(-0.42, -0.08, wave_depth) * patch * cluster * 0.48;
	float residual = mix(wet_marks[index], wet_marks[index + 1], fract(param)) - world_position.y;
	float rain_time = sim_time * mix(1.0, 0.18, reduced_motion);
	vec2 drop_cells = vec2(p.x * 21.0 + wall_seed, (p.y + rain_time * 0.042) * 15.0);
	vec2 drop = fract(drop_cells) - vec2(0.50, 0.56);
	vec2 drip_vec = drop * vec2(1.85, 0.64);
	float drip_dist = length(drip_vec);
	float drip = (1.0 - smoothstep(0.04, 0.17, drip_dist)) *
		step(0.81, cell_hash(floor(drop_cells))) * smoothstep(0.0, 0.53, residual) * (1.0 - submersion);
	vec2 drip_n = (drip_vec / max(drip_dist, 0.001)) * sin(clamp(drip_dist / 0.17, 0.0, 1.0) * 1.5707963) * drip;
	float run_column = cell_hash(vec2(floor(drop_cells.x * 0.68), wall_seed));
	float streak = 1.0 - smoothstep(0.035, 0.12,
		abs(fract(drop_cells.x * 0.68 + run_column * 0.21) - 0.51));
	streak *= smoothstep(0.68, 0.94, run_column) * (0.42 + 0.58 * sin(drop_cells.y * 0.071 + run_column * 9.4))
		* smoothstep(0.02, 0.85, residual) * (1.0 - submersion);

	// Heavier multi-scale running rain streaks with gravity wobble, bright bead heads, and analytical 2D normals.
	float active_rain = clamp(rain * 1.18 + wall_impact * 0.25, 0.0, 1.25);
	float wobble = sin(p.y * 6.5 + UV.x * 42.0 + wall_seed) * 0.16;
	float heavy_col = floor(UV.x * 78.0 + wobble * 0.22);
	float heavy_seed = cell_hash(vec2(heavy_col, wall_seed + 3.7));
	float heavy_x = fract(UV.x * 78.0 + wobble * 0.22);
	float heavy_speed = 0.22 + heavy_seed * 0.42;
	float heavy_phase = fract(UV.y * (2.2 + 4.4 * heavy_seed) - rain_time * heavy_speed + heavy_seed * 5.3);
	float heavy_wobble = (heavy_seed - 0.5) * 0.55 + sin(p.y * 9.0 + heavy_seed * 18.0) * 0.08;
	float heavy_signed_dx = heavy_x - (0.5 + heavy_wobble);
	float heavy_dx = abs(heavy_signed_dx);
	float heavy_active = step(0.46, heavy_seed);
	float heavy_trail = (1.0 - smoothstep(0.018, 0.068, heavy_dx))
		* smoothstep(0.32, 0.94, heavy_phase) * heavy_active;
	vec2 heavy_head_vec = vec2(heavy_signed_dx * 1.4, (heavy_phase - 0.94) * 5.5);
	float heavy_head_dist = length(heavy_head_vec);
	float heavy_head = (1.0 - smoothstep(0.015, 0.082, heavy_head_dist)) * heavy_active;
	vec2 heavy_head_n = (heavy_head_vec / max(heavy_head_dist, 0.001))
		* sin(clamp(heavy_head_dist / 0.082, 0.0, 1.0) * 1.5707963) * heavy_head;
	vec2 heavy_trail_n = vec2(clamp(heavy_signed_dx / 0.068, -1.0, 1.0), -0.15) * heavy_trail;

	float line_cell = floor(UV.x * 144.0);
	float seed_rain = cell_hash(vec2(line_cell, wall_seed + 9.0));
	float trail = fract(UV.y * (4.0 + 9.0 * seed_rain) - rain_time * (0.18 + seed_rain * 0.38) + seed_rain);
	float fine_signed_dx = fract(UV.x * 144.0) - seed_rain;
	float fine_line = (1.0 - smoothstep(0.020, 0.078, abs(fine_signed_dx)))
		* smoothstep(0.48, 0.92, trail) * step(0.54, seed_rain);
	vec2 fine_n = vec2(clamp(fine_signed_dx / 0.078, -1.0, 1.0), -0.10) * fine_line;

	float rain_line = (heavy_trail * 0.72 + heavy_head * 1.15 + fine_line * 0.65)
		* active_rain * (1.0 - submersion);
	float bead_dome = 0.0;
	vec2 bead_n = vec2(0.0);
	if (quality >= 2) {
		vec2 pane = UV * vec2(54.0, 23.0);
		vec2 cell = floor(pane);
		float bead_seed = cell_hash(cell + wall_seed);
		vec2 bead_center = vec2(0.18 + 0.63 * bead_seed, 0.19 + 0.58 * cell_hash(cell - wall_seed - 1.0));
		vec2 bead = (fract(pane) - bead_center) * vec2(1.8, 1.0);
		float life = fract(rain_time * (0.21 + 0.29 * bead_seed) + bead_seed * 12.67);
		float bead_env = smoothstep(0.05, 0.24, life) * (1.0 - smoothstep(0.73, 1.0, life))
			* smoothstep(0.66, 0.95, bead_seed);
		float ripple = 1.0 - smoothstep(0.032, 0.105, length(bead - vec2(0.020, -0.026)));
		rain_line += ripple * bead_env * active_rain * (1.0 - submersion) * 0.56;
		float bead_dist = length(bead);
		bead_dome = (1.0 - smoothstep(0.024, 0.115, bead_dist)) * bead_env;
		bead_n = (bead / max(bead_dist, 0.001)) * sin(clamp(bead_dist / 0.115, 0.0, 1.0) * 1.5707963) * bead_dome;
	}

	// Subtle lower-edge condensation mist along sill and cold waterline, wiped slightly by rivulets.
	float mist_noise = glass_noise(p * vec2(2.6, 3.2) + vec2(wall_seed, 0.0)) * 0.65
		+ glass_noise(p * vec2(7.4, 8.2) - vec2(0.0, wall_seed)) * 0.35;
	float sill_mist = (1.0 - smoothstep(0.0, 0.21, height_frac)) * (0.38 + 0.62 * mist_noise);
	float cold_mist = smoothstep(-0.32, -0.01, wave_depth) * (0.35 + 0.65 * mist_noise);
	float condensation = clamp(sill_mist * (0.26 + rain * 0.34) + cold_mist * 0.34, 0.0, 0.52)
		* (1.0 - submersion) * (1.0 - clamp(rain_line * 0.45, 0.0, 0.65));

	// Subtle warm interior reflection (bedside lamp + ceiling fixture) contrasting stormy dusk.
	vec3 lamp_pos = vec3(-2.48, window_floor + 0.82, -0.88);
	vec3 ceiling_pos = vec3(-0.50, window_floor + 2.74, 0.35);
	float lamp_falloff = exp(-length(world_position - lamp_pos) * 0.34);
	float ceiling_falloff = exp(-length(world_position - ceiling_pos) * 0.38);
	float warm_refl = (lamp_falloff * 0.68 + ceiling_falloff * 0.32)
		* (0.24 + 0.76 * graze) * (1.0 - submersion * 0.85);
	vec3 warm_tint = vec3(1.0, 0.74, 0.46);

	float bright = clamp(max(foam, bubbles * 0.82) + splash + drip * 0.18 + max(0.0, streak) * 0.14, 0.0, 0.94);
	vec3 dry_glaze = mix(vec3(0.42, 0.48, 0.50), warm_tint, clamp(warm_refl * 0.72, 0.0, 0.62));
	dry_glaze = mix(dry_glaze, vec3(0.62, 0.67, 0.68), condensation * 0.55);
	vec3 glaze = mix(dry_glaze, tint, submersion);

	bright = max(bright, clamp(rain_line * 0.36, 0.0, 0.62));
	alpha += rain_line * 0.16 + condensation * 0.16 + warm_refl * 0.075;
	vec3 highlight_color = mix(vec3(0.79, 0.85, 0.83), vec3(0.95, 0.84, 0.70),
		clamp(warm_refl * (1.0 - submersion) * 0.85, 0.0, 0.65));
	vec3 base_color = mix(glaze, highlight_color, bright);
	float final_alpha = min(0.95, alpha + bright * 0.58);

	// Analytical 2D raindrop normal-refraction sampling the scene behind dry glass.
	float dry_rain_mask = active_rain * (1.0 - submersion);
	float refract_motion = mix(1.0, 0.45, reduced_motion);
	vec2 refract_offset = (
		-heavy_head_n * 0.0135
		- heavy_trail_n * 0.0052
		- fine_n * 0.0026
		- bead_n * 0.0110
	) * dry_rain_mask * refract_motion
		- drip_n * 0.0060 * (1.0 - submersion) * refract_motion;
	float offset_len = length(refract_offset);
	if (offset_len > 0.016) {
		refract_offset *= 0.016 / offset_len;
	}
	// Concentrate stronger lens opacity on droplet bead heads; keep rivulet trails glassy and restrained
	// so transparent water behind the glass never shows dark city-bleed lines during crest approach.
	float wave_close = smoothstep(-3.8, -0.15, wave_depth) * (1.0 - submersion);
	float head_weight = clamp((heavy_head * 0.92 + bead_dome * 0.85) * dry_rain_mask
		+ drip * 0.60 * (1.0 - submersion), 0.0, 1.0);
	float trail_weight = clamp((heavy_trail * 0.42 + fine_line * 0.28) * dry_rain_mask, 0.0, 1.0);
	float refract_mask = clamp(max(head_weight, trail_weight) * (1.0 - wave_close * 0.55), 0.0, 1.0);
	if (refract_mask > 0.005) {
		vec2 sample_uv = clamp(SCREEN_UV + refract_offset, vec2(0.002), vec2(0.998));
		vec3 refracted = texture(screen_texture, sample_uv).rgb;
		float rim = clamp(length(heavy_head_n) * 0.82 + length(bead_n) * 0.72 + length(heavy_trail_n) * 0.28, 0.0, 1.0);
		// Subtle downward-facing lens caustic + crisp rim highlight catching sky and warm interior lamp
		float lower_caustic = clamp((heavy_head_n.y * 0.65 + bead_n.y * 0.55), 0.0, 1.0);
		vec3 drop_color = refracted * (1.06 + 0.14 * lower_caustic)
			+ highlight_color * (0.06 + 0.26 * rim + 0.12 * lower_caustic);
		float blend_w = clamp(head_weight * 0.78 + trail_weight * 0.46, 0.0, 0.82) * (1.0 - wave_close * 0.55);
		base_color = mix(base_color, drop_color, blend_w);
		float target_alpha = clamp(head_weight * 0.70 + trail_weight * 0.34 + rim * 0.18 * refract_mask, 0.0, 0.86)
			* (1.0 - wave_close * 0.45);
		final_alpha = max(final_alpha, target_alpha);
	}

	ALBEDO = base_color;
	ALPHA = final_alpha;
}
