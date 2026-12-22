extends Node3D

## Jobs for Drive Train mode: pick up passengers, carry cargo, collect track stars and whistle ducklings to safety.

const ModelKit = preload("res://scripts/ModelKit.gd")
const QuestKit = preload("res://scripts/QuestKit.gd")
const TRACK_Z := 31.0
const FRONT := -2.2          # Engine nose, relative to train_x (the engine faces -X)
const BACK := 14.6
const ORDER := ["passengers", "cargo", "stars", "ducks"]
const STAR_SPOTS := [-42.0, -22.0, -2.0, 18.0, 38.0]
const DUCK_SPOTS := [-40.0, -28.0, -12.0, 8.0, 26.0, 40.0]

var game = null
var toys = null
var voice = QuestKit.new()
var job: String = "passengers"
var job_i: int = 0
var station_i: int = 0
var cargo_on: bool = false
var things: Array = []       # Array of {"node": Node3D, "x": float, "done": bool}
var hop_t: float = 0.0
var next_t: float = 0.0
var wait_t: float = 0.0


func setup(g, t) -> void:
	game = g
	toys = t
	add_child(voice)
	voice.setup(game, null, toys)


func start(id: String = "passengers", say_delay: float = 0.3) -> void:
	clear()
	job = id
	job_i = ORDER.find(id)
	cargo_on = false
	hop_t = 0.0
	next_t = 0.0
	wait_t = 0.0
	match job:
		"passengers":
			for i in 3:
				var p := _thing(station_x() - 1.6 + float(i) * 1.6, -3.0)
				var placed: Dictionary = ModelKit.place_animated(p, "char_%d.glb" % [(i + station_i * 2) % 6], Vector3.ZERO, 2.1, 0.0)
				var ap: AnimationPlayer = placed.get("anim", null)
				if ap != null:
					ModelKit.configure_loops(ap, ["emote-yes", "idle"])
					ap.play(ModelKit.pick_anim(ap, ["emote-yes", "idle"]))
		"cargo":
			for i in 3:
				var c := _thing(station_x() - 1.8 + float(i) * 1.8, -3.0)
				toys.part(c, Vector3(0, 0.7, 0), Vector3(1.5, 1.4, 1.5), ["d99b52", "38bdf8", "ff832a"][i])
				toys.part(c, Vector3(0, 0.7, 0), Vector3(1.55, 0.3, 1.55), "fff7db")
		"stars":
			for x in STAR_SPOTS:
				var s := _thing(x, 0.0)
				s.position.y = 4.6
				toys.part(s, Vector3.ZERO, Vector3(1.7, 1.7, 0.7), "ffd440", 1).set_meta("finish", "emissive_lamp")
				voice.badge(s, "⭐", 0.0)
		"ducks":
			var x: float = _clear_duck_spot()
			for i in 4:
				var d := _thing(x + float(i - 1) * 0.9, 0.0)
				var k: float = 1.25 if i == 0 else 0.8
				d.scale = Vector3.ONE * k
				toys.part(d, Vector3(0, 0.55, 0), Vector3(1.0, 0.8, 1.2), "ffd440", 1)
				toys.part(d, Vector3(0, 1.15, 0.4), Vector3(0.7, 0.7, 0.7), "ffd440", 1)
				toys.part(d, Vector3(0, 1.1, 0.85), Vector3(0.4, 0.2, 0.4), "ff7925")
	voice.announce(str(info()["say"]), say_delay)


func clear() -> void:
	voice.clear()
	for t in things:
		if is_instance_valid(t["node"]):
			t["node"].queue_free()
	things.clear()


func _thing(x: float, z_off: float) -> Node3D:
	var nd := Node3D.new()
	nd.position = Vector3(x, 0.0, TRACK_Z + z_off)
	add_child(nd)
	things.append({"node": nd, "x": x, "done": false})
	return nd


func _clear_duck_spot() -> float:
	# Somewhere the train isn't, ahead of the engine if possible
	for want_ahead in [true, false]:
		var picks: Array = DUCK_SPOTS.filter(func(x): return (x < game.train_x + FRONT - 12.0) if want_ahead else (x > game.train_x + BACK + 10.0))
		if not picks.is_empty():
			return picks[randi() % picks.size()]
	return DUCK_SPOTS[0]


func info() -> Dictionary:
	return QuestKit.info("train", job)


func station_x() -> float:
	return float(game.TRAIN_STATIONS[station_i]["x"])


func target_x() -> float:
	if job in ["passengers", "cargo"]:
		return station_x()
	var best: float = INF
	var at: float = game.train_x
	for t in things:
		if not t["done"] and absf(t["x"] - game.train_x) < best:
			best = absf(t["x"] - game.train_x)
			at = t["x"]
	return at


func at_station() -> bool:
	return absf(game.train_x - station_x()) < 9.5


## [picture, done, total]
func mission_info() -> Array:
	if job == "cargo":
		return ["📦", 1 if cargo_on else 0, 2]
	if job == "stars":
		return ["⭐", things.filter(func(t): return t["done"]).size(), things.size()]
	return [str(info()["icon"]), 0, 1]


