extends Node3D

## Siren City 4.0 — Playable Siren Spaceport & Moon Base Low-Gravity Level!
## Dedicated 3D lunar world centered at ORIGIN = Vector3(0, 0, -300) (completely separate
## from 2x2 Super-City [-45..135] and Siren Bay [222..378] so collisions never conflict!).
## Features sculpted crater rims, 4 glowing cyan Low-G Launch Ramps, towering Siren Rocket,
## Glass Lunar Dome HQ, Crystal Spire Grove, giant Earth & ringed Saturn in a starry sky,
## 4 friendly waving Moon Aliens, Moon-Dust puffs, and 4 interactive Moon Mini-Games!

var toys = preload("res://scripts/Toys.gd").new()
const ORDER: Array = ["stars", "rocket", "satellite", "mice", "mail", "aliens", "crystals", "tow"]
const QuestKit = preload("res://scripts/QuestKit.gd")
var quest = QuestKit.new()
var rocket_ship: Node3D = null
var rocket_t: float = 0.0       # Counts down while the fuelled rocket flies its lap of honour

const ORIGIN := Vector3(0.0, 0.0, -300.0)
const BOUNDS_MIN := Vector3(-76.0, 0.0, -376.0)
const BOUNDS_MAX := Vector3(76.0, 0.0, -224.0)
const SPAWN_POS := Vector3(0.0, 0.0, -282.0)

var game = null
var car = null
var built: bool = false

# World animation & terrain nodes
var craters: Array = []          # Array of {"cx": float, "cz": float, "r": float, "h": float}
var launch_ramps: Array = []     # Array of {"pos": Vector3, "dir": Vector3, "right": Vector3, "len": float, "w": float, "h": float}
var landmark_centers: Array = [] # Array of {"pos": Vector3, "r": float, "name": String}
var aliens: Array = []           # Array of [Node3D, Vector3, float phase, float cheer_t]
var sky_stars: Array = []
var radar_dish: Node3D = null
var rocket_flames: Node3D = null
var earth_node: Node3D = null
var saturn_node: Node3D = null
var dust_fx: CPUParticles3D = null
var moon_beacon: Node3D = null
var helmet_node: Node3D = null
var ramp_cd: float = 0.0
var horn_cd: float = 0.0

# Active Moon Mini-Game State ("stars", "satellite", "mail", "crystals")
var mission_type: String = ""
var mission_label: String = ""
var mission_pos: Vector3 = SPAWN_POS
var mission_progress: float = 0.0
var mission_active: bool = false
var mission_cooldown: float = 0.0
var mission_index: int = 0
var moon_rescues: int = 0
var mission_root: Node3D = null
var mission_targets: Array = [] # Array of {"node": Node3D, "pos": Vector3, "done": bool}


func setup(g, c) -> void:
	game = g
	car = c
	if built:
		return
	built = true
	position = Vector3.ZERO
	_build_lunar_surface()
	_build_landmarks()
	_build_sky_planets()
	_build_aliens()
	_build_fx()
	mission_root = Node3D.new()
	mission_root.name = "MoonMissionProps"
	add_child(mission_root)
	add_child(quest)
	quest.setup(game, car, toys, get_ground_height)
	visible = false


func _add_solid_cyl(pos: Vector3, r: float, h: float = 6.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = h
	col.shape = cyl
	body.position = pos + Vector3(0.0, h * 0.5, 0.0)
	body.add_child(col)
	add_child(body)


func _moon_sign(pos: Vector3, text: String, col: String = "ffd440") -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.outline_size = 16
	lbl.outline_modulate = Color("0f172a")
	lbl.modulate = Color(col)
	lbl.pixel_size = 0.030
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	add_child(lbl)


func get_ground_height(x: float, z: float) -> float:
	if z > -210.0:
		return 0.0
	var y: float = 0.0
	for cr in craters:
		var dx: float = x - float(cr["cx"])
		var dz: float = z - float(cr["cz"])
		var d: float = sqrt(dx * dx + dz * dz)
		var r: float = float(cr["r"])
		if d < r * 1.35:
			var rim_u: float = absf(d - r * 0.78) / (r * 0.42)
			if rim_u < 1.0:
				var rh: float = float(cr["h"]) * 0.5 * (1.0 + cos(PI * rim_u))
				if rh > y:
					y = rh
	for rm in launch_ramps:
		var p: Vector3 = rm["pos"]
		var d_v: Vector3 = rm["dir"]
		var rt: Vector3 = rm["right"]
		var rx: float = x - p.x
		var rz: float = z - p.z
		var along: float = rx * d_v.x + rz * d_v.z
		var side: float = absf(rx * rt.x + rz * rt.z)
		var rlen: float = float(rm["len"])
		if along >= 0.0 and along <= rlen and side <= float(rm["w"]) * 0.55:
			var ry: float = float(rm["h"]) * (along / rlen)
			if ry > y:
				y = ry
	return y


func get_ground_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.6
	var hl: float = get_ground_height(x - eps, z)
	var hr: float = get_ground_height(x + eps, z)
	var hb: float = get_ground_height(x, z - eps)
	var hf: float = get_ground_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hb - hf).normalized()


