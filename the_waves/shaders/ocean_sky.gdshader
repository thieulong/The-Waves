shader_type sky;
#include "res://the_waves/shaders/ocean_atmosphere.gdshaderinc"

void sky() {
	if (AT_CUBEMAP_PASS) {
		// Stable broad sky radiance for rough metals, wet pavement and wood.
		float altitude = smoothstep(-0.24, 0.67, EYEDIR.y);
		if (time_driver < 0.5) {
			float overcast_light = pow(max(dot(EYEDIR, vec3(-0.39, 0.54, -0.74)), 0.0), 4.0);
			float silver_rim = exp(-pow((max(EYEDIR.y, 0.0) - 0.04) / 0.11, 2.0)) * evening;
			vec3 zenith_radiance = mix(vec3(0.24, 0.29, 0.37), vec3(0.095, 0.122, 0.165), evening)
				* (1.0 - storm_darkening * 0.40);
			vec3 reflected_sky = mix(horizon_color() * 0.58, zenith_radiance, altitude);
			vec3 glow = mix(vec3(0.14, 0.17, 0.20), vec3(0.085, 0.110, 0.140), evening)
				* overcast_light * (1.0 - storm_darkening * 0.45);
			vec3 flash_radiance = vec3(0.24, 0.30, 0.40) * lightning_flash * evening
				* (0.35 + 0.65 * pow(max(dot(EYEDIR, normalize(lightning_dir)), 0.0), 3.0));
			COLOR = reflected_sky + glow + vec3(0.09, 0.115, 0.14) * silver_rim * (1.0 - storm_darkening * 0.25)
				+ flash_radiance;
		} else {
			float day_t = clamp(daylight_factor, 0.0, 1.0);
			float twi = clamp(twilight_factor, 0.0, 1.0);
			float storm = clamp(storm_darkening, 0.0, 1.0);
			vec3 light_axis = active_light_direction();
			float sky_lobe = pow(max(dot(EYEDIR, light_axis), 0.0), 4.0);
			vec3 night_z = vec3(0.025, 0.038, 0.062);
			vec3 dusk_z = vec3(0.095, 0.122, 0.165);
			vec3 day_z = mix(vec3(0.24, 0.38, 0.56), vec3(0.26, 0.30, 0.36), cloud_coverage);
			vec3 zenith_radiance = mix(night_z, day_z, smoothstep(0.04, 0.70, day_t));
			zenith_radiance = mix(zenith_radiance, dusk_z, twi * 0.68)
				* (1.0 - storm * 0.42 - weather_storm * 0.15);
			vec3 reflected_sky = mix(horizon_color() * 0.62, zenith_radiance, altitude);
			vec3 lobe_col = normalize(sun_dir).y > -0.02
				? mix(active_solar_color() * 0.28, vec3(0.14, 0.16, 0.19), cloud_coverage)
				: vec3(0.06, 0.09, 0.14);
			vec3 glow = lobe_col * sky_lobe * (1.0 - storm * 0.48);
			float silver_rim = exp(-pow((max(EYEDIR.y, 0.0) - 0.04) / 0.11, 2.0)) * twi * cloud_coverage;
			vec3 flash_radiance = vec3(0.26, 0.32, 0.44) * lightning_flash
				* (0.35 + 0.65 * pow(max(dot(EYEDIR, normalize(lightning_dir)), 0.0), 3.0));
			COLOR = reflected_sky + glow + vec3(0.09, 0.115, 0.14) * silver_rim * (1.0 - storm * 0.25)
				+ flash_radiance;
		}
	} else {
		COLOR = ocean_sky(EYEDIR, false);
	}
}