func label() -> String:
	if job in ["passengers", "cargo"]:
		if at_station():
			return "ARRIVED! " + str(button()[1])
		return ("Deliver to " if cargo_on else "Next Stop: ") + str(game.TRAIN_STATIONS[station_i]["name"])
	return str(info()["label"])


## [icon, text, glowing]
func button() -> Array:
	match job:
		"passengers":
			return ["👥", "Pick Up!", at_station()]
		"cargo":
			return ["📦", "Unload!" if cargo_on else "Load!", at_station()]
		"ducks":
			return ["🐥", "Hop Off!", _ducks_near()]
	return ["⭐", "Chug Chug!", false]


func _ducks_near() -> bool:
	return job == "ducks" and hop_t <= 0.0 and game.train_x + FRONT - 18.0 < target_x() and game.train_x + BACK + 18.0 > target_x()


## Big button. True when it did something.
func act() -> bool:
	if next_t > 0.0:
		return false
	match job:
		"passengers":
			if at_station():
				_finish()
				return true
		"cargo":
			if at_station():
				if cargo_on:
					_finish()
				else:
					cargo_on = true
					station_i = (station_i + 1) % game.TRAIN_STATIONS.size()
					game.toybox.spawn_splash(Vector3(game.train_x + 6.0, 3.0, TRACK_Z), "d99b52", 8)
					GameManager.haptic(26)
				return true
		"ducks":
			return whistle()
	return false


func whistle() -> bool:
	if _ducks_near():
		hop_t = 1.1
		game.car.sound("05_duck_quack.wav")
		return true
	return false


## Never let the train touch the ducklings: it glides to a stop and waits.
func limit_speed(speed: float) -> float:
	if job in ["passengers", "cargo"] and next_t <= 0.0:
		# Pull up at the right station all by itself, and wait there until the job is done
		var to_go: float = game.train_x - station_x()
		if speed > 0.0 and to_go > -1.5 and to_go < 10.0:
			return minf(speed, maxf(0.0, to_go) * 1.5)
		if speed < 0.0 and to_go < 1.5 and to_go > -10.0:
			return maxf(speed, minf(0.0, to_go) * 1.5)
		return speed
	if job != "ducks" or hop_t > 0.0 or next_t > 0.0 or things.is_empty():
		return speed
	var ahead: float = (game.train_x + FRONT) - (things[-1]["x"] + 1.0)
	var behind: float = (things[0]["x"] - 1.0) - (game.train_x + BACK)
	if speed > 0.0 and ahead > -1.0 and ahead < 9.0:
		return minf(speed, maxf(0.0, ahead - 3.0) * 1.6)
	if speed < 0.0 and behind > -1.0 and behind < 9.0:
		return maxf(speed, -maxf(0.0, behind - 3.0) * 1.6)
	return speed


func tick(dt: float, clock: float) -> void:
	voice.tick_voice(dt)
	if next_t > 0.0:
		next_t -= dt
		if next_t <= 0.0:
			start(ORDER[(job_i + 1) % ORDER.size()])
		return
	# Sitting at the station (or in front of the ducklings) long enough helps too
	wait_t = wait_t + dt if (button()[2] and absf(game.train_speed) < 0.8) else 0.0
	if wait_t > 5.0:
		wait_t = 0.0
		act()
		return
	match job:
		"cargo":
			if cargo_on:
				for i in things.size():
					var spot := Vector3(game.train_x + 4.2 * float(i + 1), 2.05, TRACK_Z)
					things[i]["node"].position = things[i]["node"].position.lerp(spot, minf(1.0, dt * 14.0))
		"stars":
			var left: int = 0
			for t in things:
				if t["done"]:
					continue
				t["node"].rotation.y += dt * 2.5
				t["node"].position.y = 4.6 + sin(clock * 3.0 + t["x"]) * 0.3
				if t["x"] > game.train_x + FRONT and t["x"] < game.train_x + BACK:
					t["done"] = true
					t["node"].hide()
					game.car.sound("18_magic_sparkle.wav")
					GameManager.haptic(18)
					game.toybox.spawn_splash(t["node"].position, "ffd440", 7)
				else:
					left += 1
			if left == 0:
				_finish()
		"ducks":
			if hop_t > 0.0:
				hop_t -= dt
				for i in things.size():
					var u: float = 1.0 - maxf(0.0, hop_t) / 1.1
					things[i]["node"].position.z = TRACK_Z + u * 5.0
					things[i]["node"].position.y = absf(sin(u * PI * 3.0 + float(i) * 0.5)) * 1.2
				if hop_t <= 0.0:
					_finish()
			else:
				for i in things.size():
					things[i]["node"].position.y = absf(sin(clock * 5.0 + float(i))) * 0.25


func _finish() -> void:
	game.train_rescues += 1
	GameManager.total_stars += 1
	if GameManager.turn_taking:
		GameManager.team_rescues += 1
	GameManager.save_profile()
	GameManager.haptic(38)
	game.toybox.spawn_confetti_3d(Vector3(game.train_x, 2.6, TRACK_Z))
	game.soundscape.play_whistle()
	game.finish_minigame("train", job)
	if job in ["passengers", "cargo"]:
		for t in things:
			t["node"].hide()
		station_i = (station_i + 1) % game.TRAIN_STATIONS.size()
	next_t = 2.4
