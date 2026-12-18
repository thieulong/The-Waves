shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

#include "res://the_waves/shaders/ocean_atmosphere.gdshaderinc"

uniform float sim_time = 0.0;
uniform float sea_level = 0.0;
uniform bool tsunami_active = false;
uniform vec4 river_profile = vec4(0.0);
uniform vec2 tsunami_direction = vec2(0.0, 1.0);
uniform vec4 tsunami_shape;
uniform vec4 tsunami_timing;
uniform float tsunami_birth_seconds = 3.0;
uniform float lip_fade = 0.0;
uniform float lip_half_span = 560.0;
uniform float clarity = 0.72;
uniform float wind = 0.55;

uniform bool dry_room_enabled = false;
uniform vec4 dry_room_bounds;
uniform vec2 dry_room_heights;
uniform vec4 roof_shape = vec4(0.0);
uniform vec2 roof_footprint;
uniform vec4 vessel_center = vec4(0.0);
uniform vec2 vessel_plane;
uniform float vessel_yaw = 0.0;

varying vec3 lip_world;
varying vec3 lip_normal;
varying float lip_v;
varying float lip_lateral;
varying float lip_scale;

vec2 vessel_space(vec2 world) {
	vec2 p = world - vessel_center.xz;
	float c = cos(vessel_yaw);
	float s = sin(vessel_yaw);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float hull_beam(float z) {
	float bow = smoothstep(-30.0, -14.0, z);
	float stern = 1.0 - smoothstep(17.0, 30.6, z) * 0.56;
	return max(0.25, 7.50 * bow * stern);
}

float lip_foam_noise(vec2 pos, float detail_fade) {
	vec2 warp = vec2(
		cloud_noise(pos * 0.58 + vec2(4.2, 9.1)),
		cloud_noise(pos * 0.58 + vec2(17.3, 3.7))
	) - 0.5;
	vec2 p = pos + warp * 0.78;
	float coarse = cloud_noise(p * 1.35);
	float ridge = 1.0 - abs(cloud_noise(p * 4.2 - warp * 1.6 + vec2(coarse * 1.1, -coarse * 0.8)) * 2.0 - 1.0);
	float web = pow(ridge, 2.2);
	float fine = cloud_noise(p * 10.5 + vec2(ridge * 1.6, -coarse * 1.4));
	float body = coarse * 0.34 + web * 0.44 + fine * 0.26;
	if (detail_fade > 0.02) {
		// Anisotropic wind-sheared aerated foam threads & fine spray webbing.
		float thread = 1.0 - abs(cloud_noise(vec2(p.x * 12.0 + web * 1.6, p.y * 5.2 - coarse * 1.3)) * 2.0 - 1.0);
		float micro = cloud_noise(p * 23.0 + vec2(thread * 2.2, -web * 1.9));
		float lace = clamp(pow(thread, 1.9) * 0.64 + micro * 0.44, 0.0, 1.0);
		body = mix(body, body * (0.48 + 0.76 * lace) + lace * 0.22, detail_fade);
	}
	return clamp(body, 0.0, 1.0);
}

void vertex() {
	float lateral = VERTEX.x;
	float v = VERTEX.y;
	lip_lateral = lateral;
	lip_v = v;

	float age = max(sim_time - tsunami_timing.x, 0.0);
	float u_birth = clamp(age / max(tsunami_birth_seconds, 0.001), 0.0, 1.0);
	float birth = u_birth * u_birth * (3.0 - 2.0 * u_birth);

	vec2 forward = tsunami_direction;
	vec2 cross_dir = vec2(forward.y, -forward.x);
	float bend = 16.0 * sin(lateral * 0.012) + 6.0 * sin(lateral * 0.031);
	float bend_slope = 0.192 * cos(lateral * 0.012) + 0.186 * cos(lateral * 0.031);
	float difference = tsunami_shape.x - tsunami_shape.y;
	float peak = tsunami_shape.x + difference * (0.17 * sin(lateral * 0.009)
		+ 0.08 * sin(lateral * 0.021));
	float peak_slope = difference * (0.00153 * cos(lateral * 0.009)
		+ 0.00168 * cos(lateral * 0.021));

	float along = tsunami_timing.z * age - tsunami_timing.y + bend;
	vec2 crest_xz = forward * along + cross_dir * lateral;
	float crest_y = sea_level + peak * birth;

	float end_taper = 1.0 - smoothstep(lip_half_span * 0.76, lip_half_span, abs(lateral));
	// Smoothly attenuate over the curved western river corridor and ship berth where
	// routed_point delays the river bore behind the open-ocean / main-avenue front.
	float corridor_mask = 1.0;
	if (river_profile.z > 0.0) {
		float inland = smoothstep(river_profile.y - 75.0, river_profile.y + 15.0, crest_xz.y);
		float east_of_river = smoothstep(river_profile.x + 110.0, river_profile.x + 200.0, crest_xz.x);
		corridor_mask *= mix(1.0, east_of_river, inland);
	}
	if (vessel_center.w > 0.0) {
		corridor_mask *= smoothstep(240.0, 360.0, length(crest_xz - vessel_center.xz));
	}
	float curl_var = 0.74 + 0.30 * sin(lateral * 0.038 + 0.8) + 0.18 * cos(lateral * 0.092 - 1.1);
	float scale = clamp(lip_fade * birth * end_taper * corridor_mask, 0.0, 1.0) * curl_var;
	lip_scale = scale;

	float h_ratio = clamp(tsunami_shape.x / 40.0, 0.45, 1.25);
	float angle = mix(-1.05, 2.12, v);
	float rx = 9.6 * h_ratio;
	float ry = 5.0 * h_ratio;
	float fwd_base = 4.0 * h_ratio + rx * sin(angle) + v * v * 2.5 * h_ratio;
	float dy_base = -4.2 * h_ratio + ry * cos(angle) - v * v * v * 3.0 * h_ratio;

	// Organic multi-scale wave-crest billowing so the sky silhouette is turbulent, never a straight line.
	float crest_billow = (sin(lateral * 0.052 + 1.1) * 1.35
		+ cos(lateral * 0.115 - sim_time * 0.62) * 0.85
		+ sin(lateral * 0.24 + sim_time * 1.10) * 0.42) * smoothstep(0.0, 0.28, v) * h_ratio;
	float tumble_y = (sin(lateral * 0.16 - sim_time * 2.5) * 0.95
		+ cos(lateral * 0.33 + sim_time * 3.3) * 0.48) * v * v;
	float tumble_f = (cos(lateral * 0.12 - sim_time * 2.1) * 1.25
		+ sin(lateral * 0.27 + sim_time * 2.8) * 0.55) * v * v;

	float fwd = (fwd_base + tumble_f) * scale;
	float dy = (dy_base + crest_billow + tumble_y) * scale;

	vec3 world_pos = vec3(crest_xz.x + forward.x * fwd, crest_y + dy, crest_xz.y + forward.y * fwd);
	VERTEX = world_pos;
	lip_world = world_pos;

	float d_angle = 3.13;
	float d_fwd = (rx * cos(angle) * d_angle + 4.8 * v * h_ratio) * max(scale, 0.001);
	float d_dy = (-ry * sin(angle) * d_angle - 8.4 * v * v * h_ratio) * max(scale, 0.001);
	vec3 tangent_v = vec3(forward.x * d_fwd, d_dy, forward.y * d_fwd);
	vec3 tangent_u = vec3(cross_dir.x + forward.x * bend_slope, peak_slope * birth, cross_dir.y + forward.y * bend_slope);
	lip_normal = normalize(cross(tangent_v, tangent_u));
}

void fragment() {
	if (!tsunami_active || lip_fade <= 0.002 || lip_scale <= 0.01) {
		discard;
	}
	// Cleanly exclude protected apartment interior with a tight exterior glass margin.
	if (dry_room_enabled
			&& lip_world.x > dry_room_bounds.x - 0.35 && lip_world.z > dry_room_bounds.y - 0.35
			&& lip_world.x < dry_room_bounds.z + 0.35 && lip_world.z < dry_room_bounds.w + 0.35
			&& lip_world.y > dry_room_heights.x - 0.6 && lip_world.y < dry_room_heights.y + 0.6) {
		discard;
	}
	// Cleanly exclude protected rooftop observation deck.
	if (roof_shape.w > 0.0) {
		vec2 roof_offset = abs(lip_world.xz - roof_shape.xy);
		if (roof_offset.x < roof_footprint.x + 1.8 && roof_offset.y < roof_footprint.y + 1.8
				&& lip_world.y < roof_shape.z + 4.8) {
			discard;
		}
	}
	// Cleanly exclude protected ship foredeck and hull.
	if (vessel_center.w > 0.0) {
		vec2 hull = vessel_space(lip_world.xz);
		float deck = vessel_center.y + dot(vessel_plane, lip_world.xz - vessel_center.xz);
		if (abs(hull.y - 0.2) < 31.0 && abs(hull.x) < hull_beam(hull.y) + 1.2
				&& lip_world.y < deck + 6.5) {
			discard;
		}
	}

	vec3 eye = CAMERA_POSITION_WORLD - lip_world;
	float distance_to_eye = length(eye);
	vec3 direction_to_eye = eye / max(distance_to_eye, 0.001);
	vec3 normal = normalize(lip_normal);
	float storm = clamp(storm_darkening, 0.0, 1.0);
	float detail_fade = 1.0 - smoothstep(55.0, 280.0, distance_to_eye);
	float day_water_lift = time_driver < 0.5 ? 1.0 : mix(0.58, 1.38, smoothstep(0.0, 0.85, daylight_factor));
	float foam_lit_scale = time_driver < 0.5 ? 1.0 : mix(0.62, 1.16, smoothstep(0.0, 0.80, daylight_factor));

	// Multi-scale scrolling aerated foam webbing rushing forward over the breaking lip.
	vec2 flow_uv = vec2(lip_lateral * 0.16, lip_v * 3.6 - sim_time * 2.1);
	float foam_a = lip_foam_noise(flow_uv, detail_fade);
	float foam_b = lip_foam_noise(vec2(lip_lateral * 0.38 + foam_a * 0.9, lip_v * 6.4 - sim_time * 3.3), detail_fade);
	float froth = clamp(foam_a * 0.50 + foam_b * 0.58, 0.0, 1.0);

	// Seamless back feather into the crest and ragged frothy spray tongues along the plunging tip.
	float back_alpha = smoothstep(0.0, 0.16, lip_v);
	float tip_breakup = smoothstep(0.0, 0.28, (1.0 - lip_v) + (froth - 0.48) * 0.52);
	float edge_fade = smoothstep(0.0, 0.18, lip_fade) * smoothstep(0.02, 0.25, lip_scale);
	float alpha = clamp(back_alpha * tip_breakup * edge_fade, 0.0, 1.0);
	if (alpha < 0.04) {
		discard;
	}

	vec3 horizon_back = normalize(vec3(-tsunami_direction.x, 0.16, -tsunami_direction.y));
	vec3 light_direction = active_light_direction();
	float view_to_horizon = pow(max(dot(-direction_to_eye, horizon_back), 0.0), 2.0);
	float view_to_sun = pow(max(dot(-direction_to_eye, light_direction), 0.0), 2.5)
		* (time_driver < 0.5 ? 0.35 : smoothstep(0.0, 0.45, daylight_factor));
	float lightning_back = lightning_flash * (0.45 + 1.15 * pow(max(dot(-direction_to_eye, normalize(lightning_dir)), 0.0), 2.0));

	// Beer-Lambert optical path thickness through the curling arch (thick shoulder -> thin plunging tip).
	float arch_thickness = mix(5.8, 0.65, smoothstep(0.14, 0.86, lip_v));
	vec3 beer_crest = exp(-arch_thickness * vec3(0.52, 0.135, 0.095) * mix(1.45, 0.72, clarity));

	vec3 color;
	if (FRONT_FACING) {
		// Outer curling arch: heavy dark ocean mass, crisp Schlick Fresnel, Beer-Lambert emerald-teal core, lacy foam webbing.
		float facing = max(dot(normal, direction_to_eye), 0.0);
		float fresnel = 0.0204 + 0.9796 * pow(1.0 - facing, 5.0);
		vec3 base_water = mix(vec3(0.004, 0.018, 0.026), vec3(0.014, 0.064, 0.072), smoothstep(0.16, 0.78, lip_v))
			* day_water_lift * (1.0 - storm * 0.24);
		vec3 reflected_sky = ocean_sky(reflect(-direction_to_eye, normal), true) * 0.56;
		color = mix(base_water, reflected_sky, fresnel * 0.44);

		// Crisp wet specular glint along the curling crest shoulder.
		vec3 half_vec = normalize(direction_to_eye + light_direction);
		float glint = pow(max(dot(normal, half_vec), 0.0), mix(180.0, 48.0, wind));
		color += active_solar_color() * glint * 0.38 * (1.0 - cloud_coverage * 0.65) * (1.0 - storm * 0.55) * (1.0 - froth * 0.75);

		// Aerated dark-emerald turbulent subsurface band beneath the frothy web.
		float aerated_band = smoothstep(0.28, 0.72, foam_a) * smoothstep(0.14, 0.68, lip_v);
		color = mix(color, vec3(0.026, 0.118, 0.124) * day_water_lift * (1.0 - storm * 0.20), aerated_band * 0.46);

		// Beer-Lambert backlit emerald-teal translucency through the thin curling arch.
		float arch_thin = smoothstep(0.16, 0.52, lip_v) * (1.0 - smoothstep(0.78, 0.98, lip_v));
		float sss_energy = (0.24 + 0.76 * view_to_horizon + 0.52 * view_to_sun) * (1.0 - storm * 0.18) * 0.68 + lightning_back * 1.35;
		vec3 sss_color = mix(vec3(0.012, 0.155, 0.138), vec3(0.056, 0.385, 0.315), smoothstep(0.24, 0.74, lip_v))
			* (0.55 + 0.78 * beer_crest);
		sss_color = mix(sss_color, vec3(0.10, 0.46, 0.43), clamp(lightning_flash * 0.60, 0.0, 0.60));
		color += sss_color * arch_thin * sss_energy * (0.36 + 0.64 * (1.0 - froth));

		// High-contrast multi-scale lacy whitewater webbing thickening into tumbling froth at the plunging lip.
		float arch_lace = smoothstep(0.44, 0.67, froth) * smoothstep(0.08, 0.40, lip_v) * 0.86;
		float plunging_froth = smoothstep(0.30, 0.62, froth) * smoothstep(0.52, 0.92, lip_v) * 0.95;
		float foam_mask = clamp(max(arch_lace, plunging_froth), 0.0, 0.96);
		vec3 foam_lit = mix(vec3(0.44, 0.54, 0.57), vec3(0.78, 0.85, 0.86), smoothstep(0.46, 0.80, froth))
			* foam_lit_scale * (1.0 - storm * 0.18) + vec3(0.24, 0.30, 0.38) * lightning_flash * 0.45;
		color = mix(color, foam_lit, foam_mask);
	} else {
		// Dark hollow turbulent barrel underside: deep shadowed Beer-Lambert vault with luminous emerald edge bleed.
		float vault_shadow = 1.0 - smoothstep(0.56, 0.96, lip_v);
		vec3 hollow_dark = mix(vec3(0.002, 0.009, 0.015), vec3(0.010, 0.044, 0.050), 1.0 - vault_shadow)
			* day_water_lift * (1.0 - storm * 0.26);
		float edge_glow = smoothstep(0.48, 0.92, lip_v) * (0.28 + 0.72 * view_to_horizon + 0.40 * view_to_sun + lightning_back * 1.10);
		hollow_dark += vec3(0.036, 0.285, 0.235) * (0.55 + 0.75 * beer_crest) * edge_glow * 0.66;
		float ceiling_froth = smoothstep(0.58, 0.84, froth) * smoothstep(0.38, 0.95, lip_v) * 0.50;
		vec3 shadowed_foam = mix(vec3(0.16, 0.24, 0.27), vec3(0.30, 0.38, 0.40), smoothstep(0.60, 0.88, froth))
			* foam_lit_scale * (1.0 - storm * 0.22) + vec3(0.14, 0.20, 0.26) * lightning_flash * 0.38;
		color = mix(hollow_dark, shadowed_foam, ceiling_froth);
	}

	float clarity_haze = time_driver < 0.5 ? 1.0 : mix(1.68, 0.30, clamp(sky_clarity, 0.0, 1.0)) * (1.0 + weather_storm * 0.35);
	float haze = 1.0 - exp(-distance_to_eye * 0.00032 * clarity_haze);
	ALBEDO = mix(color, horizon_color(), haze);
	ALPHA = alpha;
}
