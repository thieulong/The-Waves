#[compute]
#version 450

layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D foam_src;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image2D foam_dst;
layout(set = 0, binding = 2) uniform sampler2D city_proximity;

layout(set = 0, binding = 3, std140) uniform FoamParams {
	vec4 world_bounds;       // min_x, min_z, inv_size_x, inv_size_z
	vec4 city_bounds;        // min_x, min_z, inv_size_x, inv_size_z
	vec4 time_wind;          // sim_time, dt, wind, swell
	vec4 wind_dir_flags;     // wind_dir_x, wind_dir_z, tsunami_active, has_city
	vec4 tsunami_dir_timing; // dir_x, dir_z, start_time, start_distance
	vec4 tsunami_speed_dur;  // speed, surge_duration, recession_duration, birth_seconds
	vec4 tsunami_shape;      // crest_height, surge_height, lead_width, tail_width
	vec4 river_profile;      // x, y, z, w
	vec4 vessel_info;        // pos_x, pos_z, yaw, impact
	vec4 vessel_prev;        // prev_x, prev_z, speed, active
} params;

const int GRID_SIZE = 512;
const float PI = 3.14159265358979323846;
const float TWO_PI = 6.28318530717958647692;

// Lightweight hash & value noise for organic foam streaks and curl swirl
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.62 * value_noise(p);
	v += 0.38 * value_noise(p * 2.07 + vec2(17.3, 9.1));
	return v;
}

vec2 curl_swirl(vec2 p) {
	float e = 0.08;
	float n1 = value_noise(p + vec2(0.0, e));
	float n2 = value_noise(p - vec2(0.0, e));
	float n3 = value_noise(p + vec2(e, 0.0));
	float n4 = value_noise(p - vec2(e, 0.0));
	return vec2((n1 - n2) / (2.0 * e), -(n3 - n4) / (2.0 * e));
}

vec2 routed_point(vec2 pt) {
	vec4 rp = params.river_profile;
	if (rp.z <= 0.0 || pt.y <= rp.y || pt.y >= rp.y + rp.z) {
		return pt;
	}
	float reach = pt.y - rp.y;
	float phase = PI * reach / rp.z;
	float s = sin(phase);
	float across = pt.x - (rp.x - rp.w * s);
	float width = 15.0 + 13.0 * s * s;
	float influence = (1.0 - smoothstep(width - 5.0, width + 52.0, abs(across)))
		* smoothstep(0.0, 65.0, reach)
		* (1.0 - smoothstep(rp.z - 63.0, rp.z, reach));
	float grade = PI * rp.w / rp.z;
	float path = reach + grade * grade * 0.25 * (reach + rp.z * sin(2.0 * phase) / TWO_PI);
	float cross_grade = 0.42 + grade * cos(phase);
	return mix(pt, vec2(rp.x, rp.y + path + across * cross_grade), influence);
}

float ramp_val(float dist, float span) {
	float u = clamp(dist / max(span, 1e-4), 0.0, 1.0);
	return u * u * (3.0 - 2.0 * u);
}

