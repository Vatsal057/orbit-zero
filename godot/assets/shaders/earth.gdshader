shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Procedural Earth: continents + clouds from 3D value noise over the
// sphere direction, atmosphere fresnel rim, day/night terminator with
// warm city lights on the night side. No textures, no flat blue disc.
// The sphere is rotated slowly by scripts/earth.gd; clouds drift
// independently with TIME. Sun direction is in object space and is
// updated by earth.gd to match the scene sun (default: from -Z/+Y).
//
// Cycle 3: domain-warped continents at several scales with separate
// island landmasses, broken cloud cover (two multiplied scales), and
// a thinner, softer atmosphere rim. No single blobby continent, no
// single cloud blob.

uniform vec3 sun_direction : source_color = vec3(0.35, 0.45, -0.82);
uniform float cloud_speed : hint_range(0.0, 0.05) = 0.008;
uniform float city_light_strength : hint_range(0.0, 3.0) = 1.4;

varying vec3 v_dir;
varying vec3 v_world_normal;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_dir = normalize(VERTEX);
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 dir = normalize(v_dir);
	vec3 sun = normalize(sun_direction);

	// Continents: domain warping bends the noise field so coastlines
	// fold into separate landmasses with bays and inlets, and two
	// higher-frequency octaves break up any single blob.
	vec3 warp = vec3(
		fbm(dir * 2.0),
		fbm(dir * 2.0 + vec3(4.1, 1.3, 7.7)),
		fbm(dir * 2.0 + vec3(8.9, 3.5, 2.2))) - 0.5;
	vec3 warped = dir * 3.0 + warp * 1.1;
	float field = fbm(warped) * 0.60
		+ fbm(dir * 9.0 + vec3(5.0)) * 0.25
		+ fbm(dir * 18.0 + vec3(9.0)) * 0.15;
	float land_mask = smoothstep(0.505, 0.525, field);
	float coast = smoothstep(0.49, 0.51, field) - smoothstep(0.525, 0.55, field);
	// Separate island landmasses: an independent high-frequency field
	// that only shows where the main field is ocean.
	float isl = fbm(dir * 16.0 + vec3(21.0, 3.0, 13.0));
	float island_mask = smoothstep(0.63, 0.67, isl) * smoothstep(0.52, 0.44, field);
	land_mask = max(land_mask, island_mask);

	// Ocean: deeper, more saturated blue with subtle variation; land:
	// muted green/brown with more contrast between the two.
	vec3 ocean = mix(vec3(0.008, 0.05, 0.14), vec3(0.02, 0.11, 0.26), field);
	vec3 land_a = vec3(0.10, 0.14, 0.06);
	vec3 land_b = vec3(0.23, 0.19, 0.11);
	vec3 land = mix(land_a, land_b, fbm(dir * 5.0 + vec3(11.0)));
	// Deserts / dry bands near the tropics, restrained.
	float dry = smoothstep(0.55, 0.75, fbm(dir * 3.0 + vec3(7.0)))
		* smoothstep(0.55, 0.25, abs(dir.y));
	land = mix(land, vec3(0.32, 0.26, 0.16), dry * 0.6);
	vec3 albedo = mix(ocean, land, land_mask);
	albedo = mix(albedo, vec3(0.16, 0.19, 0.14), coast * 0.5);

	// Ice caps + polar sea ice.
	float ice = smoothstep(0.78, 0.88, abs(dir.y) + fbm(dir * 6.0) * 0.12);
	albedo = mix(albedo, vec3(0.82, 0.86, 0.89), ice);

	// Clouds: two multiplied scales so cover breaks into separate
	// patches and swirls instead of one blob; coverage reduced so
	// oceans and land stay visible through the window.
	vec3 cloud_p = dir * 3.4 + vec3(TIME * cloud_speed, 0.0, TIME * cloud_speed * 0.4);
	float cloud_a = smoothstep(0.56, 0.72, fbm(cloud_p));
	float cloud_b = smoothstep(0.52, 0.74, fbm(cloud_p * 2.3 + vec3(13.0, 5.0, 7.0)));
	float cloud = cloud_a * cloud_b;
	cloud *= 0.75 + 0.25 * smoothstep(0.3, 0.0, abs(dir.y - 0.25));
	vec3 cloud_col = vec3(0.86, 0.88, 0.90);
	albedo = mix(albedo, cloud_col, cloud * 0.62);

	// Day / night terminator.
	vec3 n = normalize(v_world_normal);
	float day = smoothstep(-0.08, 0.25, dot(n, sun));
	vec3 day_col = albedo * (0.12 + 1.05 * day);
	// Slight warm tint near the terminator (sunrise/sunset limb).
	float terminator = exp(-abs(dot(n, sun)) * 9.0);
	day_col += vec3(0.10, 0.05, 0.015) * terminator * (1.0 - cloud * 0.5);

	// Night-side city lights: speckle only on land, only at night.
	float speckle = step(0.985, hash13(floor(dir * 220.0)));
	float city = speckle * land_mask * (1.0 - ice) * (1.0 - day);
	vec3 night_col = albedo * 0.02 + vec3(1.0, 0.72, 0.38) * city * city_light_strength;
	vec3 col = mix(night_col, day_col, day);
	col = mix(col, cloud_col * (0.05 + 0.9 * day), cloud * 0.35 * (1.0 - day * 0.4));

	// Atmosphere fresnel rim: thinner and softer than before (higher
	// power, lower strength) so the limb reads as air, not a hard rim.
	float fresnel = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.5);
	vec3 atmo = vec3(0.25, 0.48, 0.85);
	col += atmo * fresnel * (0.18 + 0.70 * day);
	col += atmo * terminator * fresnel * 0.3;

	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	EMISSION = col * 0.0 + atmo * fresnel * 0.30 + vec3(1.0, 0.72, 0.38) * city * 0.6 * (1.0 - day);
}
