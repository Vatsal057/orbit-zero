shader_type sky;

// Deep-black space sky with round, soft point stars of varied
// brightness, size and tint. Each star is a small disc placed at a
// random offset inside its direction cell, with a smooth falloff, so
// no cell is ever filled and no rectangles or dashes appear. Used
// only by the WorldEnvironment in scenes/shuttle_interior.tscn so the
// Earth window and airlock look out onto space. No textures.

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 star_layer(vec3 d, float freq, float density, float size, float strength) {
	vec3 p = d * freq;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	// Random offset inside the cell: the star sits off-centre, so the
	// disc never fills the cell and stars do not line up on a grid.
	vec3 off = vec3(
		hash13(cell),
		hash13(cell + vec3(1.7, 9.2, 3.1)),
		hash13(cell + vec3(4.3, 2.9, 7.7))) - 0.5;
	off *= 0.8;
	float dist = length(f - off);
	float h = hash13(cell + vec3(7.0, 3.0, 1.0));
	float present = step(density, h);
	// Round soft disc: full at the centre, fading to nothing at size.
	float core = smoothstep(size, size * 0.2, dist);
	float bright = 0.3 + 0.7 * hash13(cell + vec3(3.0, 1.0, 5.0));
	vec3 tint = mix(vec3(0.82, 0.87, 1.0), vec3(1.0, 0.90, 0.74),
		hash13(cell + vec3(9.0, 4.0, 2.0)));
	return tint * core * present * bright * strength;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = vec3(0.004, 0.005, 0.010);
	// Dense faint stars, small discs.
	col += star_layer(d, 160.0, 0.996, 0.16, 0.9);
	// Sparser brighter stars, slightly larger discs.
	col += star_layer(d, 90.0, 0.985, 0.22, 0.6);
	COLOR = col;
}
