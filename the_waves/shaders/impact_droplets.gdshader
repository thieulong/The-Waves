shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float event_time;
uniform float intensity;
uniform vec2 patch_size = vec2(4.0, 0.8);
uniform float reach = 2.4;
uniform float height = 3.0;
uniform float random_offset;
uniform float radius_scale = 1.0;
uniform int spray_mode = 0;
uniform float storm_darkening = 0.0;
uniform int quality = 1;

varying float droplet_alpha;
varying float mist_softness;
varying float particle_seed;
varying float particle_life;
varying float particle_layer;
varying vec3 local_dir;
varying vec3 world_pos;

float seed_hash(float seed) {
	return fract(sin(seed * 63.726) * 43217.63);
}

float hash21(vec2 p) {
	vec3 m = fract(vec3(p.xyx) * 0.1031);
	m += dot(m, m.yzx + 33.33);
	return fract((m.x + m.y) * m.z);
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

float billow_fbm(vec2 p, int octaves) {
	float total = 0.0;
	float amp = 0.54;
	float freq = 1.0;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		if (i >= octaves) {
			break;
		}
		total += value_noise(p * freq) * amp;
		p = rot * p + vec2(13.7, 7.3);
		freq *= 2.08;
		amp *= 0.48;
	}
	return total;
}

float linear_scene_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_texture, uv).r;
	vec4 view_pt = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view_pt.z / max(view_pt.w, 0.00001);
}

