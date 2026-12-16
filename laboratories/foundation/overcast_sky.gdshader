shader_type sky;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 blend = fract(position);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec2 cloud_position = EYEDIR.xz * 3.0 / (altitude + 0.28);
	float cloud = cloud_noise(cloud_position) * 0.65
		+ cloud_noise(cloud_position * 2.16) * 0.25
		+ cloud_noise(cloud_position * 4.41) * 0.10;
	vec3 haze = vec3(0.62, 0.67, 0.71);
	vec3 upper_sky = mix(vec3(0.34, 0.40, 0.46), vec3(0.62, 0.66, 0.69), cloud);
	COLOR = mix(haze, upper_sky, smoothstep(0.0, 0.40, altitude));
}
