#include "res://dreams/the_waves/shaders/tsunami_profile.gdshaderinc"

uniform vec2 directions[4];
uniform vec4 wave_numbers;
uniform vec4 frequencies;
uniform vec4 amplitudes;
uniform vec4 steepness;
uniform vec4 phases;
uniform vec4 detail_fade_start;
uniform vec4 detail_fade_end;
uniform float sea_level;
uniform float sim_time;
uniform float swell;

vec3 ordinary_surface(vec2 position_xz) {
	vec3 surface = vec3(sea_level, 0.0, 0.0);
	float radius = length(position_xz);
	vec2 radial_direction = position_xz / max(radius, 0.001);
	for (int index = 0; index < 4; index++) {
		float phase = wave_numbers[index] * dot(directions[index], position_xz)
			- frequencies[index] * sim_time + phases[index];
		float amplitude = amplitudes[index] * swell;
		float shape = sin(phase) - 0.25 * steepness[index] * cos(2.0 * phase);
		float slope = cos(phase) + 0.5 * steepness[index] * sin(2.0 * phase);
		float span = detail_fade_end[index] - detail_fade_start[index];
		float blend = clamp((radius - detail_fade_start[index]) / span, 0.0, 1.0);
		float weight = 1.0 - blend * blend * (3.0 - 2.0 * blend);
		float weight_slope = -6.0 * blend * (1.0 - blend) / span;
		surface.x += amplitude * weight * shape;
		surface.yz += amplitude * (weight * slope * wave_numbers[index] * directions[index]
			+ weight_slope * shape * radial_direction);
	}
	return surface;
}


vec3 ocean_surface(vec2 position_xz) {
	return ordinary_surface(position_xz) + tsunami_surface(position_xz, sim_time);
}
