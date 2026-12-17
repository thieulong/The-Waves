shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_always;

#include "res://dreams/the_waves/shaders/ocean_waves.gdshaderinc"
#include "res://dreams/the_waves/shaders/ocean_atmosphere.gdshaderinc"

uniform sampler2D opaque_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D opaque_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float wind = 0.55;
uniform float clarity = 0.72;
uniform int quality = 1;
uniform bool diagnostic_height = false;
uniform bool diagnostic_flow = false;
uniform bool dry_room_enabled = false;
// xmin, zmin, xmax, zmax in the shared world. Height range in world metres.
uniform vec4 dry_room_bounds;
uniform vec2 dry_room_heights;

// x/z centre, rooftop level, and enable flag. Disabled in every laboratory.
uniform vec4 roof_shape = vec4(0.0);
uniform vec2 roof_footprint;
uniform vec2 roof_blend;
uniform vec4 vessel_center = vec4(0.0);
uniform vec2 vessel_plane;
uniform float vessel_yaw;

vec2 vessel_space(vec2 world) {
	vec2 p = world - vessel_center.xz;
	float c = cos(vessel_yaw);
	float s = sin(vessel_yaw);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}
uniform vec2 vessel_impact;

float hull_beam(float z) {
	float bow = smoothstep(-30.0, -14.0, z);
	float stern = 1.0 - smoothstep(17.0, 30.6, z) * 0.56;
	return max(0.25, 7.50 * bow * stern);
}

float hull_offset(vec2 p) {
	vec2 gap = vec2(max(abs(p.x) - hull_beam(p.y), 0.0), max(abs(p.y - 0.2) - 30.0, 0.0));
	return length(gap);
}

varying float roof_relief;

varying vec3 water_world;
varying vec2 wave_gradient;
varying vec3 event_surface;
varying vec2 transport_velocity;

void vertex() {
	vec3 position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	event_surface = tsunami_surface(position_world.xz, sim_time);
	transport_velocity = tsunami_transport(position_world.xz, sim_time, event_surface.x);
	vec3 surface = ordinary_surface(position_world.xz) + event_surface;
	roof_relief = 0.0;
	if (roof_shape.w > 0.0 && tsunami_active && surface.x > roof_shape.z - 0.08) {
		vec2 offset = position_world.xz - roof_shape.xy;
		vec2 outside = max(abs(offset) - roof_footprint, vec2(0.0));
		float distance_to_roof = length(outside);
		if (distance_to_roof < roof_blend.y) {
			float blend = clamp((distance_to_roof - roof_blend.x) / (roof_blend.y - roof_blend.x), 0.0, 1.0);
			float local_weight = blend * blend * (3.0 - 2.0 * blend);
			float excess = surface.x - roof_shape.z + 0.08;
			roof_relief = excess * (1.0 - local_weight);
			surface.x -= roof_relief;
			vec2 outward = outside * sign(offset) / max(distance_to_roof, 0.001);
			surface.yz = surface.yz * local_weight
				+ outward * excess * (6.0 * blend * (1.0 - blend) / (roof_blend.y - roof_blend.x));
		}
	}

	if (vessel_center.w > 0.0) {
		vec2 hull = vessel_space(position_world.xz);
		if (abs(hull.x) < 22.0 && abs(hull.y) < 45.0) {
			float offset = hull_offset(hull);
			float easing = smoothstep(0.20, 8.9, offset);
			float limit = vessel_center.y + dot(vessel_plane, position_world.xz - vessel_center.xz) - 0.37;
			float displaced = max(surface.x - limit, 0.0);
			surface.x -= displaced * (1.0 - easing);
			if (displaced > 0.0) {
				float mix_parameter = clamp((offset - 0.2) / 8.7, 0.0, 1.0);
				vec2 outward = vec2(hull_offset(hull + vec2(0.14, 0.0)) - offset,
					hull_offset(hull + vec2(0.0, 0.14)) - offset) / 0.14;
				outward = vec2(cos(vessel_yaw)*outward.x + sin(vessel_yaw)*outward.y, -sin(vessel_yaw)*outward.x + cos(vessel_yaw)*outward.y);
				surface.yz = mix(vessel_plane, surface.yz, easing)
					+ outward * displaced * (6.0 * mix_parameter * (1.0 - mix_parameter) / 8.7);
			}
		}
	}
	VERTEX.y += surface.x - position_world.y;
	water_world = vec3(position_world.x, surface.x, position_world.z);
	wave_gradient = surface.yz;
}

