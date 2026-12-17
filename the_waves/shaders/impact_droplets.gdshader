shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float event_time;
uniform float intensity;
uniform vec2 patch_size = vec2(4.0, 0.8);
uniform float reach = 2.4;
uniform float height = 3.0;
uniform float random_offset;
uniform float radius_scale = 1.0;
uniform int spray_mode = 0;
uniform float storm_darkening = 0.0;

varying float droplet_alpha;
varying float mist_softness;

float seed_hash(float seed) {
	return fract(sin(seed * 63.726) * 43217.63);
}

void vertex() {
	float index = float(INSTANCE_ID) + random_offset;
	float group = floor(index * 0.18);
	float size_seed = seed_hash(index + 0.11);
	float lateral_seed = seed_hash(index + 0.46);
	float rise_seed = seed_hash(index + 0.93);
	float depth_seed = seed_hash(index + 1.73);
	float freckle = seed_hash(group + 3.19);

	if (spray_mode == 1) {
		// Travelling mist/spray curtain riding the curved tsunami wave front.
		float life = fract(event_time * (0.22 + rise_seed * 0.24) + seed_hash(index + 9.21));
		float along_x = (lateral_seed - 0.5) * patch_size.x + (freckle - 0.5) * 24.0;
		// Match the wave crest lateral bend so the spray bank hugs the advancing wall.
		float crest_bend = 16.0 * sin(along_x * 0.012) + 6.0 * sin(along_x * 0.031);
		float rise = height * (0.14 + rise_seed * 0.86) * sin(life * PI);
		float forward = reach * (life * 1.15 - 0.18) + (depth_seed - 0.5) * patch_size.y;
		vec3 center = vec3(
			along_x + sin(event_time * 0.65 + group) * 4.5,
			rise * (0.45 + intensity * 0.55) - life * life * 2.0,
			crest_bend + forward
		);
		vec3 world_center = (MODEL_MATRIX * vec4(center, 1.0)).xyz;
		float cam_dist = length(CAMERA_POSITION_WORLD - world_center);
		// Collapse puffs very close to the observer to avoid full-screen overdraw during crest pass.
		float near_fade = smoothstep(26.0, 82.0, cam_dist);
		float puff = mix(6.5, 18.0, size_seed) * radius_scale * (0.65 + life * 0.75) * near_fade;
		VERTEX = VERTEX * vec3(puff * 1.45, puff * 0.85, puff * 1.15) + center;
		droplet_alpha = (0.19 + 0.20 * size_seed) * smoothstep(0.0, 0.20, life)
			* (1.0 - smoothstep(0.55, 1.0, life)) * intensity * near_fade;
		mist_softness = 1.65;
	} else if (spray_mode == 2) {
		// Tall upward-erupting impact spray plumes at coastal towers.
		float life = fract(event_time * (0.32 + rise_seed * 0.34) + seed_hash(index + 9.21));
		float fan = (life * 1.25 + 0.14) * (lateral_seed - 0.5) * reach * 1.25;
		float plume_y = height * (0.30 + rise_seed * 0.70) * (1.0 - pow(1.0 - life, 2.1));
		float arc_drop = life * life * height * 0.22;
		float pulse = 0.75 + 0.25 * sin(event_time * (2.6 + freckle) + group);
		vec3 center = vec3(
			(freckle - 0.5) * patch_size.x + fan,
			(plume_y - arc_drop) * (0.45 + intensity * 0.55),
			(depth_seed - 0.5) * patch_size.y + reach * life * (0.25 + depth_seed * 0.85)
		);
		float puff = mix(4.2, 11.5, size_seed) * radius_scale * (0.55 + life * 0.85);
		VERTEX = VERTEX * vec3(puff, puff * (1.40 - life * 0.40), puff) + center;
		droplet_alpha = (0.26 + 0.28 * size_seed) * smoothstep(0.0, 0.14, life)
			* (1.0 - smoothstep(0.48, 1.0, life)) * intensity * pulse;
		mist_softness = 1.55;
	} else {
		// Local glass/roof/ship impact spray with finer droplets and softer mist puffs.
		float life = fract(event_time * (0.85 + rise_seed * 0.82) + seed_hash(index + 9.21));
		float spread = (life * 1.43 + 0.1) * (lateral_seed - 0.5) * reach * 0.72;
		float rise = height * (0.16 + rise_seed * 0.84) * life * (4.0 - 4.0 * life);
		float burst = 0.6 + 0.4 * sin(event_time * (4.1 + freckle) + group);
		vec3 center = vec3((freckle - 0.5) * patch_size.x + spread,
			rise * (0.34 + intensity * 0.66) - life * life * 0.33,
			patch_size.y * (lateral_seed - 0.5) + reach * life * (0.31 + lateral_seed));
		float radius = mix(0.006, 0.042, size_seed * size_seed) * radius_scale * (0.53 + intensity * 0.6);
		VERTEX = VERTEX * vec3(radius, radius * (1.15 + abs(1.0 - 2.0 * life) * 1.35), radius) + center;
		droplet_alpha = (0.22 + 0.38 * size_seed) * smoothstep(0.02, 0.15, life)
			* (1.0 - smoothstep(0.49, 0.99, life)) * intensity * burst;
		mist_softness = 1.35;
	}
}

void fragment() {
	float storm = clamp(storm_darkening, 0.0, 1.0);
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), mist_softness);
	vec3 spray_base = spray_mode == 0 ? vec3(0.64, 0.76, 0.80) : vec3(0.58, 0.67, 0.72);
	vec3 water = spray_base * (1.0 - storm * 0.24);
	ALBEDO = water;
	EMISSION = water * (spray_mode == 0 ? 0.16 : 0.12);
	ROUGHNESS = spray_mode == 0 ? 0.28 : 0.85;
	SPECULAR = spray_mode == 0 ? 0.65 : 0.12;
	ALPHA = clamp(droplet_alpha * edge, 0.0, 0.85);
}