func _build_lunar_surface() -> void:
	# Bright Silver-Lavender Cartoon Moon Floor!
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(220.0, 220.0)
	floor_m.mesh = pm
	floor_m.material_override = toys.get_mat("cbd5e1")
	floor_m.position = ORIGIN
	add_child(floor_m)

	# Soft Lunar Track Ring Marking + Sculpted Crater Rims!
	craters.clear()
	var crater_specs: Array = [
		[0.0, -300.0, 12.0, 1.35, "94a3b8"],
		[-44.0, -258.0, 10.5, 1.45, "a5b4fc"],
		[46.0, -258.0, 11.0, 1.40, "94a3b8"],
		[-46.0, -344.0, 11.5, 1.50, "c4b5fd"],
		[44.0, -344.0, 10.0, 1.35, "94a3b8"],
		[0.0, -356.0, 9.5, 1.25, "fde68a"], # Cheese-Moon Golden Crater!
	]
	for cs in crater_specs:
		var cx: float = float(cs[0])
		var cz: float = float(cs[1])
		var rad: float = float(cs[2])
		var ch: float = float(cs[3])
		var col: String = str(cs[4])
		craters.append({"cx": cx, "cz": cz, "r": rad, "h": ch})
		# Outer soft rim ring + darker crater bowl
		toys.part(self, Vector3(cx, 0.14, cz), Vector3(rad * 2.1, 0.28, rad * 2.1), "e2e8f0", 2)
		toys.part(self, Vector3(cx, 0.20, cz), Vector3(rad * 1.48, 0.22, rad * 1.48), col, 2)

	# 4 Glowing Neon Cyan Low-Gravity Lunar Jump Ramps!
	launch_ramps.clear()
	var ramp_specs: Array = [
		[Vector3(32.0, 0.0, -308.0), 0.0],
		[Vector3(-32.0, 0.0, -292.0), PI],
		[Vector3(-8.0, 0.0, -336.0), PI * 0.5],
		[Vector3(8.0, 0.0, -264.0), -PI * 0.5],
	]
	for rs in ramp_specs:
		var pos: Vector3 = rs[0]
		var yaw: float = float(rs[1])
		var dir := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
		var right := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
		launch_ramps.append({"pos": pos, "dir": dir, "right": right, "len": 6.5, "w": 5.4, "h": 1.95})
		var rn := Node3D.new()
		rn.position = pos
		rn.rotation.y = yaw
		add_child(rn)
		var deck: MeshInstance3D = toys.part(rn, Vector3(0, 0.95, 3.25), Vector3(5.2, 0.24, 6.7), "38bdf8")
		deck.rotation.x = -0.29
		deck.set_meta("finish", "emissive_lamp")
		for k in 3:
			var chv: MeshInstance3D = toys.part(rn, Vector3(0, 0.45 + float(k) * 0.55, 1.4 + float(k) * 1.8), Vector3(3.8, 0.10, 0.55), "ffd440")
			chv.rotation.x = -0.29
			chv.set_meta("finish", "emissive_lamp")

	# Glowing Lunar Mission Beacon
	moon_beacon = Node3D.new()
	moon_beacon.visible = false
	add_child(moon_beacon)
	toys.part(moon_beacon, Vector3(0, 0.18, 0), Vector3(7.4, 0.18, 7.4), "ffd440", 2)
	toys.part(moon_beacon, Vector3(0, 0.24, 0), Vector3(5.6, 0.20, 5.6), "c084fc", 2)


