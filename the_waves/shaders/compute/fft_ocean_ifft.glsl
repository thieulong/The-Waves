#[compute]
#version 450

// 256-point 1D Stockham auto-sort radix-2 IFFT in shared memory.
// Processes two complex channels packed in RGBA32F (xy and zw) simultaneously.
// Dispatch (1, 256, 1): horizontal pass (axis == 0) transforms rows;
// vertical pass (axis == 1) transforms columns.

layout(local_size_x = 256, local_size_y = 1, local_size_z = 1) in;

layout(set = 0, binding = 0, rgba32f) uniform readonly image2D src_tex;
layout(set = 0, binding = 1, rgba32f) uniform writeonly image2D dst_tex;

layout(push_constant, std430) uniform Params {
	int axis; // 0 = horizontal (X), 1 = vertical (Y)
	int pad0;
	int pad1;
	int pad2;
} params;

const int N = 256;
const int LOG2_N = 8;
const float TWO_PI = 6.28318530717958647692;

shared vec4 s_buf[2][N];

vec2 cmul(vec2 a, vec2 b) {
	return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

void main() {
	int j = int(gl_LocalInvocationID.x);
	int line = int(gl_WorkGroupID.y);
	ivec2 coord = (params.axis == 0) ? ivec2(j, line) : ivec2(line, j);

	s_buf[0][j] = imageLoad(src_tex, coord);
	barrier();

	int src_idx = 0;
	for (int stage = 0; stage < LOG2_N; ++stage) {
		int dst_idx = 1 - src_idx;
		int half_size = 1 << stage;
		int full_size = half_size << 1;
		int group = j / full_size;
		int k = j & (half_size - 1);
		bool is_upper = (j & (full_size - 1)) >= half_size;

		int idx_even = group * half_size + k;
		int idx_odd = idx_even + (N >> 1);

		// Positive sign for IFFT: exp(+i * 2*pi * k / full_size)
		float angle = TWO_PI * float(k) / float(full_size);
		vec2 tw = vec2(cos(angle), sin(angle));

		vec4 even_val = s_buf[src_idx][idx_even];
		vec4 odd_val = s_buf[src_idx][idx_odd];
		vec4 odd_tw = vec4(cmul(odd_val.xy, tw), cmul(odd_val.zw, tw));

		s_buf[dst_idx][j] = is_upper ? (even_val - odd_tw) : (even_val + odd_tw);
		barrier();
		src_idx = dst_idx;
	}

	// LOG2_N is 8 (even), so final result is in s_buf[0]
	imageStore(dst_tex, coord, s_buf[src_idx][j]);
}
