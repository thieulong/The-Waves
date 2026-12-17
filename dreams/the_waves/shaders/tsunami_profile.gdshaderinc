uniform vec4 river_profile;
uniform bool tsunami_active = false;
uniform vec2 tsunami_direction = vec2(0.0, 1.0);
uniform vec4 tsunami_shape;
uniform vec4 tsunami_timing;
uniform float tsunami_recession;
uniform float tsunami_birth_seconds;

vec2 tsunami_ramp(float distance_along, float span) {
	float u = clamp(distance_along / span, 0.0, 1.0);
	return vec2(u * u * (3.0 - 2.0 * u), 6.0 * u * (1.0 - u) / span);
}

// Returns height displacement and its two world-space gradients.
vec3 sample_tsunami_profile(vec2 position_xz, float seconds) {
	float age = seconds - tsunami_timing.x;
	if (!tsunami_active || age <= 0.0) {
		return vec3(0.0);
	}
	vec2 cross = vec2(tsunami_direction.y, -tsunami_direction.x);
	float lateral = dot(cross, position_xz);
	float difference = tsunami_shape.x - tsunami_shape.y;
	float peak = tsunami_shape.x + difference * (0.17 * sin(lateral * 0.009)
		+ 0.08 * sin(lateral * 0.021));
	float peak_slope = difference * (0.00153 * cos(lateral * 0.009)
		+ 0.00168 * cos(lateral * 0.021));
	float bend = 16.0 * sin(lateral * 0.012) + 6.0 * sin(lateral * 0.031);
	float behind = bend - dot(tsunami_direction, position_xz) - tsunami_timing.y + tsunami_timing.z * age;
	float height;
	float derivative;
	float lateral_derivative = 0.0;
	if (behind < 0.0) {
		vec2 rise = tsunami_ramp(-behind, tsunami_shape.z);
		height = peak * (1.0 - rise.x);
		derivative = peak * rise.y;
		lateral_derivative = peak_slope * (1.0 - rise.x);
	} else if (behind < tsunami_shape.w) {
		vec2 shoulder = tsunami_ramp(behind, tsunami_shape.w);
		height = mix(peak, tsunami_shape.y, shoulder.x);
		derivative = (tsunami_shape.y - peak) * shoulder.y;
		lateral_derivative = peak_slope * (1.0 - shoulder.x);
	} else {
		float hold_end = tsunami_shape.w + tsunami_timing.z * tsunami_timing.w;
		vec2 fall = tsunami_ramp(behind - hold_end, tsunami_timing.z * tsunami_recession);
		height = tsunami_shape.y * (1.0 - fall.x);
		derivative = -tsunami_shape.y * fall.y;
	}
	float birth = tsunami_ramp(age, tsunami_birth_seconds).x;
	float bend_slope = 0.192 * cos(lateral * 0.012) + 0.186 * cos(lateral * 0.031);
	return vec3(height * birth, birth * (derivative * (bend_slope * cross - tsunami_direction) + lateral_derivative * cross));
}


vec2 routed_point(vec2 point) {
	if (river_profile.z <= 0.0 || point.y <= river_profile.y || point.y >= river_profile.y + river_profile.z) {
		return point;
	}
	float reach = point.y - river_profile.y;
	float phase = PI * reach / river_profile.z;
	float s = sin(phase);
	float across = point.x - (river_profile.x - river_profile.w * s);
	float width = 15.0 + 13.0 * s * s;
	float influence = (1.0 - smoothstep(width - 5.0, width + 52.0, abs(across)))
		* smoothstep(0.0, 65.0, reach) * (1.0 - smoothstep(river_profile.z - 63.0, river_profile.z, reach));
	float grade = PI * river_profile.w / river_profile.z;
	float path = reach + grade * grade * 0.25 * (reach + river_profile.z * sin(2.0 * phase) / TAU);
	float cross_grade = 0.42 + grade * cos(phase);
	return mix(point, vec2(river_profile.x, river_profile.y + path + across * cross_grade), influence);
}

vec3 tsunami_surface(vec2 point, float seconds) {
	vec2 routed = routed_point(point);
	vec3 value = sample_tsunami_profile(routed, seconds);
	if (any(notEqual(routed, point))) {
		vec2 x = (routed_point(point + vec2(0.125, 0.0)) - routed_point(point - vec2(0.125, 0.0))) * 4.0;
		vec2 z = (routed_point(point + vec2(0.0, 0.125)) - routed_point(point - vec2(0.0, 0.125))) * 4.0;
		value.yz = vec2(dot(value.yz, x), dot(value.yz, z));
	}
	return value;
}