func _build_landmarks() -> void:
	landmark_centers.clear()

	# 1. SIREN ROCKET LAUNCHPAD (North-West: -46, -342) — Towering Red & White Moon Rocket!
	var rk := Vector3(-46.0, 0.0, -342.0)
	_add_solid_cyl(rk, 10.0)
	landmark_centers.append({"pos": rk, "r": 11.0, "name": "Siren Rocket"})
	toys.part(self, rk + Vector3(0, 0.35, 0), Vector3(18.0, 0.7, 18.0), "475569", 2)
	toys.part(self, rk + Vector3(0, 0.75, 0), Vector3(13.5, 0.25, 13.5), "ffd440", 2)
	rocket_ship = Node3D.new()
	rocket_ship.position = rk
	add_child(rocket_ship)
	toys.part(rocket_ship, Vector3(0, 6.2, 0), Vector3(4.6, 10.8, 4.6), "f8fafc", 2)
	toys.part(rocket_ship, Vector3(0, 8.2, 0), Vector3(4.8, 1.6, 4.8), "ff424b", 2)
	toys.part(rocket_ship, Vector3(0, 13.6, 0), Vector3(4.6, 4.2, 4.6), "ff424b", 4) # Rocket nose cone!
	toys.part(rocket_ship, Vector3(0, 6.8, 2.35), Vector3(1.8, 1.8, 0.45), "72e1ff", 1) # Porthole window
	for fi in 4:
		var fa: float = float(fi) * PI * 0.5
		toys.part(rocket_ship, Vector3(cos(fa) * 3.1, 2.4, sin(fa) * 3.1), Vector3(1.8, 3.6, 0.55), "ff424b").rotation.y = -fa
	rocket_flames = Node3D.new()
	rocket_flames.position = Vector3(0, 1.1, 0)
	rocket_ship.add_child(rocket_flames)
	var rfl: MeshInstance3D = toys.part(rocket_flames, Vector3.ZERO, Vector3(3.2, 1.6, 3.2), "ff832a", 1)
	rfl.set_meta("finish", "emissive_lamp")
	_moon_sign(rk + Vector3(0, 17.5, 0), "SIREN ROCKET", "ffcf44")

	# 2. GLASS LUNAR DOME HQ (North-East: 48, -342) — Cozy Translucent Moon Base + Spinning Radar!
	var dm := Vector3(48.0, 0.0, -342.0)
	_add_solid_cyl(dm, 11.5)
	landmark_centers.append({"pos": dm, "r": 12.5, "name": "Lunar Dome HQ"})
	toys.part(self, dm + Vector3(0, 0.5, 0), Vector3(22.0, 1.0, 22.0), "64748b", 2)
	var dome_mi := MeshInstance3D.new()
	var dome_m := SphereMesh.new()
	dome_m.radius = 9.5
	dome_m.height = 14.0
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.45, 0.88, 1.0, 0.44)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.roughness = 0.12
	dome_m.material = dmat
	dome_mi.mesh = dome_m
	dome_mi.position = dm + Vector3(0, 2.2, 0)
	add_child(dome_mi)
	toys.part(self, dm + Vector3(0, 2.2, 0), Vector3(7.0, 3.6, 7.0), "fff7db") # Cozy inner Moon lab
	toys.part(self, dm + Vector3(0, 4.4, 0), Vector3(7.6, 1.2, 7.6), "2563eb")
	radar_dish = Node3D.new()
	radar_dish.position = dm + Vector3(0, 9.6, 0)
	add_child(radar_dish)
	toys.part(radar_dish, Vector3(0, 0.6, 0), Vector3(0.45, 1.4, 0.45), "e2e8f0", 2)
	toys.part(radar_dish, Vector3(0, 1.5, 0.45), Vector3(3.4, 0.45, 3.4), "ffd440", 2).rotation.x = 0.65
	_moon_sign(dm + Vector3(0, 13.5, 0), "LUNAR DOME HQ", "72e1ff")

	# 3. GLOWING CRYSTAL SPIRE GROVE (South-East: 50, -256)
	var cg := Vector3(50.0, 0.0, -256.0)
	_add_solid_cyl(cg, 9.0)
	landmark_centers.append({"pos": cg, "r": 10.0, "name": "Crystal Grove"})
	var c_cols: Array = ["c084fc", "38bdf8", "ff66b2", "6df3c8", "ffd440"]
	for ci in 5:
		var ca: float = float(ci) * TAU / 5.0
		var sp_c: MeshInstance3D = toys.part(self, cg + Vector3(cos(ca) * 3.8, 3.2 + float(ci % 2) * 1.4, sin(ca) * 3.8), Vector3(2.2, 6.8 + float(ci % 2) * 2.5, 2.2), c_cols[ci], 4)
		sp_c.rotation.z = cos(ca) * 0.22
		sp_c.set_meta("finish", "emissive_lamp")
	_moon_sign(cg + Vector3(0, 11.2, 0), "CRYSTAL GROVE", "c084fc")

	# 4. ALIEN FRIENDLY OUTPOST (South-West: -48, -256) — Cute UFO Diner & Flag!
	var ufo := Vector3(-48.0, 0.0, -256.0)
	_add_solid_cyl(ufo, 9.0)
	landmark_centers.append({"pos": ufo, "r": 10.0, "name": "Alien Outpost"})
	toys.part(self, ufo + Vector3(0, 2.6, 0), Vector3(13.5, 1.8, 13.5), "94a3b8", 2)
	var u_ring: MeshInstance3D = toys.part(self, ufo + Vector3(0, 2.6, 0), Vector3(14.2, 0.55, 14.2), "6df3c8", 2)
	u_ring.set_meta("finish", "emissive_lamp")
	toys.part(self, ufo + Vector3(0, 4.4, 0), Vector3(7.2, 3.8, 7.2), "a855f7", 1)
	for li in 3:
		var la: float = float(li) * TAU / 3.0
		toys.rod(self, ufo + Vector3(cos(la) * 4.5, 2.2, sin(la) * 4.5), ufo + Vector3(cos(la) * 6.2, 0.0, sin(la) * 6.2), 0.45, "e2e8f0")
	_moon_sign(ufo + Vector3(0, 9.8, 0), "ALIEN OUTPOST", "6df3c8")


