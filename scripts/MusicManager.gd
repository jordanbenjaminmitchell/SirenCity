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
const BASE_DB := -14.0
const DUCK_DB := -22.0

var player := AudioStreamPlayer.new()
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
	else:
		player.stop()


func next_track() -> void:
	track_index = (track_index + 1) % TRACKS.size()
	enabled = true
	_save_pref()
	play_track(track_index)


func play_track(idx: int) -> void:
	track_index = posmod(idx, TRACKS.size())
	var path: String = "res://audio/music/" + TRACKS[track_index]["file"]
	if not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamWAV:
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	player.stream = stream
	player.volume_db = DUCK_DB if not duck_sources.is_empty() else BASE_DB
	player.play()


func set_duck(source_key: String, active: bool) -> void:
	if active==duck_sources.has(source_key):return
	if active:
		duck_sources[source_key] = true
	else:
		duck_sources.erase(source_key)
	var target_db := DUCK_DB if not duck_sources.is_empty() else BASE_DB
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(player, "volume_db", target_db, 0.22)
