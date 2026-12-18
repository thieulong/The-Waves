shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float event_time;
uniform float deck_wash;
uniform vec2 deck_current;
varying vec3 vessel_point;

float breakup(vec2 p) {
	return sin(p.x * 2.71 + 1.39 * sin(p.y * 1.89)) * sin(p.y * 2.22 + 0.81 * cos(p.x));
}

void vertex() {
	vessel_point = VERTEX;
	VERTEX.y += (0.017 + 0.012 * sin(VERTEX.z * 3.7 - event_time * 7.5)) * deck_wash;
}

void fragment() {
	vec2 flow = normalize(deck_current + vec2(0.001, 0.01));
	float along = vessel_point.z;
	vec2 moving = vessel_point.xz - flow * event_time * 0.72;
	float patches = smoothstep(0.08, 0.92, 0.57 + 0.40 * breakup(moving * vec2(0.86, 0.62)));
	float foam = smoothstep(0.38, 0.82, breakup(moving * vec2(4.0, 3.22)) * 0.39
		+ breakup(moving * vec2(9.1, 4.45) + vec2(2.1)) * 0.21 + 0.42);
	float limit = 6.58 - deck_wash * (1.7 + patches);
	float extent = smoothstep(limit, limit + 0.52, abs(vessel_point.x));
	float tips = smoothstep(-18.8, -14.0, along) * (1.0 - smoothstep(11.0, 15.8, along));
	ALBEDO = mix(vec3(0.082, 0.165, 0.175), vec3(0.76, 0.84, 0.81), foam);
	EMISSION = ALBEDO * 0.14;
	ROUGHNESS = mix(0.18, 0.62, foam);
	SPECULAR = 0.52;
	ALPHA = extent * tips * patches * deck_wash * (0.22 + foam * 0.58);
}
