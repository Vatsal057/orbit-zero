class_name OZMaterials
extends RefCounted
## Module A materials: every func returns a textured StandardMaterial3D
## built from the procedural PNGs in res://assets/textures/ (see
## tools/generate_textures.py). No flat-colour-only material is returned
## for a large surface: each textured material carries albedo + roughness
## + normal maps. Roughness textures already encode their values, so the
## scalar roughness is 1.0 (a multiplier); metallic is the per-material
## value. Materials are cached so repeated calls share one instance.

const TEX_DIR := "res://assets/textures/"

static var _cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	var t: Texture2D = load(path)
	return t


static func _make(key: String, albedo: String, rough: String, normal: String,
		metallic: float, uv_scale: float = 1.0, normal_scale: float = 0.6) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(TEX_DIR + albedo)
	m.roughness_texture = _tex(TEX_DIR + rough)
	m.normal_texture = _tex(TEX_DIR + normal)
	m.normal_scale = normal_scale
	m.metallic = metallic
	m.roughness = 1.0
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	_cache[key] = m
	return m


static func hull_painted() -> StandardMaterial3D:
	# M1: tiled 2x so panels read at real wall scale; low metallic so
	# walls do not mirror the sky blue, soft normals (no blotch).
	return _make("hull_painted", "hull_painted_albedo.png",
		"hull_painted_roughness.png", "hull_painted_normal.png", 0.12, 2.0, 0.5)


static func hull_worn() -> StandardMaterial3D:
	return _make("hull_worn", "hull_worn_albedo.png",
		"hull_worn_roughness.png", "hull_worn_normal.png", 0.25, 2.0, 0.5)


static func hull_worn_cargo() -> StandardMaterial3D:
	# Kestrel Hauler hull: same worn maps, near-zero metallic so the
	# big cylinder reads as painted metal under sun/earthshine,
	# not as a sky mirror split in two tones.
	return _make("hull_worn_cargo", "hull_worn_albedo.png",
		"hull_worn_roughness.png", "hull_worn_normal.png", 0.05, 2.0, 0.4)


static func metal_floor() -> StandardMaterial3D:
	return _make("metal_floor", "metal_floor_albedo.png",
		"metal_floor_roughness.png", "metal_floor_normal.png", 0.70, 3.0, 0.7)


static func metal_dark() -> StandardMaterial3D:
	return _make("metal_dark", "metal_dark_albedo.png",
		"metal_dark_roughness.png", "metal_dark_normal.png", 0.80)


static func metal_light() -> StandardMaterial3D:
	return _make("metal_light", "metal_light_albedo.png",
		"metal_light_roughness.png", "metal_light_normal.png", 0.85)


static func fabric() -> StandardMaterial3D:
	return _make("fabric", "fabric_albedo.png",
		"fabric_roughness.png", "fabric_normal.png", 0.0, 2.0)


static func plastic_dark() -> StandardMaterial3D:
	return _make("plastic_dark", "plastic_dark_albedo.png",
		"plastic_dark_roughness.png", "plastic_dark_normal.png", 0.0)


static func plastic_light() -> StandardMaterial3D:
	return _make("plastic_light", "plastic_light_albedo.png",
		"plastic_light_roughness.png", "plastic_light_normal.png", 0.0)


static func glass() -> StandardMaterial3D:
	if _cache.has("glass"):
		return _cache["glass"]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.82, 0.88, 0.16)
	m.metallic = 0.0
	m.roughness = 0.05
	m.no_depth_test = false
	_cache["glass"] = m
	return m


static func screen_off() -> StandardMaterial3D:
	# Dark glossy screen face: reuses the plastic_dark maps, tinted
	# darker, so it is textured rather than a flat colour.
	var m := _make("screen_off_base", "plastic_dark_albedo.png",
		"plastic_dark_roughness.png", "plastic_dark_normal.png", 0.1)
	# _make cached it under a different key; tint via a dedicated copy.
	if _cache.has("screen_off"):
		return _cache["screen_off"]
	var copy := m.duplicate() as StandardMaterial3D
	copy.albedo_color = Color(0.25, 0.28, 0.30, 1.0)
	copy.roughness = 0.35
	_cache["screen_off"] = copy
	return copy


static func rubber() -> StandardMaterial3D:
	return _make("rubber", "rubber_albedo.png",
		"rubber_roughness.png", "rubber_normal.png", 0.0)


static func solar_cell() -> StandardMaterial3D:
	# Solar array cells: low roughness so cells catch the sun.
	return _make("solar_cell", "solar_cell_albedo.png",
		"solar_cell_roughness.png", "solar_cell_normal.png", 0.45, 1.0, 0.4)


static func foil_gold() -> StandardMaterial3D:
	return _make("foil_gold", "foil_gold_albedo.png",
		"foil_gold_roughness.png", "foil_gold_normal.png", 0.55, 1.0, 0.8)


static func suit_shell() -> StandardMaterial3D:
	# Suit fabric shell: textured weave, matte, no mirror sheen.
	return _make("suit_shell", "fabric_albedo.png",
		"fabric_roughness.png", "fabric_normal.png", 0.0, 1.5, 0.4)


static func flat(color: Color, metallic: float = 0.2, roughness: float = 0.7) -> StandardMaterial3D:
	# Small detail parts (vents, frames, straps): one shared cache
	# per colour so detail geometry does not spawn a material each.
	var key: String = "flat_%s_%d_%d" % [color.to_html(false), int(metallic * 100.0), int(roughness * 100.0)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	_cache[key] = m
	return m


static func emissive(color: Color, energy: float = 1.2) -> StandardMaterial3D:
	# Lamps, beacons, screen glows: restrained, warm or signal colours.
	var key: String = "emissive_%s_%d" % [color.to_html(false), int(energy * 100.0)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.55)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.metallic = 0.0
	m.roughness = 0.4
	_cache[key] = m
	return m


static func label_material() -> StandardMaterial3D:
	return _make("label", "label_albedo.png",
		"label_roughness.png", "label_normal.png", 0.0)
