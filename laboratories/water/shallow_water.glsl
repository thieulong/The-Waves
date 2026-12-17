#[compute]
#version 450

// State is water depth, depth-integrated X/Z momentum, and bed elevation.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, std430) readonly buffer OldWater { vec4 cells[]; } previous_water;
layout(set = 0, binding = 1, std430) writeonly buffer NewWater { vec4 cells[]; } next_water;
layout(set = 0, binding = 2, std430) buffer BoundaryBudget { float volume[]; } budget;
layout(push_constant, std430) uniform Parameters {
	int size;
	int open_ends;
	float dt;
	float dx;
	float inlet_level;
	float inlet_speed;
	float outlet_level;
	float drag;
} params;

const float G = 9.81;
const float DRY = 0.00004;
const float WALL = 1000.0;

vec2 velocity(vec3 water) {
	return water.x > DRY ? water.yz / water.x : vec2(0.0);
}

vec4 ghost(vec4 center, ivec2 cell, ivec2 normal) {
	bool outside = any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, ivec2(params.size)));
	if (!outside) {
		vec4 neighbor = previous_water.cells[cell.y * params.size + cell.x];
		if (neighbor.w < WALL) {
			return neighbor;
		}
	} else if (params.open_ends != 0 && normal.y != 0) {
		float level = normal.y < 0 ? params.inlet_level : params.outlet_level;
		float depth = max(0.0, level - center.w);
		float speed = normal.y < 0 ? params.inlet_speed : velocity(center.xyz).y;
		return vec4(depth, 0.0, depth * speed, center.w);
	}
	vec2 axis = vec2(normal);
	return vec4(center.x, center.yz - 2.0 * dot(center.yz, axis) * axis, center.w);
}

vec3 physical_flux(vec3 water, vec2 normal) {
	float q = dot(normal, water.yz);
	return vec3(q, q * velocity(water) + normal * (0.5 * G * water.x * water.x));
}

// Hydrostatic reconstruction balances pressure over discontinuous bathymetry.
vec3 hydrostatic_flux(vec4 center, vec4 neighbor, vec2 normal) {
	float raised_bed = max(center.w, neighbor.w);
	float h_inside = max(0.0, center.x + center.w - raised_bed);
	float h_outside = max(0.0, neighbor.x + neighbor.w - raised_bed);
	vec2 inside = velocity(center.xyz);
	vec2 outside = velocity(neighbor.xyz);
	vec3 left = vec3(h_inside, h_inside * inside);
	vec3 right = vec3(h_outside, h_outside * outside);
	float wave_speed = max(abs(dot(inside, normal)) + sqrt(G * h_inside),
		abs(dot(outside, normal)) + sqrt(G * h_outside));
	vec3 flux = 0.5 * (physical_flux(left, normal) + physical_flux(right, normal)
		- wave_speed * (right - left));
	flux.yz += normal * (0.5 * G * (center.x * center.x - h_inside * h_inside));
	return flux;
}

void main() {
	ivec2 cell = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(cell, ivec2(params.size)))) {
		return;
	}
	int index = cell.y * params.size + cell.x;
	vec4 center = previous_water.cells[index];
	if (center.w >= WALL) {
		next_water.cells[index] = center;
		return;
	}
	ivec2 west = ivec2(-1, 0), east = ivec2(1, 0);
	ivec2 south = ivec2(0, -1), north = ivec2(0, 1);
	vec3 flux_south = hydrostatic_flux(center, ghost(center, cell + south, south), vec2(south));
	vec3 flux_north = hydrostatic_flux(center, ghost(center, cell + north, north), vec2(north));
	vec3 flux = flux_south + flux_north
		+ hydrostatic_flux(center, ghost(center, cell + west, west), vec2(west))
		+ hydrostatic_flux(center, ghost(center, cell + east, east), vec2(east));
	vec3 updated = center.xyz - (params.dt / params.dx) * flux;
	updated.x = max(updated.x, 0.0);
	updated.yz = updated.x > DRY ? updated.yz / (1.0 + params.dt * params.drag) : vec2(0.0);
	next_water.cells[index] = vec4(updated, center.w);
	if (cell.y == 0) {
		budget.volume[cell.x] -= flux_south.x * params.dt * params.dx;
	} else if (cell.y == params.size - 1) {
		budget.volume[params.size + cell.x] -= flux_north.x * params.dt * params.dx;
	}
}
