shader_type canvas_item;
render_mode unshaded;
uniform float rain = 0.38;
uniform float exposure = 1.0;
uniform float sim_time;
uniform float wind = 0.68;
uniform int quality = 1;

float drop_layer(vec2 pos, vec2 grid, float phase) {
	vec2 grid_pos = pos * grid;
	vec2 cell = floor(grid_pos);
	vec2 uv = fract(grid_pos) - vec2(0.5, 0.41);
	float seed = fract(sin(dot(cell, vec2(39.321, 71.37))) * 13758.546);
	float strand = 1.0 - smoothstep(0.008, 0.046, abs(uv.x - (seed - 0.5) * 0.66));
	return strand * smoothstep(-0.37, -0.09, uv.y) * (1.0 - smoothstep(0.0, 0.33, uv.y))
		* step(0.72 - rain * 0.34, seed) * (0.48 + 0.52 * sin(seed * 3.1 + phase));
}
void fragment() {
	vec2 p = UV;
	p.x -= p.y * (0.08 + wind * 0.20);
	float first = drop_layer(p + vec2(-sim_time * 0.027, -sim_time * 1.05), vec2(92.0, 19.0), 0.0);
	float second = 0.0;
	if (quality > 0) {
		second = drop_layer(p + vec2(-sim_time * 0.013, -sim_time * 0.79), vec2(151.0, 28.0), 1.2);
	}
	COLOR = vec4(0.66, 0.78, 0.86, (first * 0.26 + second * 0.15) * rain * exposure);
}
