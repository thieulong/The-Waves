#[compute]
#version 450

layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;

layout(set = 0, binding = 0, rgba32f) uniform readonly image2D h0_in;
layout(set = 0, binding = 1, rgba32f) uniform writeonly image2D spec_h_dx_out;
layout(set = 0, binding = 2, rgba32f) uniform writeonly image2D spec_dz_out;

layout(push_constant, std430) uniform Params {
	float sim_time;
	float patch_size;
	float choppiness;
	float pad0;
} params;

const int N = 256;
const float TWO_PI = 6.28318530717958647692;
const float GRAVITY = 9.81;

vec2 cmul(vec2 a, vec2 b) {
	return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

void main() {
	ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
	if (coord.x >= N || coord.y >= N) {
		return;
	}

	if ((coord.x == 0 && coord.y == 0) || coord.x == (N / 2) || coord.y == (N / 2)) {
		imageStore(spec_h_dx_out, coord, vec4(0.0));
		imageStore(spec_dz_out, coord, vec4(0.0));
		return;
	}

	int nx = (coord.x < (N / 2)) ? coord.x : (coord.x - N);
	int ny = (coord.y < (N / 2)) ? coord.y : (coord.y - N);
	float dk = TWO_PI / max(params.patch_size, 1.0);
	vec2 k_vec = vec2(float(nx), float(ny)) * dk;
	float k_len = length(k_vec);

	float omega = sqrt(GRAVITY * k_len);
	float phase = omega * params.sim_time;
	float c = cos(phase);
	float s = sin(phase);
	vec2 exp_pos = vec2(c, s);
	vec2 exp_neg = vec2(c, -s);

	vec4 h0_data = imageLoad(h0_in, coord);
	vec2 h0_pos = h0_data.xy;
	vec2 h0_neg_conj = h0_data.zw;

	// Time-evolving Hermitian height spectrum h(k, t)
	vec2 h_kt = cmul(h0_pos, exp_pos) + cmul(h0_neg_conj, exp_neg);

	// Horizontal choppy displacement spectra: D(k, t) = -i * (k / |k|) * h(k, t)
	// Multiply complex (a + i b) by (-i) => (b - i a)
	vec2 neg_i_h = vec2(h_kt.y, -h_kt.x);
	vec2 k_norm = k_vec / max(k_len, 1e-6);
	vec2 dx_kt = neg_i_h * (k_norm.x * params.choppiness);
	vec2 dz_kt = neg_i_h * (k_norm.y * params.choppiness);

	imageStore(spec_h_dx_out, coord, vec4(h_kt, dx_kt));
	imageStore(spec_dz_out, coord, vec4(dz_kt, 0.0, 0.0));
}
