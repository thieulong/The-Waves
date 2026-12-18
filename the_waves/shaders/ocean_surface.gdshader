shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_always;

#include "res://the_waves/shaders/ocean_waves.gdshaderinc"
#include "res://the_waves/shaders/ocean_atmosphere.gdshaderinc"

uniform sampler2D opaque_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D opaque_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D city_detail : filter_linear, repeat_disable;
uniform vec4 city_bounds;
uniform float wind = 0.55;
uniform float clarity = 0.72;
uniform int quality = 1;
uniform bool scene_reflections = true;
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

vec3 trace_wet_reflection(vec3 origin, vec3 direction, mat4 projection, mat4 inverse_projection) {
	float travel = 0.67;
	for (int step = 0; step < 9; step++) {
		vec3 ray = origin + travel * direction;
		if (ray.z > -0.12) {
			break;
		}
		vec4 clip = projection * vec4(ray, 1.0);
		vec2 uv = clip.xy * (0.5 / clip.w) + 0.5;
		vec2 borders = min(uv, 1.0 - uv);
		if (min(borders.x, borders.y) < 0.003) {
			break;
		}
		float depth_delta = -ray.z - scene_view_depth(uv, inverse_projection);
		if (depth_delta > 0.16 && depth_delta < 1.3 + 0.12 * travel) {
			float confidence = smoothstep(0.004, 0.12, min(borders.x, borders.y))
				* (1.0 - smoothstep(18.0, 47.0, travel));
			return vec3(uv, confidence);
		}
		travel = travel * 1.56 + 0.55;
	}
	return vec3(0.0);
}

float channel_weight(vec2 point) {
	float reach = clamp((point.y - river_profile.y) / max(river_profile.z, 1.0), 0.0, 1.0);
	float s = sin(PI * reach);
	float radius = 15.0 + 13.0 * s * s;
	float from_center = abs(point.x - river_profile.x + river_profile.w * s);
	return (1.0 - smoothstep(radius - 8.0, radius + 5.0, from_center))
		* smoothstep(0.0, 0.07, reach) * (1.0 - smoothstep(0.93, 1.0, reach));
}

