extends Node
## AudioManager autoload (Module D). SFX + ambience, safe headless.
## SFX are generated WAVs in res://assets/audio/ (see tools/generate_audio.py).
## A missing WAV is silent + a warning, never a crash. All AudioServer use is
## guarded so the dummy headless driver cannot crash the game. No TTS:
## play_radio() plays the radio blip and emits radio_message(text) so the HUD
## can show the message as a subtitle.

signal radio_message(text: String)

const SFX_NAMES: Array[String] = [
	"click", "switch", "grab", "throw", "impact", "latch",
	"radio_blip", "alarm_soft", "camera_shutter", "dock_clunk", "repair",
	"velcro",
]
const AUDIO_DIR: String = "res://assets/audio/"
const POOL_SIZE: int = 8

var volume_db: float = -6.0

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer = null
var _ambience_mode: String = ""
var _breath_player: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null
var _music_enabled: bool = true


func _ready() -> void:
	for i in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Master"
	add_child(_ambience_player)
	_breath_player = AudioStreamPlayer.new()
	_breath_player.bus = "Master"
	add_child(_breath_player)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)
	_load_streams()
	_apply_volume_to_bus()
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		_music_enabled = bool(game_state.get("music_enabled"))


func _load_streams() -> void:
	for sfx_name in SFX_NAMES:
		_load_one(sfx_name)
	_load_one("hum_loop")
	_load_one("breath_loop")
	_load_one("music_loop")


func _load_one(sfx_name: String) -> void:
	var path: String = AUDIO_DIR + sfx_name + ".wav"
	# T2: load the IMPORTED stream with ResourceLoader. The raw WAV
	# files are imported resources in an export: they are not
	# addressable as res:// files inside the .pck, so FileAccess
	# parsing silently failed there and the exported build had no
	# audio at all. load() returns the imported AudioStreamWAV in
	# the editor, in headless runs after import, and in exports.
	var loaded: Resource = null
	if ResourceLoader.exists(path):
		loaded = ResourceLoader.load(path)
	if loaded is AudioStreamWAV:
		var stream: AudioStreamWAV = loaded as AudioStreamWAV
		if sfx_name == "hum_loop" or sfx_name == "breath_loop" or sfx_name == "music_loop":
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		_streams[sfx_name] = stream
		return
	# Fallback only: a checkout whose import cache has never run.
	# Never reached in an export (the imported stream loads above).
	if FileAccess.file_exists(path):
		var parsed: AudioStreamWAV = _load_wav_file(path)
		if parsed != null:
			if sfx_name == "hum_loop" or sfx_name == "breath_loop" or sfx_name == "music_loop":
				parsed.loop_mode = AudioStreamWAV.LOOP_FORWARD
				parsed.loop_begin = 0
				parsed.loop_end = int(parsed.get_length() * parsed.mix_rate)
			_streams[sfx_name] = parsed
			return
	push_warning("AudioManager: missing audio file %s (silent)" % path)


func loaded_stream_names() -> Array:
	return _streams.keys()


func has_stream(sfx_name: String) -> bool:
	return _streams.has(sfx_name)


