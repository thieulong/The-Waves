shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform float roughness = 0.9;
uniform int detail_kind = 0;
varying vec3 local_point;

float studio_hash(vec3 cell) {
	cell = fract(cell * 0.1031);
	cell += dot(cell, cell.yzx + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

float studio_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 u = smoothstep(vec3(0.0), vec3(1.0), fract(point));
	vec4 lower = vec4(studio_hash(cell), studio_hash(cell + vec3(1, 0, 0)),
		studio_hash(cell + vec3(0, 1, 0)), studio_hash(cell + vec3(1, 1, 0)));
	vec4 upper = vec4(studio_hash(cell + vec3(0, 0, 1)), studio_hash(cell + vec3(1, 0, 1)),
		studio_hash(cell + vec3(0, 1, 1)), studio_hash(cell + vec3(1, 1, 1)));
	vec4 layer = mix(lower, upper, u.z);
	return mix(mix(layer.x, layer.y, u.x), mix(layer.z, layer.w, u.x), u.y);
}

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 scale = vec3(9.0);
	float contrast = 0.038;
	if (detail_kind == 1) {
		scale = vec3(67.0, 13.0, 70.0);
		contrast = 0.16;
	} else if (detail_kind == 2) {
		scale = vec3(26.0, 2.1, 31.0);
		contrast = 0.14;
	} else if (detail_kind == 3) {
		scale = vec3(47.0);
		contrast = 0.065;
	}
	vec3 grain = local_point * scale;
	float band_limit = 1.0 - smoothstep(0.27, 1.02, length(fwidth(grain)));
	float micro = (studio_noise(grain) - 0.5) * band_limit;
	float coarse = (studio_noise(local_point * 4.0) - 0.5) * 0.042;
	ALBEDO = base_color.rgb * (1.0 + micro * contrast + coarse);
	ROUGHNESS = roughness;
	SPECULAR = 0.23;
}
