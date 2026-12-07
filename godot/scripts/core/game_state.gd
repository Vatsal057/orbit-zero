extends Node
## GameState autoload (Module D). Single source of truth for campaign state.
## No scene dependencies: works standalone. Other modules call the public
## funcs directly; SaveSystem serialises via to_dict()/from_dict().
## Defaults per CONTRACTS.md: credits=150, shuttle systems all on.

signal credits_changed(value: int)
signal reputation_changed(faction: String, value: int)
signal system_changed(system_name: String, enabled: bool)
signal flag_changed(key: String, value: Variant)
signal photo_added(entry: Dictionary)
signal discovery_added(id: String)
signal message_added(speaker: String, text: String)
signal upgrade_changed(id: String, owned: bool)

const SKILL_TRACKS: Array[String] = [
	"flight_ops", "eva", "engineering", "science", "logistics", "photo",
]
const SYSTEM_NAMES: Array[String] = ["lights", "power", "comms", "life_support"]

var credits: int = 150
var reputation: Dictionary = {"station": 0, "crew": 0, "mission_control": 0}
var flags: Dictionary = {}
var skills: Dictionary = {
	"flight_ops": 0, "eva": 0, "engineering": 0,
	"science": 0, "logistics": 0, "photo": 0,
}
var upgrades: Dictionary = {}
var discovered: Array = []
var discovery_texts: Dictionary = {}
var photo_log: Array = []
var messages: Array = []
# Session-only buffs from cabin activities (Doc 3.5): name -> expiry unix time.
var buffs: Dictionary = {}
var shuttle_systems: Dictionary = {
	"lights": true, "power": true, "comms": true, "life_support": true,
}

# Settings (accessibility / comfort, Doc 13). Persisted by SaveSystem.
var sensitivity: float = 1.0
var thrust_accel: float = 6.0
var auto_brake: bool = true
var reduced_motion: bool = false
var volume_db: float = -6.0
var touch_controls_enabled: bool = false
var high_contrast: bool = false
var seated_mode: bool = false
var stabilisation: bool = false
var rotation_speed: float = 1.0
var music_enabled: bool = true
var fuel: float = 100.0
var key_bindings: Dictionary = {}
var suit_accent: int = 0
var cabin_layout: int = 0
var patch_index: int = 0


func reset_to_defaults() -> void:
	credits = 150
	reputation = {"station": 0, "crew": 0, "mission_control": 0}
	flags = {}
	skills = {
		"flight_ops": 0, "eva": 0, "engineering": 0,
		"science": 0, "logistics": 0, "photo": 0,
	}
	upgrades = {}
	discovered = []
	discovery_texts = {}
	photo_log = []
	shuttle_systems = {
		"lights": true, "power": true, "comms": true, "life_support": true,
	}
	sensitivity = 1.0
	thrust_accel = 6.0
	auto_brake = true
	reduced_motion = false
	volume_db = -6.0
	touch_controls_enabled = false
	high_contrast = false
	seated_mode = false
	stabilisation = false
	rotation_speed = 1.0
	music_enabled = true
	fuel = 100.0
	key_bindings = {}
	suit_accent = 0
	cabin_layout = 0
	patch_index = 0
	messages = []
	buffs = {}


func add_credits(n: int) -> void:
	credits = maxi(0, credits + n)
	credits_changed.emit(credits)


func add_reputation(faction: String, n: int) -> void:
	var current: int = int(reputation.get(faction, 0))
	reputation[faction] = current + n
	reputation_changed.emit(faction, current + n)


func set_flag(k: String, v: Variant) -> void:
	flags[k] = v
	flag_changed.emit(k, v)


func get_flag(k: String, default: Variant = null) -> Variant:
	return flags.get(k, default)


func set_system(system_name: String, enabled: bool) -> void:
	shuttle_systems[system_name] = enabled
	system_changed.emit(system_name, enabled)


func get_system(system_name: String) -> bool:
	return bool(shuttle_systems.get(system_name, false))


