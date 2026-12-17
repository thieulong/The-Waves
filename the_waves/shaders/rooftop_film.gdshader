shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;

uniform vec2 footprint;
uniform vec4 access_opening;
uniform vec2 flow = vec2(0.0, 1.0);
uniform float simulation_time;
uniform float overflow;
uniform float contact;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
	float along = dot(point, flow);
	float across = dot(point, vec2(flow.y, -flow.x));
	VERTEX.y += overflow * (0.023 + 0.011 * sin(along * 4.5 - simulation_time * 4.2 + sin(across * 1.8)));
}

void fragment() {
	if (all(greaterThan(point, access_opening.xy)) && all(lessThan(point, access_opening.zw))) {
		discard;
	}
	vec2 right = vec2(flow.y, -flow.x);
	float along = dot(point, flow);
	float across = dot(point, right);
	float front = -(abs(flow.x) * footprint.x + abs(flow.y) * footprint.y);
	float fingers = 1.1 + overflow * (5.9 + 1.9 * sin(across * 0.85));
	float boundary = fingers - (along - front);
	float ripple = sin(along * 13.2 - simulation_time * 11.0 + 1.3 * sin(across * 5.2))
		* cos(across * 9.1 - along * 3.5);
	float curl = sin(across * 2.4 + sin(along * 2.4) - simulation_time * 3.6);
	float foam = smoothstep(0.38, 0.83, ripple * 0.46 + curl * 0.52 + 0.29)
		* max(contact, 0.29);
	float moving = smoothstep(-0.4, 0.78, boundary + curl * 0.42);
	float graze = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.11, 0.24, 0.25), vec3(0.71, 0.77, 0.73), foam);
	ROUGHNESS = 0.37 + 0.23 * foam;
	SPECULAR = 0.35;
	ALPHA = moving * overflow * (0.22 + graze * 0.24 + foam * 0.53);
}
