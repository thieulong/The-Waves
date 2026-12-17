shader_type sky;
#include "res://dreams/the_waves/shaders/ocean_atmosphere.gdshaderinc"

void sky() {
	if (AT_CUBEMAP_PASS) {
		// Stable broad sky radiance for rough metals, wet pavement and wood.
		float altitude = smoothstep(-0.24, 0.67, EYEDIR.y);
		float overcast_light = pow(max(dot(EYEDIR, vec3(-0.39, 0.54, -0.74)), 0.0), 4.0);
		vec3 reflected_sky = mix(horizon_color() * 0.51, vec3(0.24, 0.29, 0.37), altitude);
		COLOR = reflected_sky + vec3(0.14, 0.17, 0.20) * overcast_light;
	} else {
		COLOR = ocean_sky(EYEDIR, false);
	}
}
