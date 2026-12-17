shader_type canvas_item;
render_mode unshaded;
uniform float rain = 0.38;
uniform float exposure = 1.0;
uniform float sim_time;
uniform float wind = 0.68;
uniform float storm_intensity = 0.0;
uniform int quality = 1;

float drop_layer(vec2 pos, vec2 grid, float phase, float density) {
	vec2 grid_pos = pos * grid;
	vec2 cell = floor(grid_pos);
	vec2 uv = fract(grid_pos) - vec2(0.5, 0.41);
	float seed = fract(sin(dot(cell, vec2(39.321, 71.37))) * 13758.546);
	float strand = 1.0 - smoothstep(0.007, 0.044, abs(uv.x - (seed - 0.5) * 0.66));
	return strand * smoothstep(-0.40, -0.09, uv.y) * (1.0 - smoothstep(0.0, 0.35, uv.y))
		* step(0.72 - density * 0.42, seed) * (0.48 + 0.52 * sin(seed * 3.1 + phase));
}
void fragment() {
	float storm = clamp(storm_intensity, 0.0, 1.0);
	float effective_wind = wind + storm * 0.42;
	float effective_rain = clamp(rain * (1.0 + storm * 0.58), 0.0, 1.35);
	float fall_speed = 1.0 + storm * 0.48;
	vec2 p = UV;
	p.x -= p.y * (0.09 + effective_wind * 0.24);
	float first = drop_layer(p + vec2(-sim_time * (0.032 + storm * 0.035), -sim_time * 1.12 * fall_speed),
		vec2(92.0, 17.0), 0.0, effective_rain);
	float second = 0.0;
	if (quality > 0) {
		second = drop_layer(p + vec2(-sim_time * (0.016 + storm * 0.020), -sim_time * 0.84 * fall_speed),
			vec2(151.0, 26.0), 1.2, effective_rain);
	}
	float third = 0.0;
	if (quality > 1) {
		third = drop_layer(p + vec2(-sim_time * (0.048 + storm * 0.045), -sim_time * 1.48 * fall_speed),
			vec2(58.0, 11.0), 2.4, effective_rain * 0.85);
	}
	float streaks = (first * 0.26 + second * 0.16 + third * 0.18) * effective_rain;
	// Subtle blowing rain-mist veil across exposed decks as the storm peaks.
	float mist_veil = storm * 0.055 * smoothstep(0.0, 0.4, rain);
	vec3 rain_tint = mix(vec3(0.62, 0.73, 0.82), vec3(0.48, 0.58, 0.67), storm);
	COLOR = vec4(rain_tint, clamp((streaks + mist_veil) * exposure, 0.0, 0.72));
}
