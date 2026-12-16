shader_type canvas_item;
render_mode unshaded;
#include "res://dreams/the_waves/shaders/ocean_waves.gdshaderinc"

void fragment() {
	float sample_index = floor(UV.x * 8.0);
	vec2 position_xz = vec2((sample_index - 3.0) * 6.1, (sample_index - 5.0) * 4.7);
	vec3 result = ocean_surface(position_xz * (sample_index < 4.0 ? 1.0 : 12.0));
	COLOR = vec4(result.x * 0.16 + 0.5, result.y * 0.65 + 0.5,
		result.z * 0.65 + 0.5, 1.0);
}
