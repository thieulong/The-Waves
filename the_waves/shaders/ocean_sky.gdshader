shader_type sky;
#include "res://the_waves/shaders/ocean_atmosphere.gdshaderinc"

void sky() {
	if (AT_CUBEMAP_PASS) {
		// Stable broad sky radiance for rough metals, wet pavement and wood.
		float altitude = smoothstep(-0.24, 0.67, EYEDIR.y);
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
		COLOR = ocean_sky(EYEDIR, false);
	}
}
