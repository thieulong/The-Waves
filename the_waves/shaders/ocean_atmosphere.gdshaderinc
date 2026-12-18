uniform float cloud_coverage = 0.72;
uniform float evening;
uniform float cloud_time = 0.0;
uniform float storm_darkening = 0.0;
uniform float lightning_flash = 0.0;
uniform vec3 lightning_dir = vec3(0.0, 0.16, -1.0);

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

float cloud_fbm(vec2 point) {
	float value = 0.0;
	float weight = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		value += cloud_noise(point) * weight;
		point = rot * point * 2.06 + vec2(11.3, 7.1);
		weight *= 0.5;
	}
	return value;
}

vec3 afternoon_light_direction() {
	return normalize(vec3(-0.63, 0.19, -0.75));
}

vec3 horizon_color() {
	vec3 day_horizon = mix(vec3(0.24, 0.36, 0.45), vec3(0.30, 0.34, 0.39), cloud_coverage);
	// Stormy rainy dusk with a cool silver-slate horizon break so the distant wave wall silhouettes clearly.
	vec3 dusk_horizon = mix(vec3(0.16, 0.22, 0.28), vec3(0.20, 0.25, 0.30), cloud_coverage);
	vec3 base = mix(day_horizon, dusk_horizon, evening);
	vec3 flash_lift = vec3(0.22, 0.29, 0.39) * lightning_flash * evening;
	return base * (1.0 - storm_darkening * 0.34) + flash_lift;
}

vec3 ocean_sky(vec3 direction, bool soft_reflection) {
	float altitude = max(direction.y, 0.0);
	float storm = clamp(storm_darkening, 0.0, 1.0);
	vec2 position_xz = direction.xz * 1.45 / (altitude + 0.22);
	vec2 low = position_xz + vec2(0.036, -0.016) * cloud_time;
	vec2 high = position_xz * 1.62 + vec2(0.018, 0.022) * cloud_time;
	float larger = cloud_noise(low * vec2(1.18, 0.75));
	float density = larger * 0.54 + cloud_noise(low * 2.28 + larger * 1.15) * 0.26;
	if (soft_reflection) {
		density += 0.08;
	} else {
		density += cloud_fbm(high * 2.3 + vec2(larger * 0.9, -larger * 0.6)) * 0.22;
	}
	float effective_cover = clamp(cloud_coverage + storm * 0.12, 0.0, 1.0);
	float deck = smoothstep(0.66 - effective_cover * 0.68, 0.82 - effective_cover * 0.42, density);
	float thick = smoothstep(0.34, 0.82, density);
	float billow_ridge = smoothstep(0.54, 0.88, density);
	float daylight = pow(max(dot(direction, afternoon_light_direction()), 0.0), 11.0)
		* (1.0 - evening * 0.88) * (1.0 - storm * 0.55);

	vec3 day_blue = vec3(0.185, 0.273, 0.364);
	vec3 dusk_blue = vec3(0.048, 0.072, 0.108);
	vec3 blue = mix(day_blue, dusk_blue, evening) * (1.0 - storm * 0.42);

	vec3 day_underside = mix(vec3(0.34, 0.37, 0.405), vec3(0.108, 0.141, 0.185), thick);
	// Heavy rain-laden storm clouds: brooding charcoal-slate bases with faint steel-blue tops.
	vec3 dusk_underside = mix(vec3(0.155, 0.188, 0.228), vec3(0.036, 0.049, 0.068), thick);
	dusk_underside = mix(dusk_underside, vec3(0.022, 0.031, 0.045), billow_ridge * (0.45 + storm * 0.40));
	vec3 underside = mix(day_underside, dusk_underside, evening) * (1.0 - storm * 0.38);

	vec3 clouds = underside + daylight * (1.0 - thick * 0.78) * vec3(0.28, 0.212, 0.137);
	vec3 zenith = mix(blue + daylight * vec3(0.15, 0.108, 0.066), clouds, deck);

	// Faint silver horizon break under the storm ceiling to silhouette the distant approaching wave wall.
	float break_noise = cloud_noise(vec2(atan(direction.x, direction.z) * 2.8 + cloud_time * 0.015, 1.7));
	float horizon_band = exp(-pow((altitude - 0.032) / 0.048, 2.0)) * (0.72 + 0.48 * break_noise);
	vec3 silver_break = vec3(0.145, 0.182, 0.218) * evening * horizon_band * (1.0 - storm * 0.22);

	vec3 horizon = horizon_color() + daylight * vec3(0.07, 0.050, 0.032) + silver_break;
	vec3 sky = mix(horizon, zenith, smoothstep(0.0, 0.29, altitude));
	// Deepen the upper storm canopy directly overhead as the wave closes in.
	sky *= 1.0 - storm * 0.26 * smoothstep(0.08, 0.65, altitude);
	if (lightning_flash > 0.001) {
		// Distant sheet-lightning illuminating the storm cloud canopy from within and backlighting the horizon.
		vec3 flash_axis = normalize(lightning_dir);
		float angular = max(dot(direction, flash_axis), 0.0);
		float cloud_core = pow(angular, 9.0);
		float cloud_spread = pow(angular, 2.6);
		float cloud_scatter = smoothstep(0.20, 0.86, density) * (0.48 + 0.52 * (1.0 - thick * 0.42));
		float horizon_backlight = exp(-pow((altitude - 0.042) / 0.115, 2.0)) * (0.30 + 0.70 * cloud_spread);
		vec3 sheet_color = vec3(0.68, 0.82, 1.08);
		float reflection_scale = soft_reflection ? 0.62 : 1.0;
		sky += sheet_color * lightning_flash * evening * reflection_scale
			* (cloud_core * cloud_scatter * 1.48 + cloud_spread * cloud_scatter * 0.54 + horizon_backlight * 0.56);
	}
	return sky;
}
