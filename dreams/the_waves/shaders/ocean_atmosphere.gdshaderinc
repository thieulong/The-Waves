uniform float cloud_coverage = 0.72;
uniform float evening;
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

vec3 afternoon_light_direction() {
	return normalize(vec3(-0.63, 0.19, -0.75));
}

vec3 horizon_color() {
	return mix(vec3(0.24, 0.36, 0.45), vec3(0.30, 0.34, 0.39), cloud_coverage) * (1.0 - evening * 0.29);
}

vec3 ocean_sky(vec3 direction, bool soft_reflection) {
	float altitude = max(direction.y, 0.0);
	vec2 position_xz = direction.xz * 1.5 / (altitude + 0.25);
	vec2 low = position_xz + vec2(0.030, -0.013) * cloud_time;
	vec2 high = position_xz * 1.56 + vec2(0.015, 0.019) * cloud_time;
	float larger = cloud_noise(low * vec2(1.18, 0.75));
	float density = larger * 0.64 + cloud_noise(low * 2.28 + larger) * 0.23;
	if (soft_reflection) {
		density += 0.065;
	} else {
		density += cloud_noise(high * 3.4) * 0.09 + cloud_noise(high * 6.3) * 0.04;
	}
	float deck = smoothstep(0.67 - cloud_coverage * 0.68, 0.82 - cloud_coverage * 0.42, density);
	float thick = smoothstep(0.39, 0.83, density);
	float daylight = pow(max(dot(direction, afternoon_light_direction()), 0.0), 11.0) * (1.0 - evening * 0.86);
	vec3 blue = vec3(0.185, 0.273, 0.364);
	vec3 underside = mix(vec3(0.34, 0.37, 0.405), vec3(0.108, 0.141, 0.185), thick);
	vec3 clouds = underside + daylight * (1.0 - thick * 0.76) * vec3(0.28, 0.212, 0.137);
	vec3 zenith = mix(blue + daylight * vec3(0.15, 0.108, 0.066), clouds, deck);
	vec3 horizon = horizon_color() + daylight * vec3(0.07, 0.050, 0.032);
	return mix(horizon, zenith, smoothstep(0.0, 0.27, altitude));
}
