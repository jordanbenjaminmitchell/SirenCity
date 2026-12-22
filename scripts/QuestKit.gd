extends Node3D

## Small shared engine for the Moon, Dino and Siren Bay mini-games. Four kinds of play:
##   collect: drive over every item ("ordered" reveals them one at a time)
##   poke:    drive close, then honk or press the big button (waiting nearby also counts, so nobody gets stuck)
##   carry:   pick items up one at a time and bring each one to the goal
##   lead:    touch the friends and they follow you to the goal

const Toys = preload("res://scripts/Toys.gd")
static var _catalog: Dictionary = {}

var toys = null
var car = null
var game = null
var ground: Callable

var active: bool = false
var kind: String = "collect"
var ordered: bool = false
var reach: float = 5.0
var items: Array = []        # Array of {"node": Node3D, "pos": Vector3, "state": int}  0 = waiting, 1 = with the car, 2 = done
var goal := Vector3.ZERO
var target := Vector3.ZERO
var current: int = 0
var linger: float = 0.0
var trail: Array = []
var goal_node: Node3D = null
var on_done: Callable
var say_line: String = ""
var say_t: float = 0.0


static func info(world: String, id: String) -> Dictionary:
	if _catalog.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/minigames.json"))
		if parsed is Dictionary:
			_catalog = parsed
	return _catalog.get(world, {}).get(id, {"icon": "⭐", "label": "Let's go!", "say": ""})


func setup(g, c, t, ground_fn: Callable = Callable()) -> void:
	game = g
	car = c
	toys = t
	ground = ground_fn


## def: kind, spots, build(node, index), and optionally ordered, reach, goal, build_goal(node), on_done(index)
func start(def: Dictionary) -> void:
	clear()
	kind = str(def.get("kind", "collect"))
	ordered = bool(def.get("ordered", false))
	reach = float(def.get("reach", 5.0))
	goal = def.get("goal", Vector3.ZERO)
	on_done = def.get("on_done", Callable())
	var spots: Array = def["spots"]
	for i in spots.size():
		var nd := Node3D.new()
		nd.position = _on_ground(spots[i])
		add_child(nd)
		def["build"].call(nd, i)
		nd.visible = not ordered or i == 0
		items.append({"node": nd, "pos": spots[i], "state": 0})
	if def.has("build_goal"):
		goal_node = Node3D.new()
		goal_node.position = _on_ground(goal)
		add_child(goal_node)
		def["build_goal"].call(goal_node)
	active = true
	_choose_target()


## Say the mission out loud for kids who can't read yet, after any greeting has finished.
func announce(line: String, delay: float) -> void:
	say_line = line
	say_t = delay


func tick_voice(dt: float) -> void:
	if say_line == "":
		return
	say_t -= dt
	if say_t <= 0.0:
		VoiceManager.speak(say_line)
		say_line = ""


func clear() -> void:
	say_line = ""
	active = false
	items.clear()
	trail.clear()
	linger = 0.0
	goal_node = null
	for ch in get_children():
		ch.hide()
		ch.queue_free()


func total() -> int:
	return items.size()


func done_count() -> int:
	return items.filter(func(it): return it["state"] == 2).size()


## Lead games finish all at once, so their pictures light up as soon as each friend joins.
func lit_count() -> int:
	return items.filter(func(it): return it["state"] == 2 or (kind == "lead" and it["state"] == 1)).size()


func near_poke() -> bool:
	return active and kind == "poke" and _flat(car.position, target) < 11.0


## Horn or big button. True when it helped.
func poke() -> bool:
	if not near_poke():
		return false
	_finish_item(current)
	return true


## True on the tick that completes the game.
func tick(dt: float, clock: float) -> bool:
	if not active:
		return false
	var cp: Vector3 = car.position
	for i in items.size():
		var it: Dictionary = items[i]
		if it["state"] != 0 or not it["node"].visible:
			continue
		var home: Vector3 = _on_ground(it["pos"])
		it["node"].position = home + Vector3(0, absf(sin(clock * 3.0 + float(i))) * 0.35, 0)
		if kind in ["collect", "carry"]:
			it["node"].rotation.y += dt * 1.6
	match kind:
		"poke":
			linger = linger + dt if _flat(cp, target) < 8.0 else 0.0
			if linger > 2.6:
				_finish_item(current)
		"carry":
			_tick_carry(cp, dt)
		"lead":
			_tick_lead(cp, dt)
		_:
			for i in items.size():
				if items[i]["state"] == 0 and items[i]["node"].visible and _flat(cp, items[i]["pos"]) < reach:
					_finish_item(i)
	if active and done_count() == items.size():
		active = false
		return true
	return false


