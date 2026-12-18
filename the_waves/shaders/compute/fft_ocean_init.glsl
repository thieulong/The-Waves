#[compute]
#version 450

layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;

layout(set = 0, binding = 0, rgba32f) uniform writeonly image2D h0_out;

layout(push_constant, std430) uniform Params {
	float patch_size;
	float wind;
	float swell;
	float weather_mode;
	float wind_dir_x;
	float wind_dir_z;
	float pad0;
	float pad1;
} params;

const int N = 256;
const float PI = 3.14159265358979323846;
const float TWO_PI = 6.28318530717958647692;
const float GRAVITY = 9.81;

// Deterministic integer hash -> [0, 1)
float hash_u32(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return float(x & 0x00ffffffu) / float(0x01000000u);
}

vec2 gaussian_pair(ivec2 coord, uint seed) {
	uint h1 = uint(coord.x * 73856093) ^ uint(coord.y * 19349663) ^ (seed * 83492791u);
	uint h2 = h1 ^ 0x9e3779b9u;
	float u1 = max(hash_u32(h1), 1e-6);
	float u2 = hash_u32(h2);
	float r = sqrt(-2.0 * log(u1));
	float theta = TWO_PI * u2;
	return vec2(r * cos(theta), r * sin(theta));
}

// JONSWAP + directional spreading 2D wave spectrum Psi(k)
float jonswap_spectrum(vec2 k_vec, float u10, float fetch, vec2 wind_dir, float swell_scale) {
	float k_len = length(k_vec);
	if (k_len < 1e-5) {
		return 0.0;
	}

	float omega = sqrt(GRAVITY * k_len);
	float alpha = 0.076 * pow((u10 * u10) / (fetch * GRAVITY), 0.22);
	float omega_p = 22.0 * pow((GRAVITY * GRAVITY) / (u10 * fetch), 1.0 / 3.0);

	float sigma = (omega <= omega_p) ? 0.07 : 0.09;
	float r_exp = exp(-0.5 * pow((omega - omega_p) / max(sigma * omega_p, 1e-5), 2.0));
	float gamma_factor = pow(3.3, r_exp);

	float pm = (alpha * GRAVITY * GRAVITY) / pow(omega, 5.0)
		* exp(-1.25 * pow(omega_p / max(omega, 1e-5), 4.0));
	float s_omega = pm * gamma_factor;

	// Convert 1D S(omega) to 2D Psi(k) via deep-water dispersion Jacobian (d_omega / dk) / k
	float d_omega_dk = GRAVITY / (2.0 * omega);
	float omni = s_omega * d_omega_dk / k_len;

	// Directional spreading: wind-aligned swell + modest cross-sea energy
	vec2 k_dir = k_vec / k_len;
	float cos_theta = dot(k_dir, wind_dir);
	float forward_spread = pow(max(0.0, cos_theta), 4.0);
	float backward_spread = 0.08 * pow(max(0.0, -cos_theta), 2.0);
	float cross_spread = 0.14 * (1.0 - abs(cos_theta));
	float directional = (forward_spread + backward_spread + cross_spread) / PI;

	// Short-wave capillary damping to prevent sub-texel aliasing
	float damping = exp(-k_len * k_len * 0.018);

	return omni * directional * damping * swell_scale * swell_scale;
}

vec2 compute_h0(ivec2 idx, float u10, float fetch, vec2 wind_dir, float swell_scale) {
	// Zero out DC and Nyquist frequencies for strict Hermitian symmetry and zero mean
	if ((idx.x == 0 && idx.y == 0) || idx.x == (N / 2) || idx.y == (N / 2)) {
		return vec2(0.0);
	}
	int nx = (idx.x < (N / 2)) ? idx.x : (idx.x - N);
	int ny = (idx.y < (N / 2)) ? idx.y : (idx.y - N);
	float dk = TWO_PI / max(params.patch_size, 1.0);
	vec2 k_vec = vec2(float(nx), float(ny)) * dk;

	float psi = jonswap_spectrum(k_vec, u10, fetch, wind_dir, swell_scale);
	float amp = sqrt(max(psi, 0.0) * dk * dk) * 0.70710678;
	vec2 xi = gaussian_pair(idx, 1337u);
	return xi * amp;
}

void main() {
	ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
	if (coord.x >= N || coord.y >= N) {
		return;
	}

	float weather_boost = 1.0;
	int mode = int(round(params.weather_mode));
	if (mode == 0) {
		weather_boost = 0.85;
	} else if (mode == 1) {
		weather_boost = 1.0;
	} else if (mode == 2) {
		weather_boost = 1.24;
	} else {
		weather_boost = 1.48;
	}

	float wind_clamped = clamp(params.wind, 0.05, 2.0);
	float u10 = mix(5.5, 20.0, clamp(wind_clamped / 1.4, 0.0, 1.0)) * weather_boost;
	float fetch = 180000.0;
	vec2 wind_dir = normalize(vec2(params.wind_dir_x, params.wind_dir_z));
	float swell_scale = clamp(params.swell, 0.05, 2.5) * 0.72;

	vec2 h0_pos = compute_h0(coord, u10, fetch, wind_dir, swell_scale);
	ivec2 neg_coord = ivec2((N - coord.x) & (N - 1), (N - coord.y) & (N - 1));
	vec2 h0_neg = compute_h0(neg_coord, u10, fetch, wind_dir, swell_scale);
	vec2 h0_neg_conj = vec2(h0_neg.x, -h0_neg.y);

	imageStore(h0_out, coord, vec4(h0_pos, h0_neg_conj));
}
