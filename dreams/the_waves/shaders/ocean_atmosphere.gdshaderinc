uniform float cloud_coverage = 0.72;
uniform float cloud_time = 0.0;

float cloud_hash(vec2 cell) {
	vec3 hash = fract(vec3(cell.xyx) * 0.1031);
	hash += dot(hash, hash.yzx + 33.33);
	return fract((hash.x + hash.y) * hash.z);
}

float cloud_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(
		mix(cloud_hash(cell), cloud_hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(cloud_hash(cell + vec2(0.0, 1.0)), cloud_hash(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

vec3 horizon_color() {
	return mix(vec3(0.43, 0.56, 0.67), vec3(0.56, 0.65, 0.70), cloud_coverage);
}

vec3 ocean_sky(vec3 direction, bool soft_reflection) {
	float altitude = max(direction.y, 0.0);
	vec2 position_xz = direction.xz * 2.0 / (altitude + 0.16);
	vec2 lower = position_xz + vec2(0.029, -0.013) * cloud_time;
	vec2 upper = position_xz * 1.8 + vec2(0.013, 0.019) * cloud_time;
	float density = cloud_noise(lower) * 0.53 + cloud_noise(lower * 2.12) * 0.25;
	if (soft_reflection) {
		density += 0.11;
	} else {
		density += cloud_noise(upper * 2.5) * 0.15 + cloud_noise(upper * 5.0) * 0.07;
	}
	float coverage = smoothstep(0.68 - cloud_coverage * 0.50, 0.83 - cloud_coverage * 0.36, density);
	vec3 blue = vec3(0.26, 0.39, 0.51);
	vec3 gray = mix(vec3(0.32, 0.37, 0.43), vec3(0.71, 0.75, 0.77), density);
	float daylight = pow(max(dot(direction, normalize(vec3(-0.46, 0.54, -0.70))), 0.0), 8.0);
	vec3 zenith = mix(blue, gray, coverage) + daylight * vec3(0.20, 0.17, 0.12);
	return mix(horizon_color(), zenith, smoothstep(0.0, 0.24, altitude));
}