func _tick_carry(cp: Vector3, dt: float) -> void:
	var held: int = _held()
	if held < 0:
		for i in items.size():
			if items[i]["state"] == 0 and _flat(cp, items[i]["pos"]) < reach:
				items[i]["state"] = 1
				target = goal
				_sparkle(cp, "15_slide_whistle_up.wav")
				return
		return
	var nd: Node3D = items[held]["node"]
	var top: Vector3 = car.position + Vector3(0, (car.model.position.y if is_instance_valid(car.model) else 0.0) + 3.4, 0)
	nd.position = nd.position.lerp(top, minf(1.0, dt * 12.0))
	nd.rotation.y += dt * 2.0
	if _flat(cp, goal) < reach + 1.5:
		_finish_item(held)


func _tick_lead(cp: Vector3, dt: float) -> void:
	if trail.is_empty() or _flat(cp, trail.back()) > 0.8:
		trail.append(cp)
	while trail.size() > 60:
		trail.pop_front()
	var place: int = 0
	for i in items.size():
		var it: Dictionary = items[i]
		if it["state"] == 0 and _flat(cp, it["pos"]) < reach:
			it["state"] = 1
			_sparkle(it["pos"], "05_duck_quack.wav")
			_choose_target()
		if it["state"] == 1:
			place += 1
			var spot: Vector3 = _on_ground(trail[maxi(0, trail.size() - 1 - place * 5)])
			var nd: Node3D = it["node"]
			var way: Vector3 = spot - nd.position
			way.y = 0.0
			if way.length() > 0.3:
				nd.position += way.limit_length(dt * 13.0)
				nd.rotation.y = lerp_angle(nd.rotation.y, atan2(way.x, way.z), minf(1.0, dt * 9.0))
			nd.position.y = _on_ground(nd.position).y + absf(sin(float(Time.get_ticks_msec()) * 0.012 + float(i))) * 0.35
	if place == items.size() and _flat(cp, goal) < reach + 2.5:
		for i in items.size():
			items[i]["state"] = 2
			if on_done.is_valid():
				on_done.call(i)


func _held() -> int:
	for i in items.size():
		if items[i]["state"] == 1:
			return i
	return -1


func _finish_item(i: int) -> void:
	items[i]["state"] = 2
	linger = 0.0
	items[i]["node"].hide()
	_sparkle(car.position if kind == "carry" else items[i]["pos"], "18_magic_sparkle.wav")
	if on_done.is_valid():
		on_done.call(i)
	if ordered and i + 1 < items.size():
		items[i + 1]["node"].show()
	_choose_target()


func _choose_target() -> void:
	if ordered:
		for i in items.size():
			if items[i]["state"] == 0:
				current = i
				target = items[i]["pos"]
				return
	var best: float = INF
	for i in items.size():
		if items[i]["state"] != 0:
			continue
		var d: float = _flat(car.position, items[i]["pos"])
		if d < best:
			best = d
			current = i
			target = items[i]["pos"]
	if best == INF and kind == "lead":
		target = goal


func _sparkle(at: Vector3, sfx: String) -> void:
	car.sound(sfx)
	GameManager.haptic(22)
	if game and game.toybox:
		game.toybox.spawn_splash(at + Vector3(0, 1.4, 0), "ffd440", 7)


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, float(ground.call(p.x, p.z)) if ground.is_valid() else 0.0, p.z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Big floating picture above a target
func badge(nd: Node3D, glyph: String, y: float) -> void:
	var glow := Sprite3D.new()
	glow.texture = toys.get_soft_circle_tex() if toys else Toys.new().get_soft_circle_tex()
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = 0.075
	glow.modulate = Color("fff8de")
	glow.no_depth_test = true
	glow.render_priority = 3
	glow.position.y = y
	nd.add_child(glow)
	var sp := Sprite3D.new()
	sp.texture = load("res://art/" + str(glyph.unicode_at(0)) + ".svg")
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = 0.016
	sp.no_depth_test = true
	sp.render_priority = 4
	sp.position.y = y
	nd.add_child(sp)


func baby_dino(nd: Node3D, col: String) -> void:
	toys.part(nd, Vector3(0, 0.85, 0), Vector3(1.3, 1.2, 1.7), col, 1)
	toys.part(nd, Vector3(0, 1.7, 0.75), Vector3(1.05, 0.95, 1.15), col, 1)
	toys.part(nd, Vector3(0, 0.7, -1.1), Vector3(0.55, 0.5, 1.2), col, 1)
	for s in [-0.28, 0.28]:
		toys.part(nd, Vector3(s, 1.95, 1.2), Vector3(0.26, 0.26, 0.16), "ffffff", 1)
		toys.part(nd, Vector3(s, 1.95, 1.28), Vector3(0.12, 0.12, 0.08), "0f172a", 1)
		toys.part(nd, Vector3(s * 1.4, 0.25, 0.1), Vector3(0.36, 0.55, 0.5), col, 2)
	for i in 3:
		toys.part(nd, Vector3(0, 1.55 - float(i) * 0.12, 0.1 - float(i) * 0.5), Vector3(0.18, 0.5, 0.4), "ffd440", 4)