## Minimal PCM WAV parser (RIFF/WAVE, fmt + data chunks). Returns null on
## anything it does not understand, instead of crashing.
func _load_wav_file(path: String) -> AudioStreamWAV:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var bytes: PackedByteArray = file.get_buffer(int(file.get_length()))
	file.close()
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4) != PackedByteArray([0x52, 0x49, 0x46, 0x46]):  # "RIFF"
		return null
	if bytes.slice(8, 12) != PackedByteArray([0x57, 0x41, 0x56, 0x45]):  # "WAVE"
		return null
	var channels: int = 1
	var sample_rate: int = 44100
	var bits: int = 16
	var audio_format: int = 1
	var pcm_data: PackedByteArray = PackedByteArray()
	var pos: int = 12
	while pos + 8 <= bytes.size():
		var chunk_id: PackedByteArray = bytes.slice(pos, pos + 4)
		var chunk_size: int = int(bytes.decode_u32(pos + 4))
		var chunk_start: int = pos + 8
		if chunk_start + chunk_size > bytes.size():
			break
		if chunk_id == PackedByteArray([0x66, 0x6D, 0x74, 0x20]):  # "fmt "
			if chunk_size >= 16:
				audio_format = int(bytes.decode_u16(chunk_start))
				channels = int(bytes.decode_u16(chunk_start + 2))
				sample_rate = int(bytes.decode_u32(chunk_start + 4))
				bits = int(bytes.decode_u16(chunk_start + 14))
		elif chunk_id == PackedByteArray([0x64, 0x61, 0x74, 0x61]):  # "data"
			pcm_data = bytes.slice(chunk_start, chunk_start + chunk_size)
		pos = chunk_start + chunk_size + (chunk_size % 2)
	if audio_format != 1 or pcm_data.is_empty():
		return null
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.stereo = channels == 2
	match bits:
		8:
			stream.format = AudioStreamWAV.FORMAT_8_BITS
		16:
			stream.format = AudioStreamWAV.FORMAT_16_BITS
		_:
			return null
	stream.data = pcm_data
	return stream


func play_sfx(sfx_name: String) -> void:
	if not _streams.has(sfx_name):
		push_warning("AudioManager: unknown or missing SFX '%s' (silent)" % sfx_name)
		return
	var player: AudioStreamPlayer = _idle_player()
	if player == null:
		return
	player.stream = _streams[sfx_name]
	player.volume_db = 0.0
	player.play()


func _idle_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	return _players[0] if not _players.is_empty() else null


func play_radio(text: String) -> void:
	radio_message.emit(text)
	play_sfx("radio_blip")


func start_ambience(mode: String) -> void:
	_ambience_mode = mode
	# Exterior (Doc 15.4): no ordinary atmospheric sound. Suit
	# breathing and radio only: the hum stops, the breath loop plays.
	if mode == "exterior":
		if _ambience_player != null and _ambience_player.playing:
			_ambience_player.stop()
		if _breath_player != null and _streams.has("breath_loop"):
			_breath_player.stream = _streams["breath_loop"]
			_breath_player.volume_db = -9.0
			if not _breath_player.playing:
				_breath_player.play()
		return
	if _breath_player != null and _breath_player.playing:
		_breath_player.stop()
	if _ambience_player == null or not _streams.has("hum_loop"):
		push_warning("AudioManager: ambience unavailable (no hum_loop)")
		return
	_ambience_player.stream = _streams["hum_loop"]
	match mode:
		"station":
			_ambience_player.volume_db = -9.0
		_:
			# "interior" and anything else: full interior hum.
			_ambience_player.volume_db = -6.0
	if not _ambience_player.playing:
		_ambience_player.play()
	_update_music()


func stop_ambience() -> void:
	_ambience_mode = ""
	if _ambience_player != null and _ambience_player.playing:
		_ambience_player.stop()
	if _breath_player != null and _breath_player.playing:
		_breath_player.stop()


func set_music_enabled(enabled: bool) -> void:
	_music_enabled = enabled
	_update_music()


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func _update_music() -> void:
	# Sparse music (Doc 15.5): quiet, only in free-roam interior play,
	# and only while the music setting is on.
	if _music_player == null or not _streams.has("music_loop"):
		return
	if _music_enabled and _ambience_mode == "interior":
		_music_player.stream = _streams["music_loop"]
		_music_player.volume_db = -18.0
		if not _music_player.playing:
			_music_player.play()
	elif _music_player.playing:
		_music_player.stop()


func get_ambience_mode() -> String:
	return _ambience_mode


func set_volume_db(v: float) -> void:
	volume_db = clampf(v, -40.0, 0.0)
	_apply_volume_to_bus()
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and float(game_state.get("volume_db")) != volume_db:
		game_state.set("volume_db", volume_db)


func _apply_volume_to_bus() -> void:
	if AudioServer.get_bus_count() <= 0:
		return
	AudioServer.set_bus_volume_db(0, volume_db)
