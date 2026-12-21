extends Node

const TRACKS := [
	{"file": "01_lofi_chillhop.wav", "name": "Lo-Fi Chillhop"},
	{"file": "02_acoustic_folk.wav", "name": "Acoustic Folk"},
	{"file": "03_bossa_nova.wav", "name": "Bossa Nova"},
	{"file": "04_cozy_music_box.wav", "name": "Music Box"},
	{"file": "05_soft_jazz_waltz.wav", "name": "Soft Jazz Waltz"},
	{"file": "06_ambient_kalimba.wav", "name": "Ambient Kalimba"},
	{"file": "07_marimba_tropics.wav", "name": "Cozy Marimba"},
	{"file": "08_classical_harp_strings.wav", "name": "Harp & Strings"},
]

const PREF_PATH := "user://music_pref.json"
const CARNIVAL_PATH := "res://audio/music/carnival_ferris.wav"
const BASE_DB := -14.0
const DUCK_DB := -22.0
const CARNIVAL_MAX_DB := -11.5
const CARNIVAL_MIN_DB := -44.0

var player := AudioStreamPlayer.new()
var carnival_player := AudioStreamPlayer.new()
var carnival_stream: AudioStream = null
var carnival_mix: float = 0.0
var enabled: bool = true
var track_index: int = 0
var duck_sources: Dictionary = {}
var fade_tween: Tween = null


func _ready() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	player.bus = "Music"
	player.volume_db = BASE_DB
	add_child(player)
	carnival_player.bus = "Music"
	carnival_player.volume_db = CARNIVAL_MIN_DB
	add_child(carnival_player)
	_load_pref()
	if enabled:
		play_track(track_index)


func _load_pref() -> void:
	if not FileAccess.file_exists(PREF_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PREF_PATH))
	if parsed is Dictionary:
		enabled = bool(parsed.get("enabled", true))
		track_index = posmod(int(parsed.get("track", 0)), TRACKS.size())


func _save_pref() -> void:
	var f := FileAccess.open(PREF_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"enabled": enabled, "track": track_index}))


func current_name() -> String:
	return TRACKS[track_index]["name"]


func toggle_music() -> void:
	enabled = not enabled
	_save_pref()
	if enabled:
		play_track(track_index)
		_apply_carnival_mix()
	else:
		player.stop()
		carnival_player.stop()


func next_track() -> void:
	track_index = (track_index + 1) % TRACKS.size()
	enabled = true
	_save_pref()
	play_track(track_index)


func play_track(idx: int) -> void:
	track_index = posmod(idx, TRACKS.size())
	var path = "res://audio/music/" + TRACKS[track_index]["file"]
	if not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamWAV:
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	player.stream = stream
	player.volume_db = _main_target_db()
	player.play()


func _main_target_db() -> float:
	var base_db: float = DUCK_DB if not duck_sources.is_empty() else BASE_DB
	return lerpf(base_db, -38.0, carnival_mix)


func _apply_carnival_mix() -> void:
	if not enabled or carnival_mix <= 0.005:
		if carnival_player.playing:
			carnival_player.stop()
		if enabled and player.playing and (fade_tween == null or not fade_tween.is_running()):
			player.volume_db = _main_target_db()
		return
	if carnival_stream == null and ResourceLoader.exists(CARNIVAL_PATH):
		var st = load(CARNIVAL_PATH)
		if st is AudioStreamWAV:
			st = st.duplicate()
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = roundi(st.get_length() * st.mix_rate)
		carnival_stream = st
	if carnival_stream == null:
		return
	if carnival_player.stream != carnival_stream:
		carnival_player.stream = carnival_stream
	if not carnival_player.playing:
		carnival_player.play()
	var duck_off: float = -8.0 if not duck_sources.is_empty() else 0.0
	carnival_player.volume_db = lerpf(CARNIVAL_MIN_DB, CARNIVAL_MAX_DB + duck_off, sqrt(carnival_mix))
	if fade_tween:
		fade_tween.kill()
		fade_tween = null
	player.volume_db = _main_target_db()


func set_carnival_proximity(strength: float, dt: float = 0.05) -> void:
	var target: float = clampf(strength, 0.0, 1.0)
	var rate: float = 1.45 if target > carnival_mix else 1.15
	carnival_mix = move_toward(carnival_mix, target, maxf(0.001, dt) * rate)
	_apply_carnival_mix()


func set_duck(source_key: String, active: bool) -> void:
	if active:
		duck_sources[source_key] = true
	else:
		duck_sources.erase(source_key)
	if carnival_mix > 0.005:
		_apply_carnival_mix()
		return
	var target_db := _main_target_db()
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(player, "volume_db", target_db, 0.22)
