extends Node3D

## Rescue City 1.8b — Playable HQ Stations (Fire, Police, Ambulance)
## Drive into any station bay, trigger the Station Alarm, open the roll-up door,
## and roll out with a 2-truck flashing AI rescue convoy!

var toys = preload("res://scripts/Toys.gd").new()
var game = null
var car = null

# Station definitions: pos is the drive-in bay pad
var stations: Array = []
var active_station_idx: int = -1
var convoy_trucks: Array = []   # Array[Node3D]
var convoy_trail: Array = []    # Array[Vector3]


func setup(g, vehicle) -> void:
	game = g
	car = vehicle
	_build_stations()


func _build_stations() -> void:
	var defs := [
		{"name": "Fire HQ",   "pos": Vector3(-11, 0, -16.8), "exit_dir": -1.0, "color": "ef4444", "trim": "fff7db", "v_type": "fire_truck", "icon": "🚒"},
		{"name": "Police HQ", "pos": Vector3(22, 0, -24.5),  "exit_dir":  1.0, "color": "2375ee", "trim": "fff7db", "v_type": "police_car", "icon": "🚓"},
		{"name": "Medic HQ",  "pos": Vector3(-11, 0, 16.8),  "exit_dir":  1.0, "color": "fff7db", "trim": "ef4444", "v_type": "ambulance",  "icon": "🚑"},
	]
	for d in defs:
		var root := Node3D.new()
		root.position = d.pos
		add_child(root)

		# Drive-in bay frame (left pillar, right pillar, top header) with solid pillar colliders
		toys.part(root, Vector3(-3.0, 1.8, 0), Vector3(0.6, 3.6, 2.8), d.color)
		toys.part(root, Vector3(3.0, 1.8, 0), Vector3(0.6, 3.6, 2.8), d.color)
		game.district.solid(d.pos + Vector3(-3.0, 1.8, 0), Vector3(0.6, 3.6, 2.8), game.district, 1, false)
		game.district.solid(d.pos + Vector3(3.0, 1.8, 0), Vector3(0.6, 3.6, 2.8), game.district, 1, false)
		toys.part(root, Vector3(0, 3.7, 0), Vector3(6.8, 0.7, 3.1), d.color)
		toys.part(root, Vector3(0, 4.15, 0), Vector3(7.0, 0.25, 3.3), d.trim)

		# Glowing drive-in floor pad
		toys.part(root, Vector3(0, 0.06, 0), Vector3(5.2, 0.08, 4.2), "ffcf44")

		# Animated Roll-Up Garage Door
		var door = toys.part(root, Vector3(0, 1.85, 0), Vector3(5.2, 3.1, 0.22), d.trim)

		# Flashing Alarm Beacon on top
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ff3935" if d.v_type != "police_car" else "2375ee")
		lamp.light_energy = 5.5
		lamp.omni_range = 10.0
		lamp.position = Vector3(0, 4.8, 0)
		lamp.visible = false
		root.add_child(lamp)
		toys.part(root, Vector3(0, 4.45, 0), Vector3(0.6, 0.45, 0.6), "ff3935" if d.v_type != "police_car" else "2375ee", 2)

		var lbl := Label3D.new()
		lbl.text = d.name.to_upper()
		lbl.font_size = 52
		lbl.outline_size = 14
		lbl.outline_modulate = Color("123557")
		lbl.pixel_size = 0.02
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 5.2, 0)
		root.add_child(lbl)

		stations.append({
			"name": d.name,
			"pos": d.pos,
			"exit_dir": d.exit_dir,
			"v_type": d.v_type,
			"icon": d.icon,
			"door": door,
			"door_open": 0.0,
			"lamp": lamp,
			"alarm_t": 0.0,
		})


func is_in_station() -> bool:
	return active_station_idx >= 0


func current_station_label() -> Array:
	if active_station_idx < 0:
		return ["🚨", "Alarm!"]
	var st = stations[active_station_idx]
	return ["🚨", st.name + " Alarm!"]


