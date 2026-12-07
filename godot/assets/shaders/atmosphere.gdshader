shader_type spatial;
render_mode cull_back, unshaded, depth_draw_never;

// Thin blue atmosphere halo around the Earth sphere. The shell is a
// slightly larger sphere; only the grazing limb is opaque, so the disc
// centre stays clear and the halo extends just past the planet edge.
// Cycle 3: steeper falloff and lower peak alpha for a thinner, softer
// rim. No textures, no external assets.

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.30, 0.52, 0.95);
	ALPHA = rim * 0.6;
}
