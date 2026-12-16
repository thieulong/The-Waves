shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform float roughness = 0.9;
uniform int detail_kind = 0;
varying vec3 local_point;

float surface_noise(vec3 cell) {
	cell = fract(cell * 0.1031);
	cell += dot(cell, cell.yzx + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 scale = vec3(32.0);
	float contrast = 0.10;
	if (detail_kind == 1) {
		scale = vec3(155.0, 14.0, 155.0);
		contrast = 0.31;
	} else if (detail_kind == 2) {
		scale = vec3(31.0, 6.0, 48.0);
		contrast = 0.22;
	} else if (detail_kind == 3) {
		scale = vec3(110.0);
		contrast = 0.17;
	}
	vec3 grain = local_point * scale;
	float filtered = 1.0 - smoothstep(0.40, 1.6, length(fwidth(grain)));
	float micro = (surface_noise(floor(grain)) - 0.5) * filtered;
	float coarse = sin(local_point.x * 8.2 + local_point.z * 3.4) * cos(local_point.z * 7.3) * 0.045;
	ALBEDO = base_color.rgb * (1.0 + micro * contrast + coarse);
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
}
