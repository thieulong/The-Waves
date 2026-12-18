#[compute]
#version 450

layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;

layout(set = 0, binding = 0, rgba32f) uniform readonly image2D spatial_h_dx;
layout(set = 0, binding = 1, rgba32f) uniform readonly image2D spatial_dz;
layout(set = 0, binding = 2, rgba16f) uniform writeonly image2D displacement_out;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image2D normal_out;

layout(push_constant, std430) uniform Params {
	float patch_size;
	float foam_bias;
	float foam_scale;
	float pad0;
} params;

const int N = 256;
const int MASK = 255;

vec3 sample_disp(ivec2 c) {
	ivec2 w = ivec2(c.x & MASK, c.y & MASK);
	vec4 h_dx = imageLoad(spatial_h_dx, w);
	vec4 dz_v = imageLoad(spatial_dz, w);
	// h_dx.x = real(dy), h_dx.z = real(dx), dz_v.x = real(dz)
	return vec3(h_dx.z, h_dx.x, dz_v.x);
}

void main() {
	ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
	if (coord.x >= N || coord.y >= N) {
		return;
	}

	vec3 center = sample_disp(coord);
	vec3 left = sample_disp(coord + ivec2(-1, 0));
	vec3 right = sample_disp(coord + ivec2(1, 0));
	vec3 up = sample_disp(coord + ivec2(0, -1));
	vec3 down = sample_disp(coord + ivec2(0, 1));

	float cell_size = max(params.patch_size / float(N), 1e-4);
	float inv_2d = 0.5 / cell_size;

	vec3 d_dx = (right - left) * inv_2d;
	vec3 d_dz = (down - up) * inv_2d;

	// Surface tangent vectors for displaced grid P(x, z) = (x + dx, dy, z + dz)
	vec3 tx = vec3(1.0 + d_dx.x, d_dx.y, d_dx.z);
	vec3 tz = vec3(d_dz.x, d_dz.y, 1.0 + d_dz.z);
	vec3 n = normalize(cross(tz, tx));
	if (n.y < 0.05) {
		n = normalize(vec3(n.x, 0.05, n.z));
	}

	// Horizontal displacement Jacobian determinant
	float jxx = 1.0 + d_dx.x;
	float jzz = 1.0 + d_dz.z;
	float jxz = d_dz.x;
	float jzx = d_dx.z;
	float jacobian = jxx * jzz - jxz * jzx;

	float jacobian_foam = clamp((params.foam_bias - jacobian) * params.foam_scale, 0.0, 1.0);
	float slope_mag = sqrt(max(0.0, 1.0 - n.y * n.y));
	float folding = clamp((1.0 - jacobian) * 0.72, 0.0, 1.0);
	float steepness = clamp(max(slope_mag, folding), 0.0, 1.0);

	imageStore(displacement_out, coord, vec4(center.x, center.y, center.z, jacobian_foam));
	imageStore(normal_out, coord, vec4(n.x, n.y, n.z, steepness));
}