func _build_sky_planets() -> void:
	# Giant Blue-and-Green Earth Rising Over the Moon Horizon!
	earth_node = Node3D.new()
	earth_node.position = ORIGIN + Vector3(-28.0, 42.0, -82.0)
	add_child(earth_node)
	toys.part(earth_node, Vector3.ZERO, Vector3(24.0, 24.0, 24.0), "2563eb", 1)
	toys.part(earth_node, Vector3(-4.5, 3.0, 9.8), Vector3(9.5, 7.2, 5.0), "22c55e", 1)
	toys.part(earth_node, Vector3(5.8, -3.5, 9.2), Vector3(8.0, 6.2, 5.0), "4ade80", 1)
	toys.part(earth_node, Vector3(0.0, 10.2, 4.5), Vector3(11.0, 3.2, 8.0), "f8fafc", 1)

	# Golden Ringed Saturn Floating to the East!
	saturn_node = Node3D.new()
	saturn_node.position = ORIGIN + Vector3(42.0, 36.0, -76.0)
	saturn_node.rotation.z = 0.34
	add_child(saturn_node)
	toys.part(saturn_node, Vector3.ZERO, Vector3(13.0, 13.0, 13.0), "fbbf24", 1)
	toys.part(saturn_node, Vector3.ZERO, Vector3(25.0, 0.65, 25.0), "fde68a", 2)

	# 48 Twinkling 3D Sky Stars encircling the lunar dome sky!
	sky_stars.clear()
	for i in 48:
		var ang: float = float(i) * TAU / 48.0
		var rad: float = 82.0 + float(i % 3) * 14.0
		var sy: float = 18.0 + float((i * 17) % 34)
		var st: MeshInstance3D = toys.part(self, ORIGIN + Vector3(cos(ang) * rad, sy, sin(ang) * rad), Vector3(0.95, 0.95, 0.95), "fff7db" if i % 2 == 0 else "72e1ff", 1)
		st.set_meta("finish", "emissive_lamp")
		sky_stars.append([st, float(i) * 0.7])


