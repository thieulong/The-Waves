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
	float micro = sin(along * 27.0 - simulation_time * 16.5 + across * 11.0) * 0.24;
	float foam = smoothstep(0.32, 0.80, ripple * 0.46 + curl * 0.52 + micro + 0.30)
		* max(contact, 0.34);
	float leading_lip = (1.0 - smoothstep(0.0, 0.65, abs(boundary))) * smoothstep(-0.35, 0.35, boundary + 0.25);
	foam = clamp(foam + leading_lip * (0.45 + contact * 0.42), 0.0, 1.0);
	float moving = smoothstep(-0.4, 0.78, boundary + curl * 0.42);
	float graze = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.08, 0.20, 0.22), vec3(0.75, 0.81, 0.78), foam);
	ROUGHNESS = 0.38 + 0.24 * foam;
	SPECULAR = 0.34;
	ALPHA = moving * overflow * (0.26 + graze * 0.26 + foam * 0.56);
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndotl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_vec = normalize(VIEW + LIGHT);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(half_vec, VIEW), 0.0, 1.0), 5.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float spec = min(pow(ndoth, 18.0) * fres * ndotl * SPECULAR_AMOUNT * 0.65, 0.10);
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
	} else {
		float spec = min(pow(ndoth, 42.0) * fres * ndotl * SPECULAR_AMOUNT * 1.4, 0.42);
		SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR;
	}
}
