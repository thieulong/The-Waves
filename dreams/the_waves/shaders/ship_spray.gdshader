shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float event_time;
uniform vec2 side_impact;
uniform float deck_wash;
uniform bool deck_film;
varying vec3 vessel_point;

float breakup(vec2 p) {
	return sin(p.x * 2.71 + 1.39 * sin(p.y * 1.89)) * sin(p.y * 2.22 + 0.81 * cos(p.x));
}

float droplet(vec2 p) {
	vec2 cell = floor(p);
	float offset = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	vec2 center = vec2(0.21 + offset * 0.52, 0.30 + fract(offset * 3.73) * 0.41);
	vec2 delta = (fract(p) - center) * vec2(1.44, 0.89);
	return (1.0 - smoothstep(0.03, 0.16 + offset * 0.18, length(delta))) * step(0.27, offset);
}

void vertex() {
	vessel_point = VERTEX;
	if (deck_film) {
		VERTEX.y += (0.017 + 0.012 * sin(VERTEX.z * 3.7 - event_time * 7.5)) * deck_wash;
	}
}

void fragment() {
	float along = vessel_point.z;
	float side = vessel_point.x < 0.0 ? side_impact.x : side_impact.y;
	float patches = 0.64 + 0.36 * breakup(vec2(along * 0.62 - event_time * 2.9, vessel_point.x * 0.86 + 1.7));
	float foam = smoothstep(0.31, 0.78,
		breakup(vec2(along * 3.22 - event_time * 9.0, vessel_point.y * 2.71 + vessel_point.x * 4.0)) * 0.56 + 0.41);
	if (deck_film) {
		float limit = 5.75 - deck_wash * (1.7 + patches);
		float extent = smoothstep(limit, limit + 0.46, abs(vessel_point.x));
		float tips = 1.0 - smoothstep(9.5, 15.7, abs(along));
		ALBEDO = mix(vec3(0.20, 0.31, 0.33), vec3(0.78, 0.85, 0.81), foam);
		float thin_ribbon = smoothstep(0.15, 0.82, breakup(vec2(along * 1.61 - event_time * 5.1, vessel_point.x * 8.9)));
		ALPHA = extent * tips * patches * deck_wash * (0.22 + foam * thin_ribbon * 0.43);
	} else {
		float spray_height = -2.7 + side * (2.85 + 1.9 * patches);
		float edge = smoothstep(-1.0, -0.15, spray_height - vessel_point.y);
		float bottom = smoothstep(-4.8, -3.0, vessel_point.y);
		float ends = 1.0 - smoothstep(15.0, 19.2, abs(along));
		vec2 droplets = vec2(along * 5.6 - event_time * 7.9, vessel_point.y * 7.7 - event_time * 11.0);
		float drop = max(droplet(droplets), droplet(droplets * 1.91 + 7.6) * 0.67);
		ALBEDO = mix(vec3(0.60, 0.73, 0.74), vec3(0.88, 0.91, 0.86), foam);
		ALPHA = side * ends * edge * bottom * patches * clamp(foam * 0.31 + drop * 0.63, 0.0, 0.75);
	}
}