void eval_tsunami(vec2 world_xz, out float signed_dist, out float event_height, out vec2 flow_vel) {
	signed_dist = 1e6;
	event_height = 0.0;
	flow_vel = vec2(0.0);

	if (params.wind_dir_flags.z < 0.5) {
		return;
	}
	float sim_time = params.time_wind.x;
	float start_time = params.tsunami_dir_timing.z;
	float age = sim_time - start_time;
	if (age <= 0.0) {
		return;
	}

	vec2 forward = params.tsunami_dir_timing.xy;
	vec2 cross_v = vec2(forward.y, -forward.x);
	float start_dist = params.tsunami_dir_timing.w;
	float speed = params.tsunami_speed_dur.x;
	float surge_dur = params.tsunami_speed_dur.y;
	float rec_dur = params.tsunami_speed_dur.z;
	float birth_sec = max(params.tsunami_speed_dur.w, 0.1);
	vec4 shape = params.tsunami_shape;

	vec2 routed = routed_point(world_xz);
	float lateral = dot(cross_v, routed);
	float bend = 16.0 * sin(lateral * 0.012) + 6.0 * sin(lateral * 0.031);
	signed_dist = dot(forward, routed) - bend + start_dist - speed * age;

	float behind = -signed_dist;
	float peak = shape.x + (shape.x - shape.y) * (0.17 * sin(lateral * 0.009) + 0.08 * sin(lateral * 0.021));
	float hold_end = shape.w + speed * surge_dur;

	float h = 0.0;
	if (behind < 0.0) {
		h = peak * (1.0 - ramp_val(-behind, shape.z));
	} else if (behind < shape.w) {
		h = mix(peak, shape.y, ramp_val(behind, shape.w));
	} else {
		h = shape.y * (1.0 - ramp_val(behind - hold_end, speed * rec_dur));
	}
	float birth = ramp_val(age, birth_sec);
	event_height = h * birth;

	if (event_height > 0.004) {
		float lat_raw = dot(cross_v, world_xz);
		float crest_grade = 0.192 * cos(lat_raw * 0.012) + 0.186 * cos(lat_raw * 0.031);
		vec2 heading = normalize(forward - cross_v * crest_grade);
		float rest_depth = 12.0;
		float center_flow = 1.0;

		vec4 rp = params.river_profile;
		if (rp.z > 0.0) {
			float reach = world_xz.y - rp.y;
			float phase = PI * clamp(reach / rp.z, 0.0, 1.0);
			float s = sin(phase);
			float width = 15.0 + 13.0 * s * s;
			float across = abs(world_xz.x - rp.x + rp.w * s);
			float river = (1.0 - smoothstep(width - 3.0, width + 6.0, across))
				* smoothstep(0.0, 38.0, reach)
				* (1.0 - smoothstep(rp.z - 35.0, rp.z, reach));
			vec2 tangent = normalize(vec2(-PI * rp.w / rp.z * cos(phase), 1.0));
			heading = normalize(mix(heading, tangent, river * 0.82));
			center_flow = 1.0 - smoothstep(width * 0.36, width, across) * river * 0.58;
			rest_depth = mix(12.0, 7.5, river);
		}

		float elapsed = -signed_dist / max(speed, 1e-4);
		float shoulder_time = shape.w / max(speed, 1e-4);
		float hold_end_t = shoulder_time + surge_dur;
		float transport = mix(1.0, 0.57, smoothstep(-0.7, shoulder_time + 3.0, elapsed));
		transport = mix(transport, -0.30, smoothstep(hold_end_t - 4.0, hold_end_t + 22.0, elapsed));
		float velocity = 1.25 * (sqrt(9.81 * (rest_depth + event_height)) - sqrt(9.81 * rest_depth));
		flow_vel = heading * velocity * transport * center_flow;
	}
}