func _build_aliens() -> void:
	aliens.clear()
	var spots: Array = [
		Vector3(-34.0, 0.0, -258.0), Vector3(34.0, 0.0, -334.0),
		Vector3(-32.0, 0.0, -334.0), Vector3(36.0, 0.0, -262.0),
	]
	for i in spots.size():
		var al := Node3D.new()
		al.position = spots[i]
		add_child(al)
		toys.part(al, Vector3(0, 1.05, 0), Vector3(1.15, 1.45, 1.05), "4ade80", 1)
		toys.part(al, Vector3(0, 2.05, 0), Vector3(1.32, 1.08, 1.15), "4ade80", 1)
		# Cute 3 big cartoon eyes & twin bobbing antennae!
		for ex in [-0.36, 0.0, 0.36]:
			toys.part(al, Vector3(ex, 2.15, 0.56), Vector3(0.28, 0.28, 0.14), "ffffff", 1)
			toys.part(al, Vector3(ex, 2.15, 0.63), Vector3(0.12, 0.12, 0.08), "0f172a", 1)
		for ax in [-0.38, 0.38]:
			toys.part(al, Vector3(ax, 2.82, 0), Vector3(0.10, 0.65, 0.10), "4ade80", 2)
			var orb: MeshInstance3D = toys.part(al, Vector3(ax, 3.20, 0), Vector3(0.28, 0.28, 0.28), "ffd440", 1)
			orb.set_meta("finish", "emissive_lamp")
		aliens.append([al, spots[i], float(i) * 1.6, 0.0])


func _build_fx() -> void:
	dust_fx = CPUParticles3D.new()
	dust_fx.amount = 28
	dust_fx.lifetime = 0.9
	dust_fx.local_coords = false
	dust_fx.emitting = false
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.35
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.92, 1.0, 0.65)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	dust_fx.mesh = sm
	dust_fx.gravity = Vector3(0, 0.6, 0)
	dust_fx.initial_velocity_min = 1.2
	dust_fx.initial_velocity_max = 2.8
	dust_fx.spread = 45.0
	add_child(dust_fx)


func _attach_space_helmet() -> void:
	_remove_space_helmet()
	if not is_instance_valid(car) or not is_instance_valid(car.model):
		return
	if GameManager.is_space(car.vehicle_type):
		return
	# Cute translucent glass Space Bubble Dome over normal trucks & Custom Super-Trucks!
	helmet_node = Node3D.new()
	helmet_node.position = Vector3(0, 1.95, 0.45)
	car.model.add_child(helmet_node)
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.55
	sph.height = 2.4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.92, 1.0, 0.34)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	sph.material = mat
	mi.mesh = sph
	helmet_node.add_child(mi)


func _remove_space_helmet() -> void:
	if is_instance_valid(helmet_node):
		helmet_node.queue_free()
	helmet_node = null


func activate(v_type: String) -> void:
	visible = true
	if is_instance_valid(car):
		car.configure_vehicle(v_type)
		car.low_gravity = true
		car.moon_bounds = true
		car.terrain_provider = self
		car.position = SPAWN_POS
		car.rotation.y = PI
		car.velocity = Vector3.ZERO
		car.enabled = true
		car.show()
		car.reset_physics_interpolation()
		_attach_space_helmet()
	_spawn_next_mission(4.4)


func activate_scenery_only() -> void:
	visible = true
	mission_active = false
	mission_cooldown = 999.0
	if is_instance_valid(moon_beacon):
		moon_beacon.visible = false
	_clear_mission_props()
	_attach_space_helmet()


func deactivate() -> void:
	visible = false
	mission_active = false
	_clear_mission_props()
	_remove_space_helmet()
	if is_instance_valid(moon_beacon):
		moon_beacon.visible = false
	if is_instance_valid(dust_fx):
		dust_fx.emitting = false
	if is_instance_valid(car):
		car.low_gravity = false
		car.moon_bounds = false


func _clear_mission_props() -> void:
	quest.clear()
	mission_targets.clear()
	if is_instance_valid(mission_root):
		for ch in mission_root.get_children():
			ch.queue_free()