void vertex() {
	float index = float(INSTANCE_ID) + random_offset;
	float group = floor(index * 0.18);
	float size_seed = seed_hash(index + 0.11);
	float lateral_seed = seed_hash(index + 0.46);
	float rise_seed = seed_hash(index + 0.93);
	float depth_seed = seed_hash(index + 1.73);
	float layer_seed = seed_hash(index + 2.87);
	float freckle = seed_hash(group + 3.19);

	local_dir = normalize(VERTEX);
	particle_seed = size_seed * 17.3 + lateral_seed * 9.1;
	particle_layer = layer_seed;

	if (spray_mode == 1) {
		// Multi-layer breaking spray curtain riding the curved tsunami wave front:
		// Layer 0 (layer_seed < 0.45): dense boiling base mist & forward-surging spray sheet
		// Layer 1 (0.45..0.80): tall billowing wind-sheared breaking curtain
		// Layer 2 (> 0.80): high airy backlit spindrift veil streaming off the crest
		float is_base = 1.0 - step(0.45, layer_seed);
		float is_veil = step(0.80, layer_seed);
		float is_curtain = (1.0 - is_base) * (1.0 - is_veil);

		float rate = mix(0.20, 0.34, is_veil) + rise_seed * 0.22;
		float life = fract(event_time * rate + seed_hash(index + 9.21));
		particle_life = life;

		float along_x = (lateral_seed - 0.5) * patch_size.x + (freckle - 0.5) * 28.0;
		// Match the wave crest lateral bend so the spray bank hugs the advancing wall.
		float crest_bend = 16.0 * sin(along_x * 0.012) + 6.0 * sin(along_x * 0.031);

		float rise_scale = is_base * 0.52 + is_curtain * 1.05 + is_veil * 1.48;
		float rise = height * rise_scale * (0.16 + rise_seed * 0.84) * sin(pow(life, 0.82) * PI);
		float wind_shear = (is_curtain * 10.0 + is_veil * 24.0) * life * life;
		float forward = reach * (life * (1.05 + is_veil * 0.45) - 0.16)
			+ (depth_seed - 0.5) * patch_size.y + wind_shear;

		vec3 center = vec3(
			along_x + sin(event_time * 0.62 + group) * (4.5 + is_veil * 6.0),
			rise * (0.46 + intensity * 0.54) - life * life * (2.4 - is_veil * 1.2) + is_veil * height * 0.28,
			crest_bend + forward
		);
		vec3 world_center = (MODEL_MATRIX * vec4(center, 1.0)).xyz;
		float cam_dist = length(CAMERA_POSITION_WORLD - world_center);
		// Collapse puffs very close to the observer to avoid full-screen overdraw during crest pass.
		float near_fade = smoothstep(22.0, 74.0, cam_dist);

		float base_puff = mix(11.0, 26.5, size_seed) * radius_scale * (0.72 + life * 0.90);
		float puff = base_puff * (is_base * 1.22 + is_curtain * 1.08 + is_veil * 1.32) * near_fade;
		vec3 stretch = vec3(
			puff * (1.75 + is_base * 0.40),
			puff * (0.78 + is_curtain * 0.34 - is_veil * 0.12),
			puff * (1.25 + is_veil * 0.48)
		);
		VERTEX = VERTEX * stretch + center;
		float layer_alpha = is_base * 0.26 + is_curtain * 0.22 + is_veil * 0.15;
		droplet_alpha = (layer_alpha + 0.14 * size_seed) * smoothstep(0.0, 0.18, life)
			* (1.0 - smoothstep(0.54, 1.0, life)) * intensity * near_fade;
		mist_softness = mix(1.65, 2.05, is_veil);
	} else if (spray_mode == 2) {
		// Boiling coastal tower impact plumes & street-mouth wrap clouds:
		// Core column (layer_seed < 0.62): towering upward-erupting spray crown
		// Street-mouth wrap (layer_seed >= 0.62): low-to-mid boiling lateral surge billows
		float is_wrap = step(0.62, layer_seed);
		float life = fract(event_time * (0.28 + rise_seed * 0.32 + is_wrap * 0.08) + seed_hash(index + 9.21));
		particle_life = life;

		float fan_mult = mix(1.35, 2.35, is_wrap);
		float fan = (life * 1.30 + 0.16) * (lateral_seed - 0.5) * reach * fan_mult;
		float target_h = height * mix(1.08, 0.48, is_wrap);
		float plume_y = target_h * (0.26 + rise_seed * 0.74) * (1.0 - pow(1.0 - life, 2.2));
		float arc_drop = life * life * target_h * mix(0.24, 0.30, is_wrap);
		float pulse = 0.76 + 0.24 * sin(event_time * (2.4 + freckle) + group);
		vec3 center = vec3(
			(freckle - 0.5) * patch_size.x * mix(1.0, 1.55, is_wrap) + fan,
			(plume_y - arc_drop) * (0.45 + intensity * 0.55) - is_wrap * 6.0,
			(depth_seed - 0.5) * patch_size.y + reach * life * (0.22 + depth_seed * 0.92)
		);
		float puff = mix(7.2, 17.5, size_seed) * radius_scale * (0.64 + life * 0.96);
		vec3 stretch = vec3(
			puff * mix(1.18, 1.62, is_wrap),
			puff * mix(1.54 - life * 0.42, 0.96 + life * 0.18, is_wrap),
			puff * mix(1.15, 1.42, is_wrap)
		);
		VERTEX = VERTEX * stretch + center;
		droplet_alpha = (0.22 + 0.20 * size_seed) * smoothstep(0.0, 0.14, life)
			* (1.0 - smoothstep(0.48, 1.0, life)) * intensity * pulse;
		mist_softness = mix(1.65, 1.95, is_wrap);
	} else {
		// Local glass/roof/ship impact spray: 72% crisp water droplets + 28% soft aerated spray wisps.
		float is_mist = step(0.72, layer_seed);
		float life = fract(event_time * (mix(0.85, 0.58, is_mist) + rise_seed * 0.78) + seed_hash(index + 9.21));
		particle_life = life;

		float spread = (life * 1.43 + 0.1) * (lateral_seed - 0.5) * reach * mix(0.72, 0.95, is_mist);
		float rise = height * (0.16 + rise_seed * 0.84) * life * (4.0 - 4.0 * life);
		float burst = 0.62 + 0.38 * sin(event_time * (4.1 + freckle) + group);
		vec3 center = vec3(
			(freckle - 0.5) * patch_size.x + spread,
			rise * (0.34 + intensity * 0.66) - life * life * mix(0.33, 0.18, is_mist),
			patch_size.y * (lateral_seed - 0.5) + reach * life * (0.31 + lateral_seed)
		);
		float drop_r = mix(0.007, 0.044, size_seed * size_seed) * radius_scale * (0.54 + intensity * 0.62);
		float mist_r = mix(0.14, 0.42, size_seed) * radius_scale * (0.55 + life * 0.75);
		float radius = mix(drop_r, mist_r, is_mist);
		VERTEX = VERTEX * vec3(
			radius * mix(1.0, 1.35, is_mist),
			radius * mix(1.15 + abs(1.0 - 2.0 * life) * 1.35, 0.95 + life * 0.25, is_mist),
			radius * mix(1.0, 1.25, is_mist)
		) + center;
		droplet_alpha = mix(0.24 + 0.38 * size_seed, 0.14 + 0.16 * size_seed, is_mist)
			* smoothstep(0.02, 0.15, life) * (1.0 - smoothstep(0.49, 0.99, life)) * intensity * burst;
		mist_softness = mix(1.25, 1.75, is_mist);
	}

	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float storm = clamp(storm_darkening, 0.0, 1.0);
	float ndv = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float edge = pow(ndv, mist_softness);

	// Soft depth fade against opaque buildings, ground, and ocean surface so clouds never cut hard lines.
	float scene_z = linear_scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = -VERTEX.z;
	float depth_diff = max(scene_z - frag_z, 0.0);
	float soft_range = spray_mode == 1 ? 6.5 : (spray_mode == 2 ? 4.2 : 0.24);
	float depth_fade = smoothstep(0.0, soft_range, depth_diff);

	float alpha_out = droplet_alpha * edge * depth_fade;
	vec3 spray_color;
	float rough_out;
	float spec_out;
	float emit_scale;

	if (spray_mode >= 1) {
		// Volumetric-feeling billowing multi-octave noise alpha & emerald-silver storm lighting.
		int octaves = quality >= 2 ? 3 : 2;
		vec2 swirl_uv = local_dir.xy * 1.45 + vec2(local_dir.z * 0.95, -particle_life * 1.05)
			+ vec2(particle_seed * 0.37, -event_time * 0.14);
		vec2 world_uv = world_pos.xz * (spray_mode == 1 ? 0.024 : 0.042)
			+ vec2(world_pos.y * 0.032, -event_time * 0.18);
		float n_local = billow_fbm(swirl_uv, octaves);
		float n_world = value_noise(world_uv + vec2(n_local * 1.2, -n_local * 0.9));
		float cloud_density = mix(n_local, n_world, 0.48);

		// Soft volumetric erosion so overlapping puffs fuse into continuous sea-spray curtains & plumes.
		float erode = mix(0.12, 0.34, particle_life);
		float cloud_mask = smoothstep(erode, erode + 0.62, cloud_density * (0.60 + 0.58 * edge));
		alpha_out = droplet_alpha * cloud_mask * smoothstep(0.02, 0.62, edge) * depth_fade;

		// Backlit emerald-silver storm lighting: darker slate-emerald underside, luminous silver-emerald crown & rim.
		float top_lit = clamp(local_dir.y * 0.5 + 0.5, 0.0, 1.0);
		float rim_backlit = pow(1.0 - ndv, 1.65) * (0.45 + 0.55 * top_lit);
		vec3 shadow_teal = vec3(0.20, 0.31, 0.34);
		vec3 mid_mist = vec3(0.49, 0.61, 0.64);
		vec3 silver_crown = vec3(0.74, 0.84, 0.84);
		spray_color = mix(shadow_teal, mid_mist, clamp(top_lit * 0.72 + cloud_density * 0.35, 0.0, 1.0));
		spray_color = mix(spray_color, silver_crown, clamp(rim_backlit * 0.62 + top_lit * 0.28, 0.0, 0.85));
		spray_color *= 1.0 - storm * 0.20;
		rough_out = 0.88;
		spec_out = 0.10;
		emit_scale = mix(0.14, 0.24, rim_backlit);
	} else {
		float is_mist = step(0.72, particle_layer);
		if (is_mist > 0.5) {
			vec2 m_uv = local_dir.xy * 2.4 + vec2(particle_seed * 0.5, -event_time * 0.45);
			float m_noise = billow_fbm(m_uv, quality >= 2 ? 3 : 2);
			float m_mask = smoothstep(0.24, 0.76, m_noise * (0.55 + 0.65 * edge));
			alpha_out = droplet_alpha * m_mask * depth_fade;
		}
		vec3 drop_col = mix(vec3(0.62, 0.76, 0.79), vec3(0.74, 0.83, 0.84), clamp(local_dir.y * 0.5 + 0.5, 0.0, 1.0));
		spray_color = drop_col * (1.0 - storm * 0.20);
		rough_out = mix(0.22, 0.82, is_mist);
		spec_out = mix(0.70, 0.14, is_mist);
		emit_scale = mix(0.18, 0.14, is_mist);
	}

	ALBEDO = spray_color;
	EMISSION = spray_color * emit_scale;
	ROUGHNESS = rough_out;
	SPECULAR = spec_out;
	ALPHA = clamp(alpha_out, 0.0, 0.86);
}
