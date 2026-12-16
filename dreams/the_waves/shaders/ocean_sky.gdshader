shader_type sky;
#include "res://dreams/the_waves/shaders/ocean_atmosphere.gdshaderinc"

void sky() {
	COLOR = horizon_color();
	if (!AT_CUBEMAP_PASS) {
		COLOR = ocean_sky(EYEDIR, false);
	}
}