func _spawn_next_mission(say_delay: float = 0.3) -> void:
	_clear_mission_props()
	mission_type = str(ORDER[mission_index % ORDER.size()])
	mission_index += 1
	mission_active = true
	mission_progress = 0.0
	var about: Dictionary = QuestKit.info("moon", mission_type)
	mission_label = str(about["label"])
	if mission_type in ["rocket", "mice", "aliens", "tow"]:
		quest.start(_quest_def(mission_type))
		quest.announce(str(about["say"]), say_delay)
		_sync_quest()
		return
	quest.announce(str(about["say"]), say_delay)
	if mission_type == "stars":
		var pts: Array = [Vector3(-18, 0, -280), Vector3(18, 0, -318), Vector3(0, 0, -352)]
		for p in pts:
			var nd := Node3D.new()
			nd.position = Vector3(p.x, get_ground_height(p.x, p.z) + 1.8, p.z)
			mission_root.add_child(nd)
			var st: MeshInstance3D = toys.part(nd, Vector3.ZERO, Vector3(1.85, 1.85, 0.75), "ffd440", 1)
			st.set_meta("finish", "emissive_lamp")
			mission_targets.append({"node": nd, "pos": p, "done": false})
		mission_pos = pts[0]
	elif mission_type == "satellite":
		mission_pos = Vector3(26, 0, -286)
		var sat := Node3D.new()
		sat.position = Vector3(26, 2.4, -286)
		mission_root.add_child(sat)
		toys.part(sat, Vector3.ZERO, Vector3(1.5, 1.5, 1.5), "ffd440")
		for s in [-1, 1]:
			toys.part(sat, Vector3(s * 2.1, 0, 0), Vector3(2.4, 0.14, 1.2), "38bdf8")
		mission_targets.append({"node": sat, "pos": mission_pos, "done": false})
	elif mission_type == "mail":
		mission_pos = Vector3(34, 0, -330)
	else: # crystals
		var cpts: Array = [Vector3(-24, 0, -312), Vector3(24, 0, -310), Vector3(22, 0, -268)]
		for cp in cpts:
			var cn := Node3D.new()
			cn.position = Vector3(cp.x, get_ground_height(cp.x, cp.z) + 1.4, cp.z)
			mission_root.add_child(cn)
			var cm: MeshInstance3D = toys.part(cn, Vector3.ZERO, Vector3(1.75, 2.6, 1.75), "c084fc", 4)
			cm.set_meta("finish", "emissive_lamp")
			mission_targets.append({"node": cn, "pos": cp, "done": false})
		mission_pos = cpts[0]
	if is_instance_valid(moon_beacon):
		moon_beacon.position = Vector3(mission_pos.x, get_ground_height(mission_pos.x, mission_pos.z) + 0.1, mission_pos.z)
		moon_beacon.visible = true


func _quest_def(id: String) -> Dictionary:
	match id:
		"rocket":
			return {
				"kind": "carry", "goal": Vector3(-34, 0, -329), "reach": 5.0,
				"spots": [Vector3(-14, 0, -318), Vector3(20, 0, -300), Vector3(-26, 0, -286)],
				"build": func(nd, _i):
					var can: MeshInstance3D = toys.part(nd, Vector3(0, 1.3, 0), Vector3(1.5, 2.1, 1.5), "22c55e", 2)
					can.set_meta("finish", "emissive_lamp")
					toys.part(nd, Vector3(0, 2.45, 0), Vector3(0.9, 0.3, 0.9), "fff7db", 2)
					toys.part(nd, Vector3(0, 0.6, 0), Vector3(1.6, 0.25, 1.6), "ffd440", 2),
				"build_goal": func(nd): quest.badge(nd, "🚀", 5.5),
				"on_done": func(_i):
					if quest.done_count() == quest.total():
						rocket_t = 7.0
						car.sound("20_trumpet_charge.wav"),
			}
		"mice":
			return {
				"kind": "collect", "ordered": true, "reach": 4.6,
				"spots": [Vector3(6, 0, -322), Vector3(22, 0, -330), Vector3(20, 0, -290), Vector3(-6, 0, -276), Vector3(-22, 0, -300)],
				"build": func(nd, _i):
					toys.part(nd, Vector3(0, 0.12, 0), Vector3(3.0, 0.2, 3.0), "64748b", 2)
					toys.part(nd, Vector3(0, 1.0, 0), Vector3(1.5, 1.6, 1.4), "cbd5e1", 1)
					for s in [-0.55, 0.55]:
						toys.part(nd, Vector3(s, 1.95, 0), Vector3(0.8, 0.8, 0.3), "ff9ebb", 1)
						toys.part(nd, Vector3(s * 0.55, 1.3, 0.62), Vector3(0.2, 0.26, 0.16), "0f172a", 1)
					toys.part(nd, Vector3(0, 1.0, 0.75), Vector3(0.26, 0.22, 0.26), "ff66b2", 1),
			}
		"aliens":
			return {
				"kind": "poke",
				"spots": aliens.map(func(al): return al[1]),
				"build": func(nd, _i): quest.badge(nd, "👋", 5.0),
				"on_done": func(i): aliens[i][3] = 4.0,
			}
		_: # tow
			return {
				"kind": "lead", "goal": Vector3(32, 0, -326), "reach": 5.0,
				"spots": [Vector3(-22, 0, -312)],
				"build": func(nd, _i):
					var rover := Node3D.new()
					rover.scale = Vector3.ONE * 0.75
					nd.add_child(rover)
					toys.truck(rover, "moon_rover", {})
					quest.badge(nd, "🛞", 4.4),
				"build_goal": func(nd): quest.badge(nd, "🏠", 5.5),
			}


