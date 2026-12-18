shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float event_time;
uniform float deck_wash;
uniform vec2 deck_current;
varying vec3 vessel_point;

float hash21(vec2 p) {
	vec3 m = fract(vec3(p.xyx) * 0.1031);
	m += dot(m, m.yzx + 33.33);
	return fract((m.x + m.y) * m.z);
}

float deck_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float deck_fbm(vec2 p) {
	float v = deck_noise(p) * 0.58;
	v += deck_noise(p * 2.13 + vec2(7.4, 13.1)) * 0.28;
	v += deck_noise(p * 4.41 + vec2(19.2, 3.7)) * 0.14;
	return v;
}

float wash_ripple_height(vec2 p, float t) {
	float h = sin(p.x * 4.2 + p.y * 1.9 - t * 6.4) * 0.45;
	h += cos(p.x * 8.6 - p.y * 5.2 + t * 8.1) * 0.30;
	h += (deck_noise(p * 3.8 - vec2(t * 2.4, t * 1.1)) - 0.5) * 0.50;
	return h;
}

void vertex() {
	vessel_point = VERTEX;
	float edge_weight = smoothstep(2.2, 6.8, abs(VERTEX.x));
	float swell = sin(VERTEX.z * 3.4 - event_time * 7.2) * 0.014
		+ cos(VERTEX.x * 2.8 + VERTEX.z * 1.6 - event_time * 5.6) * 0.010;
	VERTEX.y += (0.016 + swell) * deck_wash * (0.45 + 0.55 * edge_weight);
}

void fragment() {
	float wash = clamp(deck_wash, 0.0, 1.25);
	vec2 flow = normalize(deck_current + vec2(0.001, 0.01));
	vec2 across = vec2(-flow.y, flow.x);
	float along = vessel_point.z;
	float lateral_sign = sign(vessel_point.x);

	// Advect coordinates along deck current and inward from the broadside gunwales.
	vec2 inflow = normalize(mix(flow, vec2(-lateral_sign, flow.y * 0.35), 0.55));
	vec2 moving = vessel_point.xz - inflow * event_time * (1.25 + wash * 0.65);

	// Domain-warped wash sheet patches so water surges unevenly over the 2K oak planks.
	vec2 warp = vec2(
		deck_noise(moving * 0.55 + vec2(2.3, 6.1)),
		deck_noise(moving * 0.55 + vec2(14.7, 9.2))
	) - 0.5;
	float sheet_noise = deck_fbm(moving * vec2(0.75, 0.52) + warp * 0.85);
	float patches = smoothstep(0.12, 0.88, 0.34 + sheet_noise * 0.86);

	// Extent from port/starboard gunwales inward toward the deck centerline, with noisy organic tongues.
	float tongue_shift = (sheet_noise - 0.5) * 1.45;
	float limit = 6.52 - wash * (1.85 + patches * 1.15) + tongue_shift;
	float extent = smoothstep(limit, limit + 0.56, abs(vessel_point.x));
	float tips = smoothstep(-18.8, -13.6, along) * (1.0 - smoothstep(10.8, 15.6, along));

	// Turbulent aerated foam ribbons (domain-warped ridged seafoam web).
	vec2 ribbon_uv = vec2(
		dot(moving, inflow) * 1.35,
		dot(moving, across) * 3.10
	) + warp * 1.35;
	float ridge_a = 1.0 - abs(deck_fbm(ribbon_uv * 1.55) * 2.0 - 1.0);
	float ridge_b = 1.0 - abs(deck_noise(ribbon_uv * 3.85 + vec2(ridge_a * 1.4, -event_time * 0.9)) * 2.0 - 1.0);
	float foam_ribbons = smoothstep(0.50, 0.88, pow(ridge_a, 2.1) * 0.68 + pow(ridge_b, 2.2) * 0.48);

	// Churning lateral surge streaks rushing broadside across the oak planks.
	vec2 streak_uv = vec2(vessel_point.x * 0.95 + lateral_sign * event_time * 2.8,
		vessel_point.z * 4.4 - flow.y * event_time * 1.4) + warp * 0.95;
	float surge_streak = pow(clamp(1.0 - abs(deck_noise(streak_uv) * 2.0 - 1.0), 0.0, 1.0), 2.5)
		* smoothstep(0.36, 0.84, deck_noise(streak_uv * 0.45 + vec2(4.1, -2.7)));

	// Bright lacy leading-edge froth lip where the surging water tongue curls over the deck.
	float leading_edge = smoothstep(limit - 0.08, limit + 0.24, abs(vessel_point.x))
		* (1.0 - smoothstep(limit + 0.24, limit + 0.74, abs(vessel_point.x)))
		* (0.55 + 0.45 * deck_noise(moving * 5.2));

	float foam = clamp(foam_ribbons * 0.80 + surge_streak * 0.58 + leading_edge * 0.78, 0.0, 1.0);
	float gunwale_churn = smoothstep(5.4, 6.9, abs(vessel_point.x)) * 0.42;
	foam = clamp(foam + gunwale_churn * (0.45 + 0.55 * ridge_b), 0.0, 1.0);

	// Analytical surface normal perturbation for realistic wet specular sheen across the wash.
	float eps = 0.04;
	float h0 = wash_ripple_height(moving, event_time);
	float hx = wash_ripple_height(moving + vec2(eps, 0.0), event_time);
	float hz = wash_ripple_height(moving + vec2(0.0, eps), event_time);
	vec2 grad = vec2(hx - h0, hz - h0) / eps;
	float bump_strength = mix(0.20, 0.04, foam) * clamp(wash, 0.2, 1.0);
	vec3 local_normal = normalize(vec3(-grad.x * bump_strength, 1.0, -grad.y * bump_strength));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(local_normal, 0.0)).xyz);

	// Murky Beer-Lambert river-bore emerald-slate water body + bright aerated whitewater foam.
	float water_depth_proxy = clamp(extent * patches * wash, 0.0, 1.0);
	vec3 water_body = mix(vec3(0.026, 0.072, 0.076), vec3(0.010, 0.036, 0.042), water_depth_proxy);
	vec3 foam_color = vec3(0.84, 0.90, 0.88);
	vec3 color = mix(water_body, foam_color, foam);

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.2);
	ALBEDO = color;
	EMISSION = mix(water_body * 0.10, foam_color * 0.16, foam) + vec3(0.14, 0.18, 0.19) * fresnel * (1.0 - foam * 0.65);
	ROUGHNESS = mix(0.07, 0.64, foam);
	SPECULAR = mix(0.78, 0.28, foam);
	CLEARCOAT = (1.0 - foam * 0.82) * 0.72;
	CLEARCOAT_ROUGHNESS = 0.08;
	ALPHA = clamp(extent * tips * patches * wash * (0.28 + foam * 0.62 + fresnel * 0.22), 0.0, 0.92);
}