func trigger_station_alarm() -> void:
	if active_station_idx < 0 or car == null:
		return
	var st = stations[active_station_idx]
	st.alarm_t = 8.0
	GameManager.haptic(35)
	if not car.siren_active:
		car.toggle_siren()
	car.sound("20_trumpet_charge.wav")
	VoiceManager.named("Roll out, {kid}! Your rescue team is right behind you!")
	if game and game.toybox:
		game.toybox.spawn_confetti_3d(st.pos + Vector3(0, 2.8, 0))
	_spawn_station_convoy(st)


func _spawn_station_convoy(st: Dictionary) -> void:
	clear_convoy()
	var z_dir: float = float(st.get("exit_dir", 1.0))
	for i in 2:
		var truck := CharacterBody3D.new()
		truck.collision_layer = 0
		truck.collision_mask = 1 | 8 | 16
		truck.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		truck.safe_margin = 0.04
		var col := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		cap.radius = 1.0
		cap.height = 1.8
		col.shape = cap
		col.position.y = 0.9
		truck.add_child(col)
		add_child(truck)
		toys.add_shadow(truck, 2.6, 4.4, 0.05)
		toys.truck(truck, st.v_type, GameManager.skin(st.v_type))
		var desired_pos: Vector3 = st.pos + Vector3((i * 2 - 1) * 2.2, 0.0, z_dir * (3.8 + i * 2.6))
		truck.position = game.district.safe(desired_pos, 1.6)
		truck.reset_physics_interpolation()
		for s in [-1, 1]:
			var l := OmniLight3D.new()
			l.light_color = Color("ff3030" if s < 0 else "227aff")
			l.position = Vector3(s * 0.45, 2.2, 0)
			l.omni_range = 6.5
			truck.add_child(l)
		convoy_trucks.append(truck)
	convoy_trail.clear()


func clear_convoy() -> void:
	for c in convoy_trucks:
		if is_instance_valid(c):
			c.queue_free()
	convoy_trucks.clear()
	convoy_trail.clear()


func tick(dt: float, clock: float) -> void:
	if car == null:
		return
	active_station_idx = -1
	for i in stations.size():
		var st = stations[i]
		var dist = car.position.distance_to(st.pos)
		if dist < 4.8:
			active_station_idx = i

		# Roll-up door opens smoothly when near OR during alarm
		var want_open := 1.0 if (dist < 7.5 or st.alarm_t > 0.0) else 0.0
		st.door_open = lerpf(st.door_open, want_open, minf(1.0, dt * 5.0))
		st.door.position.y = lerpf(1.85, 3.45, st.door_open)
		st.door.scale.y = lerpf(3.1, 0.25, st.door_open)

		# Alarm beacon flash (toggle visible to skip mobile GPU light passes when off or far!)
		if st.alarm_t > 0.0:
			st.alarm_t = maxf(0.0, st.alarm_t - dt)
			st.lamp.visible = (dist < 32.0 and sin(clock * 16.0) > 0.0)
		else:
			st.lamp.visible = false

	# Flash 2-truck Station Convoy lights (toggle visible for mobile GPU savings)
	for tr in convoy_trucks:
		if not is_instance_valid(tr): continue
		var near_cam: bool = car.position.distance_squared_to(tr.position) < 900.0
		for child in tr.get_children():
			if child is OmniLight3D:
				child.light_energy = 4.5
				child.visible = near_cam and (sin(clock * 14.0) * child.position.x > 0.0)


func physics_tick(dt: float) -> void:
	if car == null or convoy_trucks.is_empty():
		return
	if convoy_trail.is_empty() or car.position.distance_to(convoy_trail.back()) > 1.0:
		convoy_trail.append(car.position)
	while convoy_trail.size() > 45:
		convoy_trail.pop_front()
	for i in convoy_trucks.size():
		var tr: CharacterBody3D = convoy_trucks[i]
		if not is_instance_valid(tr): continue
		var idx := maxi(0, convoy_trail.size() - 1 - (i + 1) * 5)
		var goal: Vector3 = convoy_trail[idx]
		var d := goal - tr.position
		d.y = 0
		if d.length() > 1.8:
			tr.velocity = d.normalized() * minf(12.5, d.length() * 4.5)
			tr.move_and_slide()
			tr.position.y = 0.0
			tr.rotation.y = lerp_angle(tr.rotation.y, atan2(d.x, d.z), minf(1.0, dt * 10.0))
		else:
			tr.velocity = Vector3.ZERO