## Jump straight to one game (from the sticker book)
func play_now(id: String) -> void:
	mission_index = maxi(0, ORDER.find(id))
	_spawn_next_mission(4.4)


## [picture, done, total] for the picture banner
func mission_info() -> Array:
	var pic: String = str(QuestKit.info("moon", mission_type)["icon"])
	if quest.active:
		return [pic, quest.lit_count(), quest.total()]
	return [pic, mission_targets.filter(func(mt): return bool(mt["done"])).size(), mission_targets.size()]


func _sync_quest() -> void:
	mission_pos = quest.target
	if is_instance_valid(moon_beacon):
		moon_beacon.position = Vector3(mission_pos.x, get_ground_height(mission_pos.x, mission_pos.z) + 0.12, mission_pos.z)
		moon_beacon.visible = true


## 0 to 1 while the rocket is flying, so the camera can pull back and watch
func launch_view() -> float:
	return clampf(minf(rocket_t, 7.0 - rocket_t) * 1.2, 0.0, 1.0) if visible else 0.0


func trigger_moon_action() -> void:
	if not visible or not is_instance_valid(car):
		return
	GameManager.haptic(24)
	# Always give a joyful Low-Gravity Moon Hop when tapping the Moon Action button!
	if not car.flight and car.jumping <= 0.05:
		car.jumping = 1.0
		car.pulse_squash(-4.2)
		car.sound("15_slide_whistle_up.wav")
	quest.poke()
	if mission_active:
		var cp: Vector3 = car.position
		if mission_type == "satellite" and cp.distance_to(mission_pos) < 12.0:
			_complete_mission()
			return
		if mission_type == "mail" and cp.distance_to(mission_pos) < 13.0:
			_complete_mission()
			return
	if game and game.toybox:
		game.toybox.spawn_splash(car.position + Vector3(0, 0.8, 0), "c084fc", 6)


func _complete_mission() -> void:
	mission_active = false
	mission_cooldown = 2.4
	moon_rescues += 1
	_clear_mission_props()
	if is_instance_valid(moon_beacon):
		moon_beacon.visible = false
	GameManager.total_stars += 1
	if GameManager.turn_taking:
		GameManager.team_rescues += 1
	GameManager.save_profile()
	GameManager.haptic(38)
	if game and game.toybox:
		game.toybox.spawn_confetti_3d(car.position + Vector3(0, 2.6, 0))
	car.sound("07_party_kazoo.wav" if moon_rescues % 2 == 0 else "20_trumpet_charge.wav")
	game.finish_minigame("moon", mission_type)


func on_horn_honked(origin: Vector3) -> void:
	if not visible:
		return
	quest.poke()
	var cheered: bool = false
	for al in aliens:
		if origin.distance_to(al[1]) < 32.0:
			al[3] = 2.6
			cheered = true
	if cheered and horn_cd <= 0.0:
		horn_cd = 1.4
		car.sound("18_magic_sparkle.wav")
		GameManager.haptic(18)


