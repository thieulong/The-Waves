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
uniform vec4 sheltered_swell;
uniform vec2 offshore_wavelengths;
uniform vec2 offshore_amplitudes;
uniform vec2 offshore_headings[2];

vec3 ordinary_surface(vec2 position_xz) {
	vec3 surface = vec3(sea_level, 0.0, 0.0);
	float radius = length(position_xz);
	vec2 radial_direction = position_xz / max(radius, 0.001);
	vec2 inlet_offset = position_xz - sheltered_swell.xy;
	float inlet_radius = length(inlet_offset);
	float inlet_blend = clamp((inlet_radius - 42.0) / 51.0, 0.0, 1.0);
	float inlet_weight = sheltered_swell.z * (1.0 - inlet_blend * inlet_blend * (3.0 - 2.0 * inlet_blend));
	vec2 inlet_gradient = -6.0 * inlet_blend * (1.0 - inlet_blend) / 51.0
		* sheltered_swell.z * inlet_offset / max(inlet_radius, 0.001);
	for (int index = 0; index < 4; index++) {
		// Both the weight and its derivative are exactly zero beyond the fade.
		if (radius >= detail_fade_end[index] && (inlet_blend >= 1.0 || sheltered_swell.z == 0.0)) {
			continue;
		}
		float phase = wave_numbers[index] * dot(directions[index], position_xz)
			- frequencies[index] * sim_time + phases[index];
		float amplitude = amplitudes[index] * swell;
		float shape = sin(phase) - 0.25 * steepness[index] * cos(2.0 * phase);
		float slope = cos(phase) + 0.5 * steepness[index] * sin(2.0 * phase);
		float span = detail_fade_end[index] - detail_fade_start[index];
		float blend = clamp((radius - detail_fade_start[index]) / span, 0.0, 1.0);
		float weight = 1.0 - blend * blend * (3.0 - 2.0 * blend);
		float weight_slope = -6.0 * blend * (1.0 - blend) / span;
		weight += inlet_weight;
		surface.x += amplitude * weight * shape;
		surface.yz += amplitude * (weight * slope * wave_numbers[index] * directions[index]
			+ shape * (weight_slope * radial_direction + inlet_gradient));
	}
	if (river_profile.z > 0.0 && position_xz.y < river_profile.y) {
		float offshore = clamp((river_profile.y - position_xz.y) / 325.0, 0.0, 1.0);
		float weight = offshore * offshore * (3.0 - 2.0 * offshore);
		float weight_gradient = -6.0 * offshore * (1.0 - offshore) / 325.0;
		for (int index = 0; index < 2; index++) {
			float k = TAU / offshore_wavelengths[index];
			vec2 heading = offshore_headings[index];
			float phase = dot(heading, position_xz) * k - sqrt(9.81 * k) * sim_time + float(index) * 2.3;
			float lift = offshore_amplitudes[index] * swell * sin(phase);
			float slope = offshore_amplitudes[index] * swell * weight * cos(phase);
			surface += vec3(lift * weight, slope * k * heading + vec2(0.0, lift * weight_gradient));
		}
	}
	return surface;
}


vec3 ocean_surface(vec2 position_xz) {
	return ordinary_surface(position_xz) + tsunami_surface(position_xz, sim_time);
}