vec2 ripple(vec2 position_xz, vec2 direction, float scale, float speed) {
	vec2 across = vec2(-direction.y, direction.x);
	float phase = dot(position_xz, direction) * scale - sim_time * speed
		+ 1.25 * sin(dot(position_xz, across) * scale * 0.24 + sim_time * 0.81)
		+ 0.71 * sin(dot(position_xz, direction + across * 0.37) * scale * 0.31 - sim_time * 0.47);
	float resolved = 1.0 - smoothstep(0.65, 2.8, fwidth(phase));
	return direction * cos(phase) * resolved;
}

float scene_view_depth(vec2 uv, mat4 inverse_projection) {
	float depth = texture(opaque_depth, uv).r;
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return -point.z / max(point.w, 0.00001);
}

void fragment() {
	if (dry_room_enabled && water_world.x > dry_room_bounds.x && water_world.z > dry_room_bounds.y
			&& water_world.x < dry_room_bounds.z && water_world.z < dry_room_bounds.w
			&& water_world.y > dry_room_heights.x && water_world.y < dry_room_heights.y) {
		discard;
	}
	if (vessel_center.w > 0.0) {
		vec2 hull = vessel_space(water_world.xz);
		float deck = vessel_center.y + dot(vessel_plane, water_world.xz - vessel_center.xz);
		// Catch interpolated pixels through the structural hull. The blended
		// geometric surface already carries the advancing water outside it.
		if (abs(hull.y - 0.2) < 29.5 && abs(hull.x) < hull_beam(hull.y) - 0.26
				&& water_world.y > deck - 0.13) {
			discard;
		}
	}
	vec3 eye = CAMERA_POSITION_WORLD - water_world;
	float distance_to_eye = length(eye);
	vec3 direction_to_eye = eye / max(distance_to_eye, 0.001);
	float ripple_fade = 1.0 - smoothstep(25.0, 110.0, distance_to_eye);
	float gust = mix(0.64, 1.32, cloud_noise(water_world.xz * 0.16 - vec2(0.09, 0.04) * sim_time));
	vec2 detail = ripple(water_world.xz, vec2(0.80, 0.60), 5.1, 5.5)
		+ ripple(water_world.xz, vec2(0.14, 0.99), 8.1, 6.4) * 0.66;
	if (quality > 0) {
		detail += ripple(water_world.xz, vec2(-0.67, 0.74), 13.5, 7.8) * 0.42;
		float transport_strength = length(transport_velocity);
		if (transport_strength > 0.25) {
			detail += ripple(water_world.xz, transport_velocity / transport_strength, 3.7,
				2.7 + transport_strength) * smoothstep(0.4, 9.0, transport_strength) * 1.23;
		}
	}
	if (quality > 1) {
		detail += ripple(water_world.xz, vec2(0.97, -0.24), 21.5, 9.2) * 0.26;
	}
	float roughness = mix(0.035, 0.20, wind) * gust;
	vec2 gradient = wave_gradient
		+ detail * gust * ripple_fade * mix(0.010, 0.095, wind);
	vec3 normal = normalize(vec3(-gradient.x, 1.0, -gradient.y));
	vec3 reflected = reflect(-direction_to_eye, normal);
	reflected.y = abs(reflected.y);
	vec3 sky_color = ocean_sky(reflected, true);
	float gray_reflection = dot(sky_color, vec3(0.2126, 0.7152, 0.0722));
	vec3 sky_reflection = mix(mix(sky_color, vec3(gray_reflection), 0.39) * 0.67,
		horizon_color() * 0.68, roughness * 1.6);
	float facing = max(dot(normal, direction_to_eye), 0.0);
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - facing, 5.0);

	float lift = water_world.y - sea_level - event_surface.x;
	float loft = smoothstep(-0.65, 0.64, lift);
	vec3 depth_color = mix(vec3(0.008, 0.021, 0.028), vec3(0.016, 0.049, 0.057), loft);
	vec3 shallow_color = vec3(0.037, 0.17, 0.174);
	vec3 transmitted = mix(depth_color, shallow_color, 0.06 + facing * 0.19);
	// At long range, use body colour instead of sampling mostly sky and far geometry.
	if (distance_to_eye < 145.0) {
		float surface_depth = -VERTEX.z;
		float backing_depth = scene_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
		float water_path = max(backing_depth - surface_depth, 0.0)
			* distance_to_eye / max(surface_depth, 0.01);
		vec2 refracted_uv = SCREEN_UV;
		if (quality > 0 && water_path < 25.0) {
			vec3 view_normal = (VIEW_MATRIX * vec4(normal, 0.0)).xyz;
			vec2 distorted = clamp(SCREEN_UV + view_normal.xy * 0.010
				* smoothstep(0.05, 1.8, water_path), vec2(0.001), vec2(0.999));
			float distorted_depth = scene_view_depth(distorted, INV_PROJECTION_MATRIX);
			if (distorted_depth > surface_depth + 0.10 && abs(distorted_depth - backing_depth) < 5.0) {
				refracted_uv = distorted;
			}
		}
		vec3 extinction = vec3(0.90, 0.39, 0.285) * mix(2.12, 0.53, clarity);
		vec3 transmittance = exp(-extinction * min(water_path, 80.0));
		vec3 color_below = texture(opaque_color, refracted_uv).rgb;
		vec3 filtered = color_below * transmittance + transmitted * (1.0 - transmittance);
		transmitted = mix(filtered, transmitted, smoothstep(80.0, 145.0, distance_to_eye));
	}

	vec3 water = mix(transmitted, sky_reflection, fresnel);
	// Broad, cloud-filtered glint aligned with the sky's brighter region.
	vec3 light_direction = afternoon_light_direction();
	float glint = pow(max(dot(normal, normalize(direction_to_eye + light_direction)), 0.0),
		mix(520.0, 75.0, wind));
	water += vec3(0.20, 0.156, 0.106) * glint * gust * (1.0 - cloud_coverage * 0.61);
	float wind_breaking = smoothstep(0.64, 0.96, wind);
	float crest_shape = smoothstep(0.24, 0.58, lift)
		* smoothstep(0.082, 0.204, length(wave_gradient - event_surface.yz));
	if (quality > 0 && wind_breaking > 0.0 && distance_to_eye < 150.0) {
		float patch = smoothstep(0.65, 0.85,
			cloud_noise(water_world.xz * 0.43 - vec2(0.20, 0.025) * sim_time));
		water = mix(water, vec3(0.62, 0.68, 0.69), patch * crest_shape * wind_breaking
			* (1.0 - smoothstep(54.0, 150.0, distance_to_eye)) * 0.43);
	}
	// The elevated face stays distinguishable through marine haze at entry distance.
	float event_weight = smoothstep(0.4, 9.0, event_surface.x);
	float crest_depth = smoothstep(0.08, 0.38, length(event_surface.yz));
	water *= 1.0 - 0.28 * event_weight * crest_depth;
	if (tsunami_active && event_surface.x > tsunami_shape.x * 0.75) {
		float upper = smoothstep(tsunami_shape.x * 0.78, tsunami_shape.x * 0.97, event_surface.x);
		float crest_patch = cloud_noise(water_world.xz * vec2(0.080, 0.21) + vec2(sim_time * 0.1));
		float whitewater = upper * smoothstep(0.50, 0.80, crest_patch)
			* smoothstep(0.03, 0.20, length(event_surface.yz)) * 0.32;
		water = mix(water, vec3(0.47, 0.56, 0.59), whitewater);
	}
	// A world-space patch of exterior surface foam, gated by contact and rise.
	if (dry_room_enabled && tsunami_active && water_world.y > dry_room_heights.x - 0.24) {
		vec2 center = (dry_room_bounds.xy + dry_room_bounds.zw) * 0.5;
		vec2 relative = water_world.xz - center;
		vec2 outside = max(abs(relative) - (dry_room_bounds.zw - dry_room_bounds.xy) * 0.5, vec2(0.0));
		float near_wall = 1.0 - smoothstep(0.12, 4.1, length(outside));
		if (near_wall > 0.0) {
			float rise = max(0.0, -dot(event_surface.yz, tsunami_direction) * tsunami_timing.z);
			float incoming_face = smoothstep(-0.42, 0.84,
				dot(-tsunami_direction, normalize(relative + vec2(0.001))));
			vec2 flow_offset = tsunami_direction * sim_time * 0.62;
			vec2 p = (relative - flow_offset) * vec2(1.78, 1.11);
			float coarse = cloud_noise(p * 0.62);
			float stretched = cloud_noise(p * vec2(1.5, 3.5) + vec2(coarse * 2.4));
			float lace = smoothstep(0.45, 0.69, 0.68 * coarse + 0.40 * stretched);
			float contact = smoothstep(dry_room_heights.x - 0.24, dry_room_heights.x + 0.19, water_world.y);
			float force = (0.12 + smoothstep(0.3, 5.1, rise) * 0.81) * mix(0.41, 1.0, incoming_face);
			water = mix(water, vec3(0.74, 0.78, 0.76), lace * near_wall * contact * force);
		}
	}
	if (roof_relief > 0.005) {
		vec2 relative = water_world.xz - roof_shape.xy;
		vec2 outside = max(abs(relative) - roof_footprint, vec2(0.0));
		float rim = 1.0 - smoothstep(0.6, 19.0, length(outside));
		float drive = max(0.0, -dot(tsunami_direction, event_surface.yz) * tsunami_timing.z);
		float side = dot(relative, vec2(tsunami_direction.y, -tsunami_direction.x));
		float down = dot(relative, tsunami_direction);
		vec2 streak = vec2(side * 0.63, down * 1.25 - sim_time * 2.1);
		float lace = smoothstep(0.44, 0.76, cloud_noise(streak) * 0.78 + 0.22 * cloud_noise(streak * 1.81));
		water = mix(water, vec3(0.62, 0.72, 0.71), rim * lace *
			(0.18 + smoothstep(0.0, 3.4, drive) * 0.52) * smoothstep(0.02, 1.1, roof_relief));
	}
	if (vessel_center.w > 0.0) {
		vec2 hull = vessel_space(water_world.xz);
		if (abs(hull.x) < 17.5 && abs(hull.y) < 37.0) {
			float edge_distance = abs(abs(hull.x) - hull_beam(hull.y));
			float side = hull.x < 0.0 ? vessel_impact.x : vessel_impact.y;
			float spread = 1.0 - smoothstep(0.54, 2.1 + side * 5.6, edge_distance);
			float ends = 1.0 - smoothstep(22.0, 36.0, abs(hull.y));
			vec2 advect = vec2(hull.x * 1.21, hull.y * 0.52 - sim_time * (0.7 + side * 2.2));
			float lace = smoothstep(0.39, 0.72, cloud_noise(advect) * 0.69 + cloud_noise(advect * 2.29) * 0.36);
			water = mix(water, vec3(0.76, 0.83, 0.82), lace * spread * ends * (0.15 + side * 0.81));
		}
	}
	float haze_rate = mix(0.00195, 0.00043, event_weight);
	float haze = 1.0 - exp(-distance_to_eye * haze_rate);
	ALBEDO = mix(water, horizon_color(), haze);
	if (!FRONT_FACING) {
		float underside = pow(abs(dot(normal, direction_to_eye)), 1.5);
		vec3 filtered_light = mix(vec3(0.012, 0.052, 0.077), vec3(0.040, 0.165, 0.195), underside);
		ALBEDO = mix(filtered_light, vec3(0.025, 0.085, 0.112),
			1.0 - exp(-distance_to_eye * 0.072));
	}
	if (diagnostic_height || diagnostic_flow) {
		// Encode the actual interpolated mesh height into two 8-bit channels.
		float encoded = floor(clamp((water_world.y + 4.0) / 64.0, 0.0, 1.0) * 65535.0 + 0.5);
		vec3 packed_srgb = vec3(floor(encoded / 256.0), mod(encoded, 256.0), 0.0) / 255.0;
		if (diagnostic_flow) {
			packed_srgb = vec3(clamp(transport_velocity / 32.0 + 0.5, vec2(0.0), vec2(1.0)), 0.0);
		}
		ALBEDO = mix(packed_srgb / 12.92, pow((packed_srgb + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), packed_srgb));
	}
}
