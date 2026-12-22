extends Node3D

## Siren City — Milestone 6: 5 Interactive Drive-In HQ Stations
## Fire HQ, Police HQ, Medic HQ, Mail Depot HQ & Build Yard HQ.
## Rounded cylindrical bay pillars for snag-free driving, slatted roll-up doors,
## painted safety aprons, flashing dispatch beacons, cheering rigged crew, & 2-truck convoys!

const ModelKit = preload("res://scripts/ModelKit.gd")
var toys = preload("res://scripts/Toys.gd").new()
var game = null
var car = null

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
		{"name": "Fire HQ",    "pos": Vector3(-11, 0, -16.8), "exit_dir": -1.0, "color": "ef4444", "trim": "fff7db", "v_type": "fire_truck", "icon": "🚒", "crew": "char_5.glb"},
		{"name": "Police HQ",  "pos": Vector3(22, 0, -24.5),  "exit_dir":  1.0, "color": "2375ee", "trim": "fff7db", "v_type": "police_car", "icon": "🚓", "crew": "char_1.glb"},
		{"name": "Medic HQ",   "pos": Vector3(-11, 0, 16.8),  "exit_dir":  1.0, "color": "fff7db", "trim": "ef4444", "v_type": "ambulance",  "icon": "🚑", "crew": "char_0.glb"},
		{"name": "Mail Depot", "pos": Vector3(11, 0, -16.8),  "exit_dir": -1.0, "color": "1d4ed8", "trim": "f7f9fc", "v_type": "mail_truck", "icon": "📦", "crew": "char_2.glb"},
		{"name": "Build Yard", "pos": Vector3(11, 0, 16.8),   "exit_dir":  1.0, "color": "ffb421", "trim": "203354", "v_type": "bulldozer",  "icon": "🚜", "crew": "char_3.glb"},
	]
	for d in defs:
		var root := Node3D.new()
		root.position = d.pos
		add_child(root)

		# Snag-free rounded cylindrical bay pillars (wide 5.6m clearance!) + sculpted bay arch header
		for ps in [-1, 1]:
			toys.part(root, Vector3(ps * 3.15, 1.85, 0), Vector3(0.68, 3.7, 2.75), d.color)
			toys.part(root, Vector3(ps * 3.15, 0.36, 0), Vector3(0.80, 0.72, 2.90), "94a3b8")
			game.district.solid_cyl(d.pos + Vector3(ps * 3.15, 1.8, 0), 0.36, 3.6, game.district, 1, false)
		toys.part(root, Vector3(0, 3.80, 0), Vector3(7.1, 0.78, 3.15), d.color)
		toys.part(root, Vector3(0, 4.26, 0), Vector3(7.35, 0.26, 3.35), d.trim)
		# Recessed overhead roll-up door housing box
		toys.part(root, Vector3(0, 3.45, 0.12), Vector3(5.6, 0.42, 0.55), "334155")

		# Painted Drive-In Safety Apron with Yellow Guide Stripes!
		toys.part(root, Vector3(0, 0.055, 0), Vector3(5.6, 0.07, 4.4), "475569")
		for gs in [-1, 1]:
			toys.part(root, Vector3(gs * 2.25, 0.095, 0), Vector3(0.28, 0.03, 4.1), "ffcf44")
		toys.part(root, Vector3(0, 0.095, 0), Vector3(3.4, 0.03, 2.4), "ffcf44")

		# Warm Interior Bay Ceiling Strip Light (illuminates bay when door opens!)
		var bay_light: MeshInstance3D = toys.part(root, Vector3(0, 3.32, 0), Vector3(3.8, 0.12, 0.45), "fff3b0")

		# Slatted Animated Roll-Up Garage Door
		var door := Node3D.new()
		door.position = Vector3(0, 1.85, 0)
		root.add_child(door)
		toys.part(door, Vector3.ZERO, Vector3(5.45, 3.15, 0.20), d.trim)
		for sl in 5:
			toys.part(door, Vector3(0, -1.15 + float(sl) * 0.56, 0.11), Vector3(5.25, 0.07, 0.04), "94a3b8")
			toys.part(door, Vector3(0, -1.15 + float(sl) * 0.56, -0.11), Vector3(5.25, 0.07, 0.04), "94a3b8")

		# Twin Flashing Roof Dispatch Beacons + OmniLight3D
		var beacon_col: String = "ffaa1d" if d.v_type in ["mail_truck", "bulldozer"] else ("2375ee" if d.v_type == "police_car" else "ff3935")
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(beacon_col)
		lamp.light_energy = 5.5
		lamp.omni_range = 10.0
		lamp.position = Vector3(0, 4.9, 0)
		lamp.visible = false
		root.add_child(lamp)
		for bs in [-1, 1]:
			toys.part(root, Vector3(bs * 1.9, 4.55, 0), Vector3(0.56, 0.44, 0.56), beacon_col, 2)

		# Cheering Station Crew Character standing safely beside the bay pillar!
		var crew_pos := Vector3(3.85, 0.0, float(d.exit_dir) * 1.15)
		var crew_yaw: float = 0.0 if float(d.exit_dir) > 0.0 else PI
		var placed_crew: Dictionary = ModelKit.place_animated(root, str(d.crew), crew_pos, 1.68, crew_yaw)
		var crew_ap: AnimationPlayer = placed_crew.get("anim", null)
		var crew_idle: String = ""
		var crew_cheer: String = ""
		if crew_ap != null:
			ModelKit.configure_loops(crew_ap, ["idle", "emote-yes", "jump"])
			crew_idle = ModelKit.pick_anim(crew_ap, ["idle", "static"])
			crew_cheer = ModelKit.pick_anim(crew_ap, ["emote-yes", "jump", "idle"])
			if crew_idle != "":
				crew_ap.play(crew_idle)

		var lbl := Label3D.new()
		lbl.text = d.name.to_upper()
		lbl.font_size = 52
		lbl.outline_size = 14
		lbl.outline_modulate = Color("123557")
		lbl.pixel_size = 0.02
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 5.4, 0)
		root.add_child(lbl)

		stations.append({
			"name": d.name,
			"pos": d.pos,
			"exit_dir": d.exit_dir,
			"v_type": d.v_type,
			"icon": d.icon,
			"door": door,
			"door_open": 0.0,
			"bay_light": bay_light,
			"lamp": lamp,
			"alarm_t": 0.0,
			"crew_ap": crew_ap,
			"crew_idle": crew_idle,
			"crew_cheer": crew_cheer,
			"crew_anim": crew_idle,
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
		var dist: float = car.position.distance_to(st.pos)
		if dist < 4.8:
			active_station_idx = i

		# Roll-up door opens smoothly when approaching OR during alarm
		var want_open: float = 1.0 if (dist < 8.5 or st.alarm_t > 0.0) else 0.0
		st.door_open = lerpf(st.door_open, want_open, minf(1.0, dt * 5.5))
		st.door.position.y = lerpf(1.85, 3.38, st.door_open)
		st.door.scale.y = lerpf(1.0, 0.08, st.door_open)
		if is_instance_valid(st.bay_light):
			st.bay_light.visible = st.door_open > 0.15

		# Cheering crew animation when player pulls into bay or triggers alarm!
		var cap = st.get("crew_ap", null)
		if cap != null and is_instance_valid(cap):
			if dist > 45.0:
				cap.active = false
			else:
				cap.active = true
				var want_a: String = str(st.crew_cheer) if (dist < 8.5 or st.alarm_t > 0.0) else str(st.crew_idle)
				if want_a != "" and want_a != str(st.crew_anim):
					cap.play(want_a, 0.2)
					st.crew_anim = want_a
				cap.speed_scale = 1.25 if (dist < 8.5 or st.alarm_t > 0.0) else 1.0

		# Alarm beacon flash
		if st.alarm_t > 0.0:
			st.alarm_t = maxf(0.0, st.alarm_t - dt)
			st.lamp.visible = (dist < 32.0 and sin(clock * 16.0) > 0.0)
		else:
			st.lamp.visible = false

	# Flash 2-truck Station Convoy lights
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
