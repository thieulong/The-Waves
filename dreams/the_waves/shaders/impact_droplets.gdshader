shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float event_time;
uniform float intensity;
uniform vec2 patch_size = vec2(4.0, 0.8);
uniform float reach = 2.4;
uniform float height = 3.0;
uniform float random_offset;
uniform float radius_scale = 1.0;
varying float droplet_alpha;

float seed_hash(float seed) {
	return fract(sin(seed * 63.726) * 43217.63);
}

void vertex() {
	float index = float(INSTANCE_ID) + random_offset;
	float group = floor(index * 0.18);
	float size_seed = seed_hash(index + 0.11);
	float lateral_seed = seed_hash(index + 0.46);
	float rise_seed = seed_hash(index + 0.93);
	float freckle = seed_hash(group + 3.19);
	float life = fract(event_time * (0.80 + rise_seed * 0.77) + seed_hash(index + 9.21));
	float spread = (life * 1.43 + 0.1) * (lateral_seed - 0.5) * reach * 0.72;
	float rise = height * (0.16 + rise_seed * 0.84) * life * (4.0 - 4.0 * life);
	float burst = 0.6 + 0.4 * sin(event_time * (4.1 + freckle) + group);
	vec3 center = vec3((freckle - 0.5) * patch_size.x + spread,
		rise * (0.34 + intensity * 0.66) - life * life * 0.33,
		patch_size.y * (lateral_seed - 0.5) + reach * life * (0.31 + lateral_seed));
	float radius = mix(0.008, 0.052, size_seed * size_seed) * radius_scale * (0.53 + intensity * 0.6);
	VERTEX = VERTEX * vec3(radius, radius * (1.2 + abs(1.0 - 2.0 * life) * 1.4), radius) + center;
	droplet_alpha = (0.27 + 0.44 * size_seed) * smoothstep(0.02, 0.15, life)
		* (1.0 - smoothstep(0.49, 0.99, life)) * intensity * burst;
}

void fragment() {
	vec3 water = vec3(0.61, 0.75, 0.79);
	ALBEDO = water;
	EMISSION = water * 0.18;
	ROUGHNESS = 0.28;
	SPECULAR = 0.65;
	ALPHA = droplet_alpha;
}