func add_photo(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	photo_log.append(entry.duplicate(true))
	photo_added.emit(entry)


func add_discovery(id: String) -> void:
	if id.is_empty() or discovered.has(id):
		return
	discovered.append(id)
	discovery_added.emit(id)


func record_discovery(id: String, text: String) -> void:
	# Discovery log (S19 hook for the tablet Discoveries view, Fix B
	# owns the display): the id plus its readable text, persisted.
	if id.is_empty():
		return
	discovery_texts[id] = text
	add_discovery(id)


func get_discoveries() -> Array:
	var entries: Array = []
	for discovery_id in discovered:
		entries.append({
			"id": String(discovery_id),
			"text": String(discovery_texts.get(String(discovery_id), String(discovery_id))),
		})
	return entries


func any_mission_completed() -> bool:
	for key in flags.keys():
		if String(key).begins_with("mission_") and String(key).ends_with("_completed") and bool(flags[key]):
			return true
	return false


func has_upgrade(id: String) -> bool:
	return bool(upgrades.get(id, false))


func set_upgrade(id: String, owned: bool) -> void:
	upgrades[id] = owned
	set_flag("upgrade_" + id, owned)
	upgrade_changed.emit(id, owned)


func purchase_upgrade(id: String, cost: int) -> bool:
	if has_upgrade(id) or credits < cost:
		return false
	add_credits(-cost)
	set_upgrade(id, true)
	return true


func add_message(speaker: String, text: String) -> void:
	if text.is_empty():
		return
	messages.append({"speaker": speaker, "text": text, "time": Time.get_datetime_string_from_system(false, true)})
	while messages.size() > 30:
		messages.remove_at(0)
	message_added.emit(speaker, text)


func get_trust(npc_id: String) -> int:
	var total: int = int(reputation.get(npc_id, 0))
	total += int(flags.get("trust_" + npc_id, 0))
	return total


func add_trust(npc_id: String, n: int) -> void:
	flags["trust_" + npc_id] = int(flags.get("trust_" + npc_id, 0)) + n
	flag_changed.emit("trust_" + npc_id, flags["trust_" + npc_id])


func add_buff(buff_name: String, seconds: float) -> void:
	buffs[buff_name] = Time.get_unix_time_from_system() + seconds


func has_buff(buff_name: String) -> bool:
	if not buffs.has(buff_name):
		return false
	if Time.get_unix_time_from_system() > float(buffs[buff_name]):
		buffs.erase(buff_name)
		return false
	return true


func add_skill(track: String, n: int = 1) -> void:
	if not SKILL_TRACKS.has(track):
		push_warning("GameState: unknown skill track '%s'" % track)
		return
	skills[track] = int(skills.get(track, 0)) + n


func to_dict() -> Dictionary:
	return {
		"credits": credits,
		"reputation": reputation.duplicate(true),
		"flags": flags.duplicate(true),
		"skills": skills.duplicate(true),
		"upgrades": upgrades.duplicate(true),
		"discovered": discovered.duplicate(true),
		"discovery_texts": discovery_texts.duplicate(true),
		"photo_log": photo_log.duplicate(true),
		"messages": messages.duplicate(true),
		"shuttle_systems": shuttle_systems.duplicate(true),
		# M6: session buffs (cabin activities, Doc 3.5) persist across
		# quit/relaunch with their unix expiry times; expired buffs
		# are pruned on load in from_dict().
		"buffs": buffs.duplicate(true),
		"settings": get_settings_dict(),
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	# Save compatibility policy (T7, documented in README/GAP_AUDIT):
	# a well-formed v1 save that omits a key does NOT reset that value
	# to a default. Missing credits keep the current value instead of
	# silently granting the 150 starting credits. Only keys present in
	# the save overwrite current state.
	if data.has("credits"):
		credits = int(data.get("credits", credits))
	if data.has("reputation"):
		reputation = (data.get("reputation", reputation) as Dictionary).duplicate(true)
	if data.has("flags"):
		flags = (data.get("flags", flags) as Dictionary).duplicate(true)
	if data.has("skills"):
		skills = (data.get("skills", skills) as Dictionary).duplicate(true)
	if data.has("upgrades"):
		upgrades = (data.get("upgrades", upgrades) as Dictionary).duplicate(true)
	if data.has("discovered"):
		discovered = (data.get("discovered", discovered) as Array).duplicate(true)
	if data.has("discovery_texts"):
		discovery_texts = (data.get("discovery_texts", discovery_texts) as Dictionary).duplicate(true)
	if data.has("photo_log"):
		photo_log = (data.get("photo_log", photo_log) as Array).duplicate(true)
	if data.has("messages"):
		messages = (data.get("messages", messages) as Array).duplicate(true)
	if data.has("buffs") and data.get("buffs") is Dictionary:
		# M6: keep only buffs whose expiry is still in the future;
		# an expired buff must not come back on Continue.
		var now: float = Time.get_unix_time_from_system()
		var kept: Dictionary = {}
		for buff_name in (data.get("buffs") as Dictionary).keys():
			if float((data.get("buffs") as Dictionary)[buff_name]) > now:
				kept[buff_name] = float((data.get("buffs") as Dictionary)[buff_name])
		buffs = kept
	if data.has("fuel"):
		fuel = float(data.get("fuel", fuel))
	if data.has("shuttle_systems"):
		shuttle_systems = (data.get("shuttle_systems", shuttle_systems) as Dictionary).duplicate(true)
	# Fill any missing skill/system keys so callers never hit a missing key.
	for track in SKILL_TRACKS:
		if not skills.has(track):
			skills[track] = 0
	for sys in SYSTEM_NAMES:
		if not shuttle_systems.has(sys):
			shuttle_systems[sys] = true
	apply_settings_dict(data.get("settings", {}))


func get_settings_dict() -> Dictionary:
	return {
		"sensitivity": sensitivity,
		"thrust_accel": thrust_accel,
		"auto_brake": auto_brake,
		"reduced_motion": reduced_motion,
		"volume_db": volume_db,
		"touch_controls_enabled": touch_controls_enabled,
		"high_contrast": high_contrast,
		"seated_mode": seated_mode,
		"stabilisation": stabilisation,
		"rotation_speed": rotation_speed,
		"music_enabled": music_enabled,
		"fuel": fuel,
		"key_bindings": key_bindings.duplicate(true),
		"suit_accent": suit_accent,
		"cabin_layout": cabin_layout,
		"patch_index": patch_index,
	}


func apply_settings_dict(settings: Dictionary) -> void:
	if settings.is_empty():
		return
	sensitivity = clampf(float(settings.get("sensitivity", sensitivity)), 0.2, 2.5)
	thrust_accel = clampf(float(settings.get("thrust_accel", thrust_accel)), 1.0, 12.0)
	auto_brake = bool(settings.get("auto_brake", auto_brake))
	reduced_motion = bool(settings.get("reduced_motion", reduced_motion))
	volume_db = clampf(float(settings.get("volume_db", volume_db)), -40.0, 0.0)
	touch_controls_enabled = bool(settings.get("touch_controls_enabled", touch_controls_enabled))
	high_contrast = bool(settings.get("high_contrast", high_contrast))
	seated_mode = bool(settings.get("seated_mode", seated_mode))
	stabilisation = bool(settings.get("stabilisation", stabilisation))
	rotation_speed = clampf(float(settings.get("rotation_speed", rotation_speed)), 0.3, 2.5)
	music_enabled = bool(settings.get("music_enabled", music_enabled))
	fuel = clampf(float(settings.get("fuel", fuel)), 0.0, 100.0)
	if settings.get("key_bindings", {}) is Dictionary:
		key_bindings = (settings.get("key_bindings", {}) as Dictionary).duplicate(true)
	suit_accent = int(settings.get("suit_accent", suit_accent))
	cabin_layout = int(settings.get("cabin_layout", cabin_layout))
	patch_index = int(settings.get("patch_index", patch_index))
