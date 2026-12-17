// Construct a view-space frame for the projected texture coordinates.
vec3 projected_normal(vec3 surface_normal, vec3 point, vec2 uv, vec3 encoded, float strength) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 tangent = cross(dy, surface_normal) * ux.x + cross(surface_normal, dx) * uy.x;
	vec3 bitangent = cross(dy, surface_normal) * ux.y + cross(surface_normal, dx) * uy.y;
	float magnitude = max(max(dot(tangent, tangent), dot(bitangent, bitangent)), 0.00000001);
	vec2 mapped = encoded.rg * 2.0 - 1.0;
	float upright = sqrt(max(0.12, 1.0 - dot(mapped, mapped)));
	return normalize(surface_normal * upright
		+ (tangent * mapped.x + bitangent * mapped.y) * (strength * inversesqrt(magnitude)));
}