// Multi-scale domain-warped sea-foam lace and wind-sheared streaks.
float churn_foam(vec2 pos, float detail_fade) {
	vec2 warp = vec2(
		cloud_noise(pos * 0.55 + vec2(3.1, 7.4)),
		cloud_noise(pos * 0.55 + vec2(19.7, 2.3))
	) - 0.5;
	vec2 p = pos + warp * 0.72;
	float coarse = cloud_noise(p * 1.15);
	float mid_ridge = 1.0 - abs(cloud_noise(p * 4.4 - warp * 1.7 + vec2(coarse * 1.2, -coarse * 0.9)) * 2.0 - 1.0);
	float web = pow(mid_ridge, 2.3);
	float body = coarse * 0.44 + web * 0.52;
	if (detail_fade > 0.02) {
		// Anisotropic wind-sheared threads and fine micro-froth speckles at close range.
		float thread = 1.0 - abs(cloud_noise(vec2(p.x * 11.5 + web * 1.4, p.y * 4.8 - coarse * 1.2)) * 2.0 - 1.0);
		float micro = cloud_noise(p * 22.0 + vec2(thread * 2.4, -web * 2.1));
		float crisp_lace = clamp(pow(thread, 1.9) * 0.62 + micro * 0.46, 0.0, 1.0);
		body = mix(body, body * (0.48 + 0.76 * crisp_lace) + crisp_lace * 0.24, detail_fade);
	}
	return clamp(body, 0.0, 1.0);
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
	vec2 city_uv = (water_world.xz - city_bounds.xy) / max(city_bounds.zw, vec2(1.0));
	bool within_city = city_bounds.z > 0.0 && all(greaterThan(city_uv, vec2(0.0))) && all(lessThan(city_uv, vec2(1.0)));
	vec3 district = within_city ? texture(city_detail, city_uv).rgb : vec3(0.0);
	float channel = within_city ? channel_weight(water_world.xz) : 0.0;
	float floodplain = within_city ? 1.0 - channel : 0.0;
	float phase_strength = smoothstep(0.12, 7.5, event_surface.x);
	float flow_speed = length(transport_velocity);
	vec2 drift = flow_speed > 0.06 ? transport_velocity / flow_speed : tsunami_direction;
	vec2 street = normalize(drift * (vec2(0.8) + district.gb * 0.9));
	drift = mix(drift, street, floodplain * phase_strength * 0.64);
	vec2 across = vec2(drift.y, -drift.x);
	float gust = mix(0.64, 1.32, cloud_noise(water_world.xz * 0.16 - vec2(0.09, 0.04) * sim_time));
	vec2 detail = ripple(water_world.xz, vec2(0.80, 0.60), 5.1, 5.5)
		+ ripple(water_world.xz, vec2(0.14, 0.99), 8.1, 6.4) * 0.66;
	if (quality > 0) {
		detail += ripple(water_world.xz, vec2(-0.67, 0.74), 13.5, 7.8) * 0.42;
		float transport_strength = length(transport_velocity);
		if (transport_strength > 0.25) {
			detail += ripple(water_world.xz, transport_velocity / transport_strength, 3.7,
				3.2) * smoothstep(0.4, 9.0, transport_strength) * 0.32;
		}
	}
	if (quality > 1) {
		detail += ripple(water_world.xz, vec2(0.97, -0.24), 21.5, 9.2) * 0.26;
	}
	float roughness = mix(0.035, 0.20, wind) * gust;
	float shear = smoothstep(1.2, 13.0, flow_speed);
	float slope_foam = smoothstep(0.10, 0.31, length(event_surface.yz));
	float stirring = phase_strength * max(shear * (0.37 + floodplain * 0.27), slope_foam);
	roughness = clamp(roughness + stirring * 0.18 + district.r * phase_strength * 0.07 - channel * 0.033, 0.04, 0.50);
	if (quality > 0) {
		detail += ripple(water_world.xz, across, 7.4 + channel * 10.0, 4.0 + flow_speed * 0.38)
			* (channel * 0.35 + stirring * 0.74);
	}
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
	if (quality >= 3 && scene_reflections && distance_to_eye < 68.0 && fresnel > 0.08 && slope_foam < 0.08) {
		vec3 trace = trace_wet_reflection(VERTEX, normalize((VIEW_MATRIX * vec4(reflected, 0.0)).xyz),
			PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		if (trace.z > 0.0) {
			vec3 reflected_scene = texture(opaque_color, trace.xy).rgb;
			sky_reflection = mix(sky_reflection, reflected_scene, trace.z * (1.0 - roughness) * 0.43);
		}
	}

	float lift = water_world.y - sea_level - event_surface.x;
	float loft = smoothstep(-0.65, 0.64, lift);
	float storm = clamp(storm_darkening, 0.0, 1.0);
	float event_weight = smoothstep(0.4, 9.0, event_surface.x);
	float crest_depth = smoothstep(0.08, 0.38, length(event_surface.yz));
	float leading_face = smoothstep(-0.02, 0.22, -dot(event_surface.yz, tsunami_direction));

	// Deepen stormy water albedo into a heavier dark slate/teal-green core with ominous face shadow.
	float day_water_lift = time_driver < 0.5 ? 1.0 : mix(0.58, 1.38, smoothstep(0.0, 0.85, daylight_factor));
	vec3 depth_color = mix(vec3(0.002, 0.009, 0.014), vec3(0.008, 0.026, 0.033), loft) * day_water_lift;
	vec3 shallow_color = mix(vec3(0.017, 0.074, 0.082), vec3(0.010, 0.044, 0.052), storm * 0.55 + event_weight * 0.35) * day_water_lift;
	vec3 transmitted = mix(depth_color, shallow_color, 0.05 + facing * 0.16);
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
		float stirred_sediment = stirring * floodplain * (0.32 + 0.68 * district.r);
		vec3 extinction = (vec3(0.92, 0.42, 0.34) + stirred_sediment * vec3(0.18, 0.19, 0.20))
			* mix(2.25, 0.58, clarity);
		vec3 transmittance = exp(-extinction * min(water_path, 80.0));
		vec3 color_below = texture(opaque_color, refracted_uv).rgb;
		float clear_backing = 1.0 - smoothstep(0.045, 0.19, length(event_surface.yz)) * 0.96;
		vec3 filtered = mix(transmitted, color_below, transmittance * clear_backing);
		transmitted = mix(filtered, transmitted, smoothstep(80.0, 145.0, distance_to_eye));
	}

	// Dampen bright sky reflection on the steep dark wave wall so the water mass reads heavy and ominous.
	float reflection_weight = fresnel * (1.0 - event_weight * leading_face * 0.52);
	vec3 water = mix(transmitted, sky_reflection * (0.86 - storm * 0.16), reflection_weight);
	// Dynamic solar/lunar ocean glitter specular aligned with the sun or moon.
	vec3 light_direction = active_light_direction();
	vec3 half_vec = normalize(direction_to_eye + light_direction);
	float ndh = max(dot(normal, half_vec), 0.0);
	if (time_driver < 0.5) {
		float glint = pow(ndh, mix(520.0, 75.0, wind));
		water += vec3(0.16, 0.145, 0.115) * glint * gust * (1.0 - cloud_coverage * 0.68) * (1.0 - storm * 0.55);
	} else {
		float sharp_glint = pow(ndh, mix(860.0, 140.0, wind));
		float broad_glint = pow(ndh, mix(96.0, 22.0, wind));
		vec3 s_axis = normalize(sun_dir);
		vec3 m_axis = normalize(moon_dir);
		float sun_vis = smoothstep(-0.02, 0.10, s_axis.y);
		float moon_vis = (1.0 - smoothstep(-0.02, 0.10, s_axis.y)) * smoothstep(-0.02, 0.12, m_axis.y);
		vec3 glint_col = s_axis.y > -0.02
			? active_solar_color() * (sharp_glint * 2.10 + broad_glint * 0.24) * sun_vis
			: vec3(0.60, 0.74, 0.96) * (sharp_glint * 0.45 + broad_glint * 0.10) * moon_vis;
		float clear_glint = clamp(1.0 - cloud_coverage * 0.72, 0.06, 1.0)
			* (1.0 - storm * 0.60) * (1.0 - weather_storm * 0.24);
		water += glint_col * gust * clear_glint * (1.0 - event_weight * leading_face * 0.65);
	}
	float foam_lit_scale = time_driver < 0.5 ? 1.0 : mix(0.62, 1.16, smoothstep(0.0, 0.80, daylight_factor));
	float wind_breaking = smoothstep(0.56, 0.94, wind);
	float crest_shape = smoothstep(0.24, 0.58, lift)
		* smoothstep(0.082, 0.204, length(wave_gradient - event_surface.yz));
	float foam_detail_fade = 1.0 - smoothstep(45.0, 260.0, distance_to_eye);
	if (quality > 0 && wind_breaking > 0.0 && distance_to_eye < 150.0) {
		float patch = smoothstep(0.56, 0.79,
			churn_foam(water_world.xz * 0.36 - vec2(0.18, 0.03) * sim_time, foam_detail_fade));
		water = mix(water, vec3(0.58, 0.65, 0.67) * foam_lit_scale, patch * crest_shape * wind_breaking
			* (1.0 - smoothstep(54.0, 150.0, distance_to_eye)) * 0.52);
	}
	// Heavy shadow along the towering wave face and underside so it looms darkly against the silver horizon break.
	float wall_shadow = event_weight * (crest_depth * 0.44 + leading_face * 0.26);
	water *= 1.0 - clamp(wall_shadow, 0.0, 0.62);
	if (tsunami_active && event_surface.x > tsunami_shape.x * 0.34) {
		float slope_mag = length(event_surface.yz);
		float upper_lip = smoothstep(tsunami_shape.x * 0.72, tsunami_shape.x * 0.97, event_surface.x);
		float mid_face = smoothstep(tsunami_shape.x * 0.36, tsunami_shape.x * 0.84, event_surface.x) * leading_face;
		float across_coord = dot(water_world.xz, across);
		float along_coord = dot(water_world.xz, tsunami_direction);
		// Wind-sheared & gravity-stretched coordinates along the steep wave face.
		vec2 flow_uv = vec2(
			across_coord * 0.34,
			along_coord * 0.18 - water_world.y * 0.30
		) - transport_velocity * 0.055;
		float churn = churn_foam(flow_uv, foam_detail_fade);
		float close_fade = 1.0 - smoothstep(18.0, 115.0, distance_to_eye);
		float streak_lace = churn;
		if (close_fade > 0.02) {
			vec2 streak_uv = vec2(
				across_coord * 0.92 + churn * 0.85,
				along_coord * 0.24 - water_world.y * 0.42 - sim_time * 0.42
			);
			float s1 = 1.0 - abs(cloud_noise(streak_uv * 2.6) * 2.0 - 1.0);
			float s2 = cloud_noise(streak_uv * 7.8 + vec2(s1 * 1.9, -churn * 1.5));
			streak_lace = mix(churn, clamp(pow(s1, 2.2) * 0.72 + s2 * 0.42, 0.0, 1.0), close_fade * 0.82);
		}
		// Aerated dark-teal turbulent subsurface band directly under the breaking lip.
		float aerated = (upper_lip * 0.68 + mid_face * 0.38)
			* smoothstep(0.40, 0.74, churn) * smoothstep(0.03, 0.20, slope_mag);
		water = mix(water, vec3(0.034, 0.114, 0.128) * (1.0 - storm * 0.22), aerated * 0.52);
		// View-dependent backlit emerald-teal subsurface translucency near the steep upper wave crest.
		vec3 horizon_back = normalize(vec3(-tsunami_direction.x, 0.16, -tsunami_direction.y));
		float view_to_horizon = pow(max(dot(-direction_to_eye, horizon_back), 0.0), 2.0);
		float thin_crest = smoothstep(tsunami_shape.x * 0.56, tsunami_shape.x * 0.96, event_surface.x);
		float steep_wall = smoothstep(0.035, 0.24, slope_mag);
		float wall_face = clamp(leading_face * 0.85 + upper_lip * 0.45, 0.0, 1.0);
		float transmission = (1.0 - fresnel * 0.68) * (0.35 + 0.65 * clamp((dot(normal, horizon_back) + 0.60) / 1.60, 0.0, 1.0));
		float optical_clarity = 0.72 + 0.36 * (1.0 - churn);
		float horizon_sss = (0.20 + 0.80 * view_to_horizon) * (0.72 + 0.28 * evening) * (1.0 - storm * 0.18);
		float lightning_sss = lightning_flash * (0.45 + 1.15 * pow(max(dot(-direction_to_eye, normalize(lightning_dir)), 0.0), 2.0));
		float sss_amount = thin_crest * steep_wall * wall_face * transmission * optical_clarity
			* (horizon_sss * 0.88 + lightning_sss * 1.25);
		vec3 sss_tint = mix(vec3(0.012, 0.145, 0.132), vec3(0.058, 0.375, 0.315),
			smoothstep(tsunami_shape.x * 0.68, tsunami_shape.x * 0.96, event_surface.x));
		sss_tint = mix(sss_tint, vec3(0.11, 0.46, 0.43), clamp(lightning_flash * 0.58, 0.0, 0.58));
		water += sss_tint * sss_amount;
		if (lightning_flash > 0.001) {
			water += vec3(0.28, 0.36, 0.48) * lightning_flash * upper_lip * leading_face * (0.25 + 0.75 * fresnel) * 0.45;
		}
		// Crisp lacy whitewater along the breaking crest lip and fine wind-sheared streaks down the dark face.
		float lip_mask = churn * (0.58 + 0.64 * streak_lace);
		float lip_foam = upper_lip * smoothstep(0.49, 0.66, lip_mask)
			* smoothstep(0.025, 0.18, slope_mag);
		float face_streaks = mid_face * smoothstep(0.56, 0.72, streak_lace * 0.72 + churn * 0.34)
			* smoothstep(0.10, 0.30, slope_mag) * 0.50;
		float whitewater = clamp(lip_foam * 0.88 + face_streaks, 0.0, 0.90);
		vec3 foam_color = mix(vec3(0.54, 0.64, 0.67), vec3(0.79, 0.85, 0.86),
			smoothstep(0.52, 0.78, streak_lace)) * (1.0 - storm * 0.18);
		water = mix(water, foam_color, whitewater);
	}
	if (within_city && stirring > 0.004) {
		// Direction-dependent breakup and renewal. The shared velocity is a
		// transport estimate, so no separate raster advection accumulates state.
		float age = sim_time - tsunami_timing.x;
		vec2 shifted = water_world.xz - tsunami_direction * age * 1.42;
		vec2 thread = shifted * vec2(0.42, 0.25);
		thread.y -= water_world.y * 0.26;
		float main_pattern = churn_foam(thread, foam_detail_fade);
		float cross_pattern = churn_foam(shifted * vec2(0.22, 0.50) - vec2(water_world.y * 0.16, 0.0), foam_detail_fade);
		float street_pattern = mix(main_pattern, cross_pattern, district.g * 0.75);
		float reach = clamp((water_world.z - river_profile.y) / max(river_profile.z, 1.0), 0.0, 1.0);
		float river_x = water_world.x - river_profile.x + river_profile.w * sin(PI * reach);
		float channel_pattern = churn_foam(vec2(river_x * 0.50, (water_world.z - age * 2.05) * 0.20), foam_detail_fade);
		float breakup = smoothstep(0.47, 0.71, mix(street_pattern, channel_pattern, channel));
		// Boost boiling whitewater where the surge slams into coastal towers and building facades.
		float building_impact = smoothstep(0.10, 0.78, district.r) * (1.0 - smoothstep(0.86, 1.0, district.r));
		float amount = stirring * (building_impact * 0.68 + slope_foam * 0.36 + channel * 0.24);
		amount *= 1.0 - smoothstep(180.0, 620.0, distance_to_eye) * 0.65;
		vec3 city_foam = vec3(0.66, 0.74, 0.74) * (1.0 - storm * 0.16);
		water = mix(water, city_foam, clamp(breakup * amount, 0.0, 0.88));
	}
	// A world-space patch of exterior surface foam, gated by contact and rise.
	if (dry_room_enabled && tsunami_active && water_world.y > dry_room_heights.x - 0.24) {
		vec2 center = (dry_room_bounds.xy + dry_room_bounds.zw) * 0.5;
		vec2 relative = water_world.xz - center;
		vec2 outside = max(abs(relative) - (dry_room_bounds.zw - dry_room_bounds.xy) * 0.5, vec2(0.0));
		float near_wall = 1.0 - smoothstep(0.12, 4.4, length(outside));
		if (near_wall > 0.0) {
			float rise = max(0.0, -dot(event_surface.yz, tsunami_direction) * tsunami_timing.z);
			float incoming_face = smoothstep(-0.42, 0.84,
				dot(-tsunami_direction, normalize(relative + vec2(0.001))));
			vec2 flow_offset = tsunami_direction * sim_time * 0.62;
			vec2 p = (relative - flow_offset) * vec2(1.78, 1.11);
			float lace = smoothstep(0.42, 0.68, churn_foam(p * 0.95, 1.0));
			float contact = smoothstep(dry_room_heights.x - 0.24, dry_room_heights.x + 0.19, water_world.y);
			float force = (0.16 + smoothstep(0.3, 5.1, rise) * 0.84) * mix(0.45, 1.0, incoming_face);
			water = mix(water, vec3(0.74, 0.80, 0.80) * (1.0 - storm * 0.14), clamp(lace * near_wall * contact * force, 0.0, 0.92));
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
		float lace = smoothstep(0.42, 0.72, churn_foam(streak * 0.92, foam_detail_fade));
		water = mix(water, vec3(0.66, 0.74, 0.74) * (1.0 - storm * 0.15), rim * lace *
			(0.22 + smoothstep(0.0, 3.4, drive) * 0.56) * smoothstep(0.02, 1.1, roof_relief));
	}
	if (vessel_center.w > 0.0) {
		vec2 hull = vessel_space(water_world.xz);
		if (abs(hull.x) < 17.5 && abs(hull.y) < 37.0) {
			float edge_distance = abs(abs(hull.x) - hull_beam(hull.y));
			float side = hull.x < 0.0 ? vessel_impact.x : vessel_impact.y;
			float spread = 1.0 - smoothstep(0.54, 2.1 + side * 5.6, edge_distance);
			float ends = 1.0 - smoothstep(22.0, 36.0, abs(hull.y));
			vec2 advect = vec2(hull.x * 1.21, hull.y * 0.52 - sim_time * (0.7 + side * 2.2));
			float lace = smoothstep(0.39, 0.70, churn_foam(advect * 0.95, 1.0));
			water = mix(water, vec3(0.75, 0.82, 0.82) * (1.0 - storm * 0.14), lace * spread * ends * (0.18 + side * 0.82));
		}
	}
	float clarity_haze = time_driver < 0.5 ? 1.0 : mix(1.68, 0.30, clamp(sky_clarity, 0.0, 1.0)) * (1.0 + weather_storm * 0.35);
	float haze_rate = mix(0.00175, 0.00032, event_weight) * clarity_haze;
	float haze = 1.0 - exp(-distance_to_eye * haze_rate);
	ALBEDO = mix(water, horizon_color(), haze);
	if (!FRONT_FACING) {
		float underside = pow(abs(dot(normal, direction_to_eye)), 1.5);
		vec3 filtered_light = mix(vec3(0.006, 0.028, 0.044), vec3(0.022, 0.105, 0.128), underside)
			* (1.0 - storm * 0.28);
		ALBEDO = mix(filtered_light, vec3(0.014, 0.052, 0.072) * (1.0 - storm * 0.25),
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
