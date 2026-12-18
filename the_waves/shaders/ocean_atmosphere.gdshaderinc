uniform float cloud_coverage = 0.72;
uniform float evening = 0.0;
uniform float cloud_time = 0.0;
uniform float storm_darkening = 0.0;
uniform float lightning_flash = 0.0;
uniform vec3 lightning_dir = vec3(0.0, 0.16, -1.0);
uniform float time_driver = 0.0;
uniform vec3 sun_dir = vec3(-0.934, 0.037, -0.355);
uniform vec3 moon_dir = vec3(0.55, 0.45, -0.70);
uniform float daylight_factor = 0.18;
uniform float twilight_factor = 0.65;
uniform float sky_clarity = 0.65;
uniform float weather_storm = 0.0;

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

vec3 active_solar_color() {
	float el = clamp(normalize(sun_dir).y, 0.0, 1.0);
	vec3 low_sun = vec3(1.0, 0.48, 0.20);
	vec3 golden_sun = vec3(1.0, 0.78, 0.50);
	vec3 noon_sun = vec3(1.0, 0.96, 0.90);
	vec3 warm = mix(low_sun, golden_sun, smoothstep(0.0, 0.22, el));
	return mix(warm, noon_sun, smoothstep(0.18, 0.55, el));
}

vec3 active_light_direction() {
	if (time_driver < 0.5) {
		return afternoon_light_direction();
	}
	vec3 s = normalize(sun_dir);
	vec3 m = normalize(moon_dir);
	return s.y > -0.02 ? s : m;
}

vec3 horizon_color() {
	float storm = clamp(storm_darkening, 0.0, 1.0);
	if (time_driver < 0.5) {
		vec3 day_horizon = mix(vec3(0.24, 0.36, 0.45), vec3(0.30, 0.34, 0.39), cloud_coverage);
		// Stormy rainy dusk with a cool silver-slate horizon break so the distant wave wall silhouettes clearly.
		vec3 dusk_horizon = mix(vec3(0.16, 0.22, 0.28), vec3(0.20, 0.25, 0.30), cloud_coverage);
		vec3 base = mix(day_horizon, dusk_horizon, evening);
		vec3 flash_lift = vec3(0.22, 0.29, 0.39) * lightning_flash * evening;
		return base * (1.0 - storm * 0.34) + flash_lift;
	}
	float day_t = clamp(daylight_factor, 0.0, 1.0);
	float twi = clamp(twilight_factor, 0.0, 1.0);
	float clarity_t = clamp(sky_clarity, 0.0, 1.0);
	float overcast = clamp(cloud_coverage, 0.0, 1.0);

	vec3 night_hor = mix(vec3(0.018, 0.028, 0.048), vec3(0.026, 0.035, 0.048), overcast);
	vec3 clear_dusk_hor = vec3(0.46, 0.31, 0.25);
	vec3 overcast_dusk_hor = vec3(0.19, 0.24, 0.29);
	vec3 dusk_hor = mix(clear_dusk_hor, overcast_dusk_hor, smoothstep(0.25, 0.85, overcast));
	vec3 clear_day_hor = mix(vec3(0.54, 0.68, 0.79), vec3(0.40, 0.59, 0.78), clarity_t);
	vec3 overcast_day_hor = vec3(0.34, 0.39, 0.45);
	vec3 day_hor = mix(clear_day_hor, overcast_day_hor, overcast);

	vec3 base = mix(night_hor, day_hor, smoothstep(0.04, 0.72, day_t));
	base = mix(base, dusk_hor, twi * (0.78 + 0.16 * overcast));
	// Misty clarity softens horizon toward cool-pale mist.
	vec3 mist_tint = mix(vec3(0.05, 0.07, 0.10), vec3(0.55, 0.62, 0.68), day_t);
	base = mix(base, mist_tint, (1.0 - clarity_t) * 0.26 * (1.0 - overcast * 0.35));
	vec3 flash_lift = vec3(0.24, 0.31, 0.44) * lightning_flash;
	return base * (1.0 - storm * 0.40 - weather_storm * 0.14) + flash_lift;
}