func tick_scenery(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	ramp_cd = maxf(0.0, ramp_cd - dt)
	horn_cd = maxf(0.0, horn_cd - dt)
	if is_instance_valid(radar_dish):
		radar_dish.rotation.y += dt * 1.4
	if is_instance_valid(earth_node):
		earth_node.rotation.y += dt * 0.12
	if is_instance_valid(saturn_node):
		saturn_node.rotation.y += dt * 0.18
	if is_instance_valid(rocket_flames):
		var sc: float = 0.85 + sin(clock * 18.0) * 0.25
		rocket_flames.scale = Vector3(sc, sc, sc)
	if is_instance_valid(rocket_ship):
		rocket_t = maxf(0.0, rocket_t - dt)
		var fly: float = sin((1.0 - rocket_t / 7.0) * PI) if rocket_t > 0.0 else 0.0
		rocket_ship.position.y = fly * fly * 26.0
		if rocket_t > 0.0 and game and game.toybox and randf() < 0.3:
			game.toybox.spawn_splash(rocket_ship.position + Vector3(0, 1.0, 0), "ffcf44", 2)
	for st in sky_stars:
		var m: MeshInstance3D = st[0]
		if is_instance_valid(m):
			var tw: float = 0.72 + sin(clock * 3.4 + float(st[1])) * 0.36
			m.scale = Vector3.ONE * tw
	for al in aliens:
		al[3] = maxf(0.0, float(al[3]) - dt)
		var nd: Node3D = al[0]
		var bp: Vector3 = al[1]
		var hop: float = absf(sin(clock * (6.5 if float(al[3]) > 0.0 else 2.2) + float(al[2]))) * (1.8 if float(al[3]) > 0.0 else 0.35)
		nd.position = bp + Vector3(0, hop, 0)
		nd.rotation.y = sin(clock * 1.8 + float(al[2])) * 0.45
	# Launch off glowing Lunar Jump Ramps into slow-motion Low-G Moon Hops!
	if not car.flight and car.jumping <= 0.05 and ramp_cd <= 0.0 and car.velocity.length() > 3.0:
		for rm in launch_ramps:
			var p: Vector3 = rm["pos"]
			var d_v: Vector3 = rm["dir"]
			var tip: Vector3 = p + d_v * (float(rm["len"]) * 0.85)
			if Vector2(car.position.x - tip.x, car.position.z - tip.z).length() < 3.4:
				ramp_cd = 1.4
				car.jumping = 1.0
				car.pulse_squash(-4.8)
				car.sound("15_slide_whistle_up.wav")
				GameManager.haptic(26)
				if game and game.toybox:
					game.toybox.spawn_splash(car.position + Vector3(0, 1.0, 0), "72e1ff", 7)
				break
	if is_instance_valid(dust_fx):
		dust_fx.position = car.position - car.transform.basis.z * 2.0 + Vector3(0, 0.3, 0)
		dust_fx.emitting = car.velocity.length() > 1.8 and car.jumping <= 0.1 and not car.flight


func tick(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	tick_scenery(dt, clock)
	quest.tick_voice(dt)
	if is_instance_valid(moon_beacon) and moon_beacon.visible:
		var ps: float = 1.0 + sin(clock * 5.0) * 0.10
		moon_beacon.scale = Vector3(ps, 1.0, ps)
	if not mission_active:
		mission_cooldown -= dt
		if mission_cooldown <= 0.0:
			_spawn_next_mission()
		return
	if quest.active:
		if quest.tick(dt, clock):
			_complete_mission()
		else:
			_sync_quest()
		return
	var cp: Vector3 = car.position
	if mission_type in ["stars", "crystals"]:
		var done_cnt: int = 0
		for mt in mission_targets:
			var nd: Node3D = mt["node"]
			if not bool(mt["done"]):
				if is_instance_valid(nd):
					nd.rotation.y += dt * 3.0
					nd.position.y = get_ground_height(mt["pos"].x, mt["pos"].z) + 1.6 + sin(clock * 4.0 + float(mt["pos"].x)) * 0.35
				if Vector2(cp.x - mt["pos"].x, cp.z - mt["pos"].z).length() < 4.5:
					mt["done"] = true
					if is_instance_valid(nd):
						nd.visible = false
					car.sound("18_magic_sparkle.wav" if mission_type == "stars" else "08_boing_spring.wav")
					GameManager.haptic(22)
					if game and game.toybox:
						game.toybox.spawn_splash(mt["pos"] + Vector3(0, 1.4, 0), "ffd440" if mission_type == "stars" else "c084fc", 7)
			if bool(mt["done"]):
				done_cnt += 1
		if done_cnt >= 3:
			_complete_mission()
		else:
			for mt in mission_targets:
				if not bool(mt["done"]):
					mission_pos = mt["pos"]
					moon_beacon.position = Vector3(mission_pos.x, get_ground_height(mission_pos.x, mission_pos.z) + 0.1, mission_pos.z)
					break
	elif mission_type == "satellite" and not mission_targets.is_empty():
		var sat_n: Node3D = mission_targets[0]["node"]
		if is_instance_valid(sat_n):
			sat_n.rotation.y += dt * 2.2
			sat_n.position.y = 2.4 + sin(clock * 3.5) * 0.4
		if Vector2(cp.x - mission_pos.x, cp.z - mission_pos.z).length() < 6.0:
			_complete_mission()
	elif mission_type == "mail":
		if Vector2(cp.x - mission_pos.x, cp.z - mission_pos.z).length() < 6.5:
			_complete_mission()
