extends Node

## Siren City 3.0 — Living Soundscape & Foley 2.0
## Smooth proximity crossfades across biome ambiences (ocean surf, forest birds,
## park breeze) plus dynamic Steam Express Train chugging, brass whistle & crossing bell!

const AMB_PATHS := {
	"ocean": "res://audio/ambience/ocean_waves.wav",
	"forest": "res://audio/ambience/forest_birds.wav",
	"city": "res://audio/ambience/city_breeze.wav",
	"moon": "res://audio/ambience/moon_hum.wav",
	"jungle": "res://audio/ambience/jungle.wav",
}
const CHUG_PATH := "res://audio/sfx/train_chug.wav"
const WHISTLE_PATH := "res://audio/sfx/train_whistle.wav"
const BELL_PATH := "res://audio/sfx/train_bell.wav"

var amb_players: Dictionary = {}
var amb_levels: Dictionary = {"ocean": 0.0, "forest": 0.0, "city": 0.0, "moon": 0.0, "jungle": 0.0}
var chug_player: AudioStreamPlayer = null
var whistle_player: AudioStreamPlayer = null
var bell_player: AudioStreamPlayer = null
var chug_level: float = 0.0
var built: bool = false


func setup() -> void:
	if built:
		return
	built = true
	for k in AMB_PATHS.keys():
		var p := AudioStreamPlayer.new()
		p.volume_db = -50.0
		var path: String = str(AMB_PATHS[k])
		if ResourceLoader.exists(path):
			var st = load(path)
			if st is AudioStreamWAV:
				st = st.duplicate()
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_end = roundi(st.get_length() * st.mix_rate)
			p.stream = st
		add_child(p)
		amb_players[k] = p

	chug_player = AudioStreamPlayer.new()
	chug_player.volume_db = -50.0
	if ResourceLoader.exists(CHUG_PATH):
		var cst = load(CHUG_PATH)
		if cst is AudioStreamWAV:
			cst = cst.duplicate()
			cst.loop_mode = AudioStreamWAV.LOOP_FORWARD
			cst.loop_end = roundi(cst.get_length() * cst.mix_rate)
		chug_player.stream = cst
	add_child(chug_player)

	whistle_player = AudioStreamPlayer.new()
	whistle_player.volume_db = -10.0
	if ResourceLoader.exists(WHISTLE_PATH):
		whistle_player.stream = load(WHISTLE_PATH)
	add_child(whistle_player)

	bell_player = AudioStreamPlayer.new()
	bell_player.volume_db = -12.0
	if ResourceLoader.exists(BELL_PATH):
		bell_player.stream = load(BELL_PATH)
	add_child(bell_player)


func set_silent() -> void:
	for k in amb_players.keys():
		amb_levels[k] = 0.0
		var p: AudioStreamPlayer = amb_players[k]
		if p.playing:
			p.stop()
	chug_level = 0.0
	if chug_player and chug_player.playing:
		chug_player.stop()


func play_whistle() -> void:
	if whistle_player and whistle_player.stream:
		whistle_player.play()


func play_bell() -> void:
	if bell_player and bell_player.stream and not bell_player.playing:
		bell_player.play()


func tick(dt: float, listener_pos: Vector3, mode: int, train_pos: Vector3, train_speed: float) -> void:
	if not built:
		return
	var duck: float = -7.0 if (not MusicManager.duck_sources.is_empty()) else 0.0
	var targets: Dictionary = {"ocean": 0.0, "forest": 0.0, "city": 0.0, "moon": 0.0, "jungle": 0.0}
	if mode == 4:
		# Siren Bay Boating Level -> serene ocean waves!
		targets["ocean"] = 1.0
	elif mode == 7:
		targets["moon"] = 1.0
	elif mode == 8:
		targets["jungle"] = 1.0
	else:
		# Harbor & Funfair beach proximity
		if listener_pos.x > 46.0 and listener_pos.z < 46.0:
			var beach_t: float = clampf((listener_pos.x - 50.0) / 48.0, 0.25, 1.0)
			targets["ocean"] = beach_t
		elif listener_pos.x < 46.0 and listener_pos.z > 46.0:
			targets["forest"] = 0.95
		else:
			targets["city"] = 0.72

	for k in AMB_PATHS.keys():
		var cur: float = float(amb_levels[k])
		var tgt: float = float(targets[k])
		cur = move_toward(cur, tgt, dt * 1.1)
		amb_levels[k] = cur
		var p: AudioStreamPlayer = amb_players[k]
		if p.stream == null:
			continue
		if cur <= 0.02:
			if p.playing:
				p.stop()
		else:
			if not p.playing:
				p.play()
			var max_db: float = -19.5 if k == "ocean" else (-20.5 if k == "forest" else -23.5)
			p.volume_db = lerpf(-48.0, max_db + duck, sqrt(cur))

	# Dynamic Steam Train Chugga-Chugga (proximity in City OR full cab feel in Train Mode!)
	if chug_player and chug_player.stream:
		var want_chug: float = 0.0
		var abs_spd: float = absf(train_speed)
		if mode == 5:
			want_chug = clampf(abs_spd / 5.0, 0.0, 1.0)
		elif abs_spd > 0.5:
			var dist: float = listener_pos.distance_to(train_pos)
			want_chug = clampf(1.0 - (dist - 8.0) / 22.0, 0.0, 0.85)
		chug_level = move_toward(chug_level, want_chug, dt * 2.4)
		if chug_level <= 0.02:
			if chug_player.playing:
				chug_player.stop()
		else:
			if not chug_player.playing:
				chug_player.play()
			chug_player.pitch_scale = clampf(0.68 + abs_spd * 0.065, 0.65, 1.55)
			chug_player.volume_db = lerpf(-46.0, -14.5 + duck, sqrt(chug_level))