float night_stars(vec3 direction) {
	float phi = atan(direction.x, direction.z);
	float theta = asin(clamp(direction.y, -1.0, 1.0));
	vec2 star_uv = vec2(phi * 46.0, theta * 92.0);
	vec2 cell = floor(star_uv);
	vec2 local = fract(star_uv) - 0.5;
	float h1 = cloud_hash(cell + vec2(17.3, 41.7));
	float h2 = cloud_hash(cell + vec2(83.1, 19.4));
	float h3 = cloud_hash(cell + vec2(5.7, 97.2));
	if (h1 < 0.968) {
		return 0.0;
	}
	vec2 jitter = (vec2(h2, h3) - 0.5) * 0.62;
	float dist = length(local - jitter);
	float pinpoint = 1.0 - smoothstep(0.03, 0.14, dist);
	float mag = smoothstep(0.968, 0.999, h1);
	return pinpoint * (0.35 + 0.95 * mag);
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

	if (time_driver < 0.5) {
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

	// Dynamic 24-hour time-of-day & 4-mode weather atmosphere.
	float day_t = clamp(daylight_factor, 0.0, 1.0);
	float twi = clamp(twilight_factor, 0.0, 1.0);
	float night_t = clamp(1.0 - smoothstep(0.0, 0.24, day_t), 0.0, 1.0);
	float clarity_t = clamp(sky_clarity, 0.0, 1.0);
	vec3 sun_axis = normalize(sun_dir);
	vec3 moon_axis = normalize(moon_dir);
	vec3 sun_col = active_solar_color();
	float sun_dot = max(dot(direction, sun_axis), 0.0);
	float sun_above = smoothstep(-0.08, 0.05, sun_axis.y);
	float overcast_dim = 1.0 - effective_cover * 0.35;

	// Clear sky dome palette (Night -> Twilight -> High Noon).
	vec3 night_zenith = vec3(0.009, 0.016, 0.034);
	vec3 dusk_zenith = mix(vec3(0.052, 0.088, 0.165), vec3(0.044, 0.066, 0.098), effective_cover);
	vec3 day_zenith = mix(vec3(0.18, 0.36, 0.58), vec3(0.09, 0.28, 0.62), clarity_t);
	vec3 sky_dome = mix(night_zenith, day_zenith, smoothstep(0.04, 0.68, day_t));
	sky_dome = mix(sky_dome, dusk_zenith, twi * 0.72);
	sky_dome *= (1.0 - storm * 0.44 - weather_storm * 0.18);

	// Azimuthal sunrise/sunset horizon glow concentrated near the solar bearing.
	vec2 dir_h = normalize(direction.xz + vec2(0.0001));
	vec2 sun_h = normalize(sun_axis.xz + vec2(0.0001));
	float sun_az = pow(max(dot(dir_h, sun_h), 0.0), 2.5);
	float horizon_belt = exp(-pow(altitude / 0.22, 2.0));
	vec3 twilight_glow = sun_col * twi * sun_az * horizon_belt
		* (0.55 - effective_cover * 0.36) * (1.0 - storm * 0.55);

	// Cloud shading: bright sunlit puffs in Clear/Windy, brooding slate in Rainy/Severe, dark silhouettes at night.
	vec3 night_cloud = mix(vec3(0.022, 0.030, 0.044), vec3(0.008, 0.012, 0.020), thick);
	vec3 dusk_cloud = mix(vec3(0.165, 0.198, 0.238), vec3(0.036, 0.049, 0.068), thick);
	dusk_cloud = mix(dusk_cloud, vec3(0.020, 0.029, 0.043), billow_ridge * (0.45 + storm * 0.40));
	vec3 day_cloud_clear = mix(vec3(0.84, 0.88, 0.92), vec3(0.44, 0.50, 0.58), thick);
	vec3 day_cloud_storm = mix(vec3(0.30, 0.34, 0.39), vec3(0.11, 0.14, 0.18), thick);
	vec3 day_cloud = mix(day_cloud_clear, day_cloud_storm, smoothstep(0.35, 0.95, effective_cover));

	vec3 cloud_base = mix(night_cloud, day_cloud, smoothstep(0.04, 0.70, day_t));
	cloud_base = mix(cloud_base, dusk_cloud, twi * (0.42 + 0.52 * effective_cover));
	cloud_base = mix(cloud_base, cloud_base * 0.56, weather_storm * (0.45 + 0.55 * billow_ridge));
	cloud_base *= (1.0 - storm * 0.40);

	// Solar silver-lining / forward scattering on cloud edges.
	float silver_lining = pow(sun_dot, 8.0) * (1.0 - thick * 0.76) * sun_above * (1.0 - storm * 0.55);
	vec3 clouds = cloud_base + sun_col * silver_lining * mix(0.45, 0.22, effective_cover);

	// Crisp procedural stars in clear night sky patches.
	if (!soft_reflection && night_t > 0.02 && altitude > 0.03) {
		float star_mask = (1.0 - deck * 0.92) * night_t * smoothstep(0.03, 0.20, altitude)
			* (0.45 + 0.55 * clarity_t) * (1.0 - storm * 0.85);
		sky_dome += vec3(0.82, 0.89, 1.0) * night_stars(direction) * star_mask * 0.85;
	}

	// Real Sun disc + solar corona + Mie atmospheric halo.
	float cloud_trans = clamp(1.0 - deck * (0.64 + 0.34 * thick), 0.0, 1.0);
	vec3 solar_radiance = vec3(0.0);
	if (sun_above > 0.001) {
		float mie_broad = pow(sun_dot, 6.0) * 0.16 * (0.55 + 0.45 * (1.0 - clarity_t));
		float mie_inner = pow(sun_dot, 48.0) * 0.42 * (0.35 + 0.65 * cloud_trans);
		float corona = pow(sun_dot, 220.0) * 1.10 * cloud_trans;
		float disc = soft_reflection ? 0.0 : smoothstep(0.99925, 0.99972, sun_dot) * 4.2 * cloud_trans;
		float vis = sun_above * (1.0 - storm * 0.68) * smoothstep(-0.02, 0.015, direction.y);
		solar_radiance = sun_col * (mie_broad * overcast_dim + mie_inner + corona + disc) * vis;
	}

	// Moon disc + subtle cool lunar halo at night.
	vec3 lunar_radiance = vec3(0.0);
	if (night_t > 0.02 && moon_axis.y > -0.02) {
		float moon_dot = max(dot(direction, moon_axis), 0.0);
		float moon_vis = night_t * smoothstep(-0.02, 0.06, moon_axis.y) * (1.0 - storm * 0.72);
		float moon_halo = pow(moon_dot, 34.0) * 0.14 * (1.0 - deck * 0.72);
		float moon_disc = soft_reflection ? 0.0 : smoothstep(0.99945, 0.99980, moon_dot) * 1.35 * (1.0 - deck * 0.92);
		lunar_radiance = vec3(0.76, 0.85, 0.98) * (moon_halo + moon_disc) * moon_vis;
	}

	vec3 zenith = mix(sky_dome, clouds, deck);

	// Faint silver horizon break under overcast dusk ceilings so distant wave walls silhouette cleanly.
	float break_noise = cloud_noise(vec2(atan(direction.x, direction.z) * 2.8 + cloud_time * 0.015, 1.7));
	float horizon_band = exp(-pow((altitude - 0.032) / 0.048, 2.0)) * (0.72 + 0.48 * break_noise);
	vec3 silver_break = vec3(0.145, 0.182, 0.218) * twi * effective_cover * horizon_band * (1.0 - storm * 0.22);

	vec3 horizon = horizon_color() + twilight_glow + silver_break;
	float horizon_blend = smoothstep(0.0, mix(0.36, 0.22, clarity_t), altitude);
	vec3 sky = mix(horizon, zenith, horizon_blend) + solar_radiance + lunar_radiance;

	// Deepen the upper storm canopy directly overhead as the wave closes in.
	sky *= 1.0 - storm * 0.28 * smoothstep(0.08, 0.65, altitude);

	if (lightning_flash > 0.001) {
		// Sheet-lightning illuminating the storm canopy + localized bolt-glow discharge core.
		vec3 flash_axis = normalize(lightning_dir);
		float angular = max(dot(direction, flash_axis), 0.0);
		float cloud_core = pow(angular, 9.0);
		float cloud_spread = pow(angular, 2.6);
		float bolt_core = pow(angular, 54.0);
		float az_diff = abs(atan(direction.x, direction.z) - atan(flash_axis.x, flash_axis.z));
		az_diff = min(az_diff, 6.2831853 - az_diff);
		float bolt_streak = exp(-pow(az_diff / 0.018, 2.0))
			* smoothstep(0.0, 0.03, altitude) * (1.0 - smoothstep(0.16, 0.34, altitude))
			* smoothstep(0.28, 0.78, lightning_flash);
		float cloud_scatter = smoothstep(0.18, 0.86, density) * (0.48 + 0.52 * (1.0 - thick * 0.42));
		float horizon_backlight = exp(-pow((altitude - 0.042) / 0.115, 2.0)) * (0.30 + 0.70 * cloud_spread);
		vec3 sheet_color = vec3(0.72, 0.85, 1.15);
		float reflection_scale = soft_reflection ? 0.62 : 1.0;
		sky += sheet_color * lightning_flash * reflection_scale
			* (cloud_core * cloud_scatter * 1.48 + cloud_spread * cloud_scatter * 0.54
				+ horizon_backlight * 0.56 + bolt_core * 1.85 + bolt_streak * (soft_reflection ? 0.25 : 2.2));
	}
	return sky;
}