void main() {
	ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
	if (coord.x >= GRID_SIZE || coord.y >= GRID_SIZE) {
		return;
	}

	float sim_time = params.time_wind.x;
	float dt = params.time_wind.y;
	float wind = params.time_wind.z;
	vec2 wind_dir = params.wind_dir_flags.xy;

	vec2 texel_size = vec2(1.0 / float(GRID_SIZE));
	vec2 uv = (vec2(coord) + 0.5) * texel_size;
	vec2 world_xz = params.world_bounds.xy + uv / params.world_bounds.zw;

	float signed_dist;
	float event_height;
	vec2 tsunami_vel;
	eval_tsunami(world_xz, signed_dist, event_height, tsunami_vel);

	// Combined advection velocity: tsunami transport + wind drift + divergence-free swirl
	vec2 wind_vel = wind_dir * (0.35 + 1.35 * wind);
	vec2 swirl = curl_swirl(world_xz * 0.022 + vec2(sim_time * 0.06, -sim_time * 0.04));
	float swirl_amp = 0.65 + min(length(tsunami_vel) * 0.14, 2.2);
	vec2 vel = tsunami_vel + wind_vel + swirl * swirl_amp;

	// Semi-Lagrangian backtrace
	vec2 prev_xz = world_xz - vel * dt;
	vec2 prev_uv = (prev_xz - params.world_bounds.xy) * params.world_bounds.zw;

	vec3 advected = vec3(0.0);
	if (prev_uv.x >= 0.0 && prev_uv.x <= 1.0 && prev_uv.y >= 0.0 && prev_uv.y <= 1.0) {
		vec3 center_s = texture(foam_src, prev_uv).rgb;
		// Mild 4-tap diffusion for natural foam spreading & wake feathering
		float diff_w = clamp(dt * 0.42, 0.0, 0.12);
		vec3 blur_s = 0.25 * (
			texture(foam_src, prev_uv + vec2(texel_size.x, 0.0)).rgb +
			texture(foam_src, prev_uv - vec2(texel_size.x, 0.0)).rgb +
			texture(foam_src, prev_uv + vec2(0.0, texel_size.y)).rgb +
			texture(foam_src, prev_uv - vec2(0.0, texel_size.y)).rgb
		);
		advected = mix(center_s, blur_s, diff_w);
	}

	// Exponential decay (surface foam persists longest, turbulence boils down faster, wake lingers)
	float foam = advected.r * exp(-dt * 0.085);
	float turb = advected.g * exp(-dt * 0.34);
	float wake = advected.b * exp(-dt * 0.15);

	float organic = fbm2(world_xz * 0.045 + vec2(sim_time * 0.12, -sim_time * 0.09));

	// 1. Tsunami breaking front & surge turbulence injection
	if (params.wind_dir_flags.z > 0.5 && event_height > 0.15) {
		float lead_w = max(params.tsunami_shape.z, 1.0);
		float tail_w = max(params.tsunami_shape.w, 1.0);
		// Strong breaking whitewater along the leading crest lip
		float front_band = exp(-pow((signed_dist + tail_w * 0.08) / (lead_w * 0.26), 2.0));
		float crest_strength = clamp(event_height / max(params.tsunami_shape.x, 1.0), 0.0, 1.2);
		float front_inject = front_band * crest_strength * (0.65 + 0.60 * organic);
		foam = max(foam, clamp(front_inject * 1.15, 0.0, 1.0));
		turb = max(turb, clamp(front_inject * 1.05, 0.0, 1.0));

		// Trailing surge boil behind the crest
		if (signed_dist < 0.0 && event_height > 1.0) {
			float boil = clamp((event_height / 18.0) * (0.35 + 0.45 * organic), 0.0, 0.72);
			turb = max(turb, boil * clamp(dt * 3.5, 0.0, 1.0));
			foam = max(foam, boil * 0.42 * clamp(dt * 2.0, 0.0, 1.0));
		}
	}

	// 2. City building collision edges when flooded
	if (params.wind_dir_flags.w > 0.5 && event_height > 0.35) {
		vec2 city_uv = (world_xz - params.city_bounds.xy) * params.city_bounds.zw;
		if (city_uv.x >= 0.0 && city_uv.x <= 1.0 && city_uv.y >= 0.0 && city_uv.y <= 1.0) {
			float prox = texture(city_proximity, city_uv).r;
			if (prox > 0.04) {
				// Peak around building perimeter where surging water collides
				float edge_band = smoothstep(0.04, 0.48, prox) * (1.0 - 0.55 * smoothstep(0.82, 1.0, prox));
				float flow_factor = clamp(length(tsunami_vel) * 0.14 + event_height * 0.045, 0.0, 1.25);
				float impact_foam = edge_band * flow_factor * (0.65 + 0.55 * organic);
				foam = max(foam, clamp(impact_foam * 0.95, 0.0, 1.0));
				turb = max(turb, clamp(impact_foam * 1.10, 0.0, 1.0));
			}
		}
	}

	// 3. Moving / impacted ship hull wake & collision foam
	if (params.vessel_prev.w > 0.5) {
		vec2 rel = world_xz - params.vessel_info.xy;
		float cy = cos(params.vessel_info.z);
		float sy = sin(params.vessel_info.z);
		// Transform world offset into vessel local (x = beam, y = along hull length)
		vec2 local_v = vec2(rel.x * cy - rel.y * sy, rel.x * sy + rel.y * cy);

		float half_beam = 5.5;
		float half_len = 18.0;
		vec2 d = abs(local_v) - vec2(half_beam, half_len);
		float hull_sdf = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);

		float v_speed = params.vessel_prev.z;
		float v_impact = clamp(params.vessel_info.w, 0.0, 2.0);
		float v_energy = clamp(v_speed * 0.12 + v_impact * 0.85 + length(tsunami_vel) * 0.08, 0.0, 1.4);

		// Collar around the hull perimeter
		float collar = exp(-pow(max(hull_sdf, 0.0) / 5.5, 2.0));
		// V-shaped stern wake behind the vessel (local_v.y < -half_len * 0.4)
		float stern_dist = max(0.0, -local_v.y - half_len * 0.35);
		float stern_half_w = half_beam + stern_dist * 0.28;
		float stern_mask = smoothstep(0.0, 6.0, stern_dist)
			* exp(-stern_dist / 34.0)
			* exp(-pow(abs(local_v.x) / max(stern_half_w, 1.0), 2.0));

		float hull_inject = (collar * (0.28 + 0.72 * v_energy) + stern_mask * (0.25 + 0.75 * v_energy))
			* (0.72 + 0.38 * organic);
		wake = max(wake, clamp(hull_inject * 1.10, 0.0, 1.0));
		foam = max(foam, clamp(hull_inject * 0.82, 0.0, 1.0));
		turb = max(turb, clamp((collar * v_impact + stern_mask * v_energy) * 0.90, 0.0, 1.0));
	}

	imageStore(foam_dst, coord, vec4(clamp(foam, 0.0, 1.0), clamp(turb, 0.0, 1.0), clamp(wake, 0.0, 1.0), 0.0));
}
