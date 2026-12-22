extends Node3D

## Siren City 4.0 — Playable Dinosaur Park & Prehistoric Safari Island!
## Dedicated lush 3D jungle island centered at ORIGIN = Vector3(-300, 0, 0) (completely separate
## from 2x2 Super-City [-45..135], Siren Bay [222..378] & Moon Base [z=-300] so zero collision conflicts!).
## Features Volcano Mt. Rumble with rising lava-lamp bubbles, Dino Park Wooden Gate,
## Fossil Museum Lodge, Amber Waterfall Lagoon, 4 friendly sculpted animated 3D Dinosaurs
## (T-Rex, Triceratops, Brontosaurus, Baby Stegosaurus), wooden log ramps & 4 Dino Safari Mini-Games!

var toys = preload("res://scripts/Toys.gd").new()
const ORDER: Array = ["berries", "wake", "eggs", "parade", "geyser", "fossil", "jeep", "footprints"]
const QuestKit = preload("res://scripts/QuestKit.gd")
var quest = QuestKit.new()
var skeleton: Array = []        # Dug-up bones on show outside the Fossil Lodge

const ORIGIN := Vector3(-300.0, 0.0, 0.0)
const BOUNDS_MIN := Vector3(-376.0, 0.0, -76.0)
const BOUNDS_MAX := Vector3(-224.0, 0.0, 76.0)
const SPAWN_POS := Vector3(-300.0, 0.0, 22.0)

var game = null
var car = null
var built: bool = false

var landmark_centers: Array = [] # Array of {"pos": Vector3, "r": float, "name": String}
var log_ramps: Array = []        # Array of {"pos": Vector3, "dir": Vector3, "right": Vector3, "len": float, "w": float, "h": float}
var dinos: Array = []            # Array of {"node": Node3D, "home": Vector3, "tail": Node3D, "head": Node3D, "phase": float, "cheer": float}
var lava_bubbles: Array = []     # Array of {"node": Node3D, "base": Vector3, "phase": float}
var dino_beacon: Node3D = null
var ramp_cd: float = 0.0
var horn_cd: float = 0.0

# Active Dino Safari Mini-Game State ("berries", "eggs", "geyser", "jeep")
var mission_type: String = ""
var mission_label: String = ""
var mission_pos: Vector3 = SPAWN_POS
var mission_active: bool = false
var mission_cooldown: float = 0.0
var mission_index: int = 0
var dino_rescues: int = 0
var mission_root: Node3D = null
var mission_targets: Array = []


func setup(g, c) -> void:
	game = g
	car = c
	if built:
		return
	built = true
	position = Vector3.ZERO
	_build_jungle_island()
	_build_landmarks()
	_build_dinosaurs()
	_build_ferns()
	mission_root = Node3D.new()
	mission_root.name = "DinoMissionProps"
	add_child(mission_root)
	add_child(quest)
	quest.setup(game, car, toys, get_ground_height)
	_build_skeleton()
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


func _dino_sign(pos: Vector3, text: String, col: String = "ffd440") -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.outline_size = 16
	lbl.outline_modulate = Color("143623")
	lbl.modulate = Color(col)
	lbl.pixel_size = 0.030
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	add_child(lbl)


func get_ground_height(x: float, z: float) -> float:
	if x > -210.0:
		return 0.0
	var y: float = 0.0
	for rm in log_ramps:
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
	var eps: float = 0.5
	var hl: float = get_ground_height(x - eps, z)
	var hr: float = get_ground_height(x + eps, z)
	var hb: float = get_ground_height(x, z - eps)
	var hf: float = get_ground_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hb - hf).normalized()


func _build_jungle_island() -> void:
	# Turquoise Tropical Lagoon Surrounding Lush Emerald Prehistoric Island!
	var sea := MeshInstance3D.new()
	var sm := PlaneMesh.new()
	sm.size = Vector2(240.0, 240.0)
	sea.mesh = sm
	sea.material_override = toys.get_mat("199fd4")
	sea.position = ORIGIN + Vector3(0, -0.35, 0)
	add_child(sea)

	# Sandy shoreline + bright lush jungle floor + warm dirt safari trail ring!
	toys.part(self, ORIGIN + Vector3(0, -0.18, 0), Vector3(164.0, 0.36, 164.0), "f4d58d", 2)
	toys.part(self, ORIGIN + Vector3(0, -0.04, 0), Vector3(150.0, 0.24, 150.0), "4caf50", 2)
	# Warm Safari Dirt Trail Oval matching Track 8!
	toys.part(self, ORIGIN + Vector3(0, 0.09, -26.0), Vector3(58.0, 0.05, 9.0), "c89666")
	toys.part(self, ORIGIN + Vector3(0, 0.09, 29.0), Vector3(58.0, 0.05, 9.0), "c89666")
	toys.part(self, ORIGIN + Vector3(-30.0, 0.09, 1.5), Vector3(9.0, 0.05, 62.0), "c89666")
	toys.part(self, ORIGIN + Vector3(30.0, 0.09, 1.5), Vector3(9.0, 0.05, 62.0), "c89666")

	# 3 Wooden Log Safari Stunt Ramps!
	log_ramps.clear()
	var r_specs: Array = [
		[Vector3(-304.0, 0.0, -26.0), PI * 0.5],
		[Vector3(-270.0, 0.0, -4.0), 0.0],
		[Vector3(-330.0, 0.0, 4.0), PI],
	]
	for rs in r_specs:
		var pos: Vector3 = rs[0]
		var yaw: float = float(rs[1])
		var dir := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
		var right := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
		log_ramps.append({"pos": pos, "dir": dir, "right": right, "len": 6.2, "w": 5.0, "h": 1.85})
		var rn := Node3D.new()
		rn.position = pos
		rn.rotation.y = yaw
		add_child(rn)
		var deck: MeshInstance3D = toys.part(rn, Vector3(0, 0.88, 3.1), Vector3(4.8, 0.26, 6.4), "9c6644")
		deck.rotation.x = -0.29
		for s in [-2.2, 2.2]:
			var rail: MeshInstance3D = toys.part(rn, Vector3(s, 1.05, 3.1), Vector3(0.35, 0.35, 6.4), "ffd440")
			rail.rotation.x = -0.29

	# Glowing Dino Mission Beacon
	dino_beacon = Node3D.new()
	dino_beacon.visible = false
	add_child(dino_beacon)
	toys.part(dino_beacon, Vector3(0, 0.18, 0), Vector3(7.4, 0.18, 7.4), "ffd440", 2)
	toys.part(dino_beacon, Vector3(0, 0.24, 0), Vector3(5.6, 0.20, 5.6), "22c55e", 2)


func _build_landmarks() -> void:
	landmark_centers.clear()
	lava_bubbles.clear()

	# 1. VOLCANO MT. RUMBLE (North: -300, -52) — Giant Sculpted Volcano + Playful Glowing Lava-Lamp Bubbles!
	var vl := Vector3(-300.0, 0.0, -52.0)
	_add_solid_cyl(vl, 13.0)
	landmark_centers.append({"pos": vl, "r": 14.0, "name": "Mt. Rumble"})
	toys.part(self, vl + Vector3(0, 3.6, 0), Vector3(26.0, 7.2, 26.0), "5c677d", 4)
	toys.part(self, vl + Vector3(0, 8.8, 0), Vector3(18.5, 7.6, 18.5), "475569", 4)
	var lava_rim: MeshInstance3D = toys.part(self, vl + Vector3(0, 12.6, 0), Vector3(7.6, 1.2, 7.6), "ff6b2b", 2)
	lava_rim.set_meta("finish", "emissive_lamp")
	for bi in 5:
		var lb := Node3D.new()
		var base_p := vl + Vector3(cos(float(bi) * TAU / 5.0) * 2.2, 13.4, sin(float(bi) * TAU / 5.0) * 2.2)
		lb.position = base_p
		add_child(lb)
		var bm: MeshInstance3D = toys.part(lb, Vector3.ZERO, Vector3(1.45, 1.45, 1.45), "ffd440" if bi % 2 == 0 else "ff424b", 1)
		bm.set_meta("finish", "emissive_lamp")
		lava_bubbles.append({"node": lb, "base": base_p, "phase": float(bi) * 0.2})
	_dino_sign(vl + Vector3(0, 18.8, 0), "MT. RUMBLE", "ff832a")

	# 2. DINO PARK TIMBER ARCH GATE (South: -300, +48) — Twin pillar colliders so kids can drive right through!
	var gt := Vector3(-300.0, 0.0, 48.0)
	_add_solid_cyl(gt + Vector3(-5.4, 0.0, 0.0), 1.65, 9.0)
	_add_solid_cyl(gt + Vector3(5.4, 0.0, 0.0), 1.65, 9.0)
	landmark_centers.append({"pos": gt, "r": 10.5, "name": "Dino Gate"})
	for s in [-5.4, 5.4]:
		toys.part(self, gt + Vector3(s, 4.5, 0), Vector3(2.2, 9.0, 2.2), "7f5539", 2)
		var torch: MeshInstance3D = toys.part(self, gt + Vector3(s, 9.6, 0), Vector3(1.4, 1.8, 1.4), "ff832a", 1)
		torch.set_meta("finish", "emissive_lamp")
	toys.part(self, gt + Vector3(0, 8.6, 0), Vector3(14.5, 1.8, 1.8), "9c6644")
	toys.part(self, gt + Vector3(0, 9.8, 0), Vector3(9.0, 1.2, 1.2), "ffd440")
	_dino_sign(gt + Vector3(0, 12.6, 0), "DINO PARK", "ffd440")

	# 3. FOSSIL MUSEUM LODGE (West: -352, 0) — Safari Lodge + Giant White Ribcage Arch!
	var fm := Vector3(-352.0, 0.0, 0.0)
	_add_solid_cyl(fm, 11.5)
	landmark_centers.append({"pos": fm, "r": 12.5, "name": "Fossil Lodge"})
	toys.part(self, fm + Vector3(0, 2.8, 0), Vector3(12.0, 5.6, 14.0), "b07d4f")
	toys.part(self, fm + Vector3(0, 6.6, 0), Vector3(13.2, 2.8, 15.0), "2e7d32", 4)
	for ri in 4:
		var rz: float = -4.2 + float(ri) * 2.8
		toys.part(self, fm + Vector3(0, 8.8, rz), Vector3(8.5, 0.55, 0.65), "fff7db", 2)
	_dino_sign(fm + Vector3(0, 12.2, 0), "FOSSIL LODGE", "fff7db")

	# 4. AMBER WATERFALL LAGOON (East: -246, 0) — Sparkling Pond + Giant Glowing Golden Amber!
	var am := Vector3(-246.0, 0.0, 0.0)
	_add_solid_cyl(am, 11.0)
	landmark_centers.append({"pos": am, "r": 12.0, "name": "Amber Lagoon"})
	toys.part(self, am + Vector3(0, 0.35, 0), Vector3(20.0, 0.7, 20.0), "38bdf8", 2)
	toys.part(self, am + Vector3(2.0, 2.8, 0), Vector3(9.5, 5.6, 11.0), "64748b", 1)
	var amber: MeshInstance3D = toys.part(self, am + Vector3(-1.5, 4.2, 0), Vector3(4.2, 7.2, 4.2), "ffb703", 4)
	amber.set_meta("finish", "emissive_lamp")
	_dino_sign(am + Vector3(0, 11.5, 0), "AMBER LAGOON", "ffd440")


func _build_dinosaurs() -> void:
	dinos.clear()

	# 1. FRIENDLY SMILING GREEN T-REX (-284, -42)
	var trex := Node3D.new()
	trex.position = Vector3(-284.0, 0.0, -40.0)
	trex.rotation.y = 0.5
	add_child(trex)
	toys.part(trex, Vector3(0, 3.2, 0), Vector3(2.8, 3.4, 4.2), "22c55e", 1) # Belly body
	toys.part(trex, Vector3(0, 2.7, 0.6), Vector3(2.2, 2.4, 2.8), "bbf7d0", 1) # Pale tummy
	for s in [-1.1, 1.1]:
		toys.part(trex, Vector3(s, 1.3, -0.3), Vector3(1.1, 2.6, 1.4), "16a34a", 1) # Big legs
		toys.part(trex, Vector3(s * 0.95, 3.5, 1.9), Vector3(0.45, 0.45, 1.1), "22c55e", 1) # Cute tiny arms!
	var tr_h := Node3D.new()
	tr_h.position = Vector3(0, 5.2, 2.2)
	trex.add_child(tr_h)
	toys.part(tr_h, Vector3(0, 0.3, 0.6), Vector3(2.2, 1.8, 2.8), "22c55e", 1)
	for s in [-0.75, 0.75]:
		toys.part(tr_h, Vector3(s, 0.75, 1.2), Vector3(0.46, 0.46, 0.30), "ffffff", 1)
		toys.part(tr_h, Vector3(s, 0.75, 1.36), Vector3(0.20, 0.20, 0.12), "0f172a", 1)
	var tr_t := Node3D.new()
	tr_t.position = Vector3(0, 2.8, -2.0)
	trex.add_child(tr_t)
	toys.part(tr_t, Vector3(0, -0.2, -1.8), Vector3(1.4, 1.4, 3.8), "16a34a", 1)
	dinos.append({"node": trex, "home": trex.position, "tail": tr_t, "head": tr_h, "phase": 0.0, "cheer": 0.0})

	# 2. BLUE & GOLD TRICERATOPS (-316, -40)
	var tri := Node3D.new()
	tri.position = Vector3(-316.0, 0.0, -40.0)
	tri.rotation.y = -0.5
	add_child(tri)
	toys.part(tri, Vector3(0, 2.2, 0), Vector3(2.8, 2.4, 4.4), "2563eb", 1)
	for sx in [-1.1, 1.1]:
		for sz in [-1.3, 1.3]:
			toys.part(tri, Vector3(sx, 0.9, sz), Vector3(0.85, 1.8, 0.85), "1d4ed8", 2)
	var tri_h := Node3D.new()
	tri_h.position = Vector3(0, 2.7, 2.3)
	tri.add_child(tri_h)
	toys.part(tri_h, Vector3(0, 0.5, -0.2), Vector3(3.4, 2.8, 0.45), "ffd440", 1) # Iconic Shield Frill!
	toys.part(tri_h, Vector3(0, 0.1, 0.75), Vector3(1.9, 1.5, 2.1), "3b82f6", 1)
	for hx in [-0.75, 0.75]:
		var hrn: MeshInstance3D = toys.part(tri_h, Vector3(hx, 0.95, 1.25), Vector3(0.32, 1.45, 0.32), "fff7db", 4)
		hrn.rotation.x = 0.85
	var tri_t := Node3D.new()
	tri_t.position = Vector3(0, 2.0, -2.1)
	tri.add_child(tri_t)
	toys.part(tri_t, Vector3(0, -0.2, -1.2), Vector3(1.1, 1.0, 2.4), "1d4ed8", 1)
	dinos.append({"node": tri, "home": tri.position, "tail": tri_t, "head": tri_h, "phase": 1.6, "cheer": 0.0})

	# 3. TOWERING PURPLE/TEAL LONG-NECK BRONTOSAURUS (-254, 28)
	var br := Node3D.new()
	br.position = Vector3(-254.0, 0.0, 28.0)
	br.rotation.y = -2.2
	add_child(br)
	toys.part(br, Vector3(0, 2.8, 0), Vector3(3.2, 2.8, 5.2), "a855f7", 1)
	for sx in [-1.2, 1.2]:
		for sz in [-1.6, 1.6]:
			toys.part(br, Vector3(sx, 1.2, sz), Vector3(0.95, 2.6, 0.95), "7e22ce", 2)
	var br_h := Node3D.new()
	br_h.position = Vector3(0, 3.8, 2.2)
	br.add_child(br_h)
	toys.part(br_h, Vector3(0, 3.0, 0.6), Vector3(1.25, 6.2, 1.25), "c084fc", 2).rotation.x = 0.22
	toys.part(br_h, Vector3(0, 6.2, 1.6), Vector3(1.5, 1.2, 2.0), "a855f7", 1)
	var br_t := Node3D.new()
	br_t.position = Vector3(0, 2.4, -2.4)
	br.add_child(br_t)
	toys.part(br_t, Vector3(0, -0.4, -2.2), Vector3(1.2, 1.1, 4.4), "7e22ce", 1)
	dinos.append({"node": br, "home": br.position, "tail": br_t, "head": br_h, "phase": 3.1, "cheer": 0.0})

	# 4. SUNNY ORANGE BABY STEGOSAURUS (-344, 28)
	var stg := Node3D.new()
	stg.position = Vector3(-344.0, 0.0, 28.0)
	stg.rotation.y = 2.2
	add_child(stg)
	toys.part(stg, Vector3(0, 1.8, 0), Vector3(2.2, 1.9, 3.6), "ff832a", 1)
	for pi in 5:
		var pz: float = -1.3 + float(pi) * 0.65
		toys.part(stg, Vector3(0, 2.95, pz), Vector3(0.28, 1.15, 0.72), "ffd440", 4) # Diamond Stego Plates!
	for sx in [-0.9, 0.9]:
		for sz in [-1.1, 1.1]:
			toys.part(stg, Vector3(sx, 0.75, sz), Vector3(0.68, 1.5, 0.68), "ea580c", 2)
	var stg_h := Node3D.new()
	stg_h.position = Vector3(0, 1.9, 1.9)
	stg.add_child(stg_h)
	toys.part(stg_h, Vector3(0, 0.1, 0.4), Vector3(1.2, 1.0, 1.5), "ff832a", 1)
	var stg_t := Node3D.new()
	stg_t.position = Vector3(0, 1.6, -1.7)
	stg.add_child(stg_t)
	toys.part(stg_t, Vector3(0, 0.0, -1.2), Vector3(0.85, 0.85, 2.4), "ea580c", 1)
	dinos.append({"node": stg, "home": stg.position, "tail": stg_t, "head": stg_h, "phase": 4.4, "cheer": 0.0})


func _build_ferns() -> void:
	# Lush Jungle Giant Ferns & Prehistoric Palm Fronds around the perimeter!
	var f_spots: Array = [
		Vector3(-348, 0, -44), Vector3(-252, 0, -44), Vector3(-354, 0, 44), Vector3(-248, 0, 46),
		Vector3(-300, 0, 0), Vector3(-312, 0, 6), Vector3(-288, 0, -6),
	]
	for fp in f_spots:
		var fn := Node3D.new()
		fn.position = fp
		add_child(fn)
		toys.part(fn, Vector3(0, 1.4, 0), Vector3(0.45, 2.8, 0.45), "7f5539", 2)
		for fi in 6:
			var fa: float = float(fi) * TAU / 6.0
			var leaf: MeshInstance3D = toys.part(fn, Vector3(cos(fa) * 1.5, 2.8, sin(fa) * 1.5), Vector3(2.8, 0.18, 0.85), "16a34a" if fi % 2 == 0 else "22c55e", 1)
			leaf.rotation.y = -fa
			leaf.rotation.z = -0.32


func activate(v_type: String) -> void:
	visible = true
	if is_instance_valid(car):
		car.configure_vehicle(v_type)
		car.dino_bounds = true
		car.low_gravity = false
		car.moon_bounds = false
		car.terrain_provider = self
		car.position = SPAWN_POS
		car.rotation.y = PI
		car.velocity = Vector3.ZERO
		car.enabled = true
		car.show()
		car.reset_physics_interpolation()
	_spawn_next_mission(4.4)


func activate_scenery_only() -> void:
	visible = true
	mission_active = false
	mission_cooldown = 999.0
	if is_instance_valid(dino_beacon):
		dino_beacon.visible = false
	_clear_mission_props()


func deactivate() -> void:
	visible = false
	mission_active = false
	_clear_mission_props()
	if is_instance_valid(dino_beacon):
		dino_beacon.visible = false
	if is_instance_valid(car):
		car.dino_bounds = false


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
	var about: Dictionary = QuestKit.info("dino", mission_type)
	mission_label = str(about["label"])
	if mission_type in ["wake", "parade", "fossil", "footprints"]:
		quest.start(_quest_def(mission_type))
		quest.announce(str(about["say"]), say_delay)
		_sync_quest()
		return
	quest.announce(str(about["say"]), say_delay)
	if mission_type == "berries":
		var pts: Array = [Vector3(-286, 0, -24), Vector3(-318, 0, -24), Vector3(-326, 0, 18)]
		for p in pts:
			var nd := Node3D.new()
			nd.position = Vector3(p.x, 1.3, p.z)
			mission_root.add_child(nd)
			toys.part(nd, Vector3.ZERO, Vector3(1.5, 1.1, 1.5), "ff424b", 1)
			toys.part(nd, Vector3(0, 0.7, 0), Vector3(0.8, 0.4, 0.8), "22c55e", 1)
			mission_targets.append({"node": nd, "pos": p, "done": false})
		mission_pos = pts[0]
	elif mission_type == "eggs":
		var epts: Array = [Vector3(-272, 0, -10), Vector3(-274, 0, 22), Vector3(-326, 0, -10)]
		for ep in epts:
			var en := Node3D.new()
			en.position = Vector3(ep.x, 1.3, ep.z)
			mission_root.add_child(en)
			var eg: MeshInstance3D = toys.part(en, Vector3.ZERO, Vector3(1.35, 1.95, 1.35), "ffd440", 1)
			eg.set_meta("finish", "emissive_lamp")
			mission_targets.append({"node": en, "pos": ep, "done": false})
		mission_pos = epts[0]
	elif mission_type == "geyser":
		mission_pos = Vector3(-276, 0, -24)
		var gn := Node3D.new()
		gn.position = Vector3(-276, 1.4, -24)
		mission_root.add_child(gn)
		var gm_m: MeshInstance3D = toys.part(gn, Vector3.ZERO, Vector3(2.6, 2.8, 2.6), "ff6b2b", 1)
		gm_m.set_meta("finish", "emissive_lamp")
		mission_targets.append({"node": gn, "pos": mission_pos, "done": false})
	else: # jeep
		mission_pos = Vector3(-326, 0, 12)
		var jn := Node3D.new()
		jn.position = Vector3(-326, 0.2, 12)
		mission_root.add_child(jn)
		toys.part(jn, Vector3(0, 0.08, 0), Vector3(5.6, 0.16, 5.6), "8d5b34", 2)
		toys.truck(jn, "safari_jeep", {"body": "ffcf44"})
		mission_targets.append({"node": jn, "pos": mission_pos, "done": false})
	if is_instance_valid(dino_beacon):
		dino_beacon.position = Vector3(mission_pos.x, 0.15, mission_pos.z)
		dino_beacon.visible = true


func _build_skeleton() -> void:
	var root := Node3D.new()
	root.position = Vector3(-337.0, 0.0, -14.0)
	root.rotation.y = 0.9
	add_child(root)
	toys.part(root, Vector3(0, 0.25, 0), Vector3(3.4, 0.5, 8.4), "7f5539")
	for i in 4:
		var piece := Node3D.new()
		root.add_child(piece)
		skeleton.append(piece)
		piece.visible = false
	var bone: String = "fff7db"
	toys.part(skeleton[0], Vector3(0, 2.0, -2.8), Vector3(0.45, 0.45, 2.6), bone, 1) # tail
	for rz in [-0.9, 0.0, 0.9]:
		toys.part(skeleton[1], Vector3(0, 2.1, rz), Vector3(1.9, 1.7, 0.28), bone, 1) # ribs
	for s in [-0.7, 0.7]:
		toys.part(skeleton[2], Vector3(s, 1.1, 0.0), Vector3(0.4, 1.8, 0.4), bone, 2) # legs
	toys.part(skeleton[3], Vector3(0, 3.1, 2.5), Vector3(1.5, 1.3, 2.0), bone, 1) # skull
	for s in [-0.4, 0.4]:
		toys.part(skeleton[3], Vector3(s, 3.35, 3.15), Vector3(0.36, 0.36, 0.3), "1e293b", 1)


func _quest_def(id: String) -> Dictionary:
	match id:
		"wake":
			return {
				"kind": "poke",
				"spots": dinos.map(func(dn): return dn["home"]),
				"build": func(nd, _i): quest.badge(nd, "💤", 5.2),
				"on_done": func(i):
					dinos[i]["cheer"] = 4.0
					car.sound("13_dino_roar.wav"),
			}
		"parade":
			var cols: Array = ["22c55e", "38bdf8", "ff832a"]
			return {
				"kind": "lead", "goal": Vector3(-266, 0, 24), "reach": 5.0,
				"spots": [Vector3(-318, 0, -12), Vector3(-284, 0, -12), Vector3(-312, 0, 18)],
				"build": func(nd, i): quest.baby_dino(nd, cols[i]),
				"build_goal": func(nd): quest.badge(nd, "❤", 5.5),
				"on_done": func(_i): dinos[2]["cheer"] = 4.0,
			}
		"fossil":
			for piece in skeleton:
				piece.visible = false
			return {
				"kind": "collect", "reach": 4.6,
				"spots": [Vector3(-320, 0, -26), Vector3(-286, 0, 14), Vector3(-318, 0, 26), Vector3(-284, 0, -20)],
				"build": func(nd, _i):
					toys.part(nd, Vector3(0, 0.35, 0), Vector3(3.6, 1.3, 3.6), "8d5b34", 1)
					toys.part(nd, Vector3(0, 1.2, 0), Vector3(0.45, 0.45, 2.0), "fff7db", 1)
					for s in [-0.95, 0.95]:
						toys.part(nd, Vector3(0, 1.25, s), Vector3(0.8, 0.6, 0.55), "fff7db", 1),
				"on_done": func(i): skeleton[i].visible = true,
			}
		_: # footprints
			return {
				"kind": "collect", "ordered": true, "reach": 4.8,
				"spots": [Vector3(-300, 0, 12), Vector3(-314, 0, 2), Vector3(-318, 0, -16), Vector3(-302, 0, -24), Vector3(-284, 0, -16), Vector3(-276, 0, 6)],
				"build": func(nd, i):
					if i == 5:
						quest.baby_dino(nd, "ff66b2")
						return
					for step in 3:
						var side: float = -0.6 if step % 2 == 0 else 0.6
						var at := Vector3(side, 0.55, -1.6 + float(step) * 1.6)
						toys.part(nd, at, Vector3(1.0, 0.08, 1.0), "6b3f1d", 2)
						for toe in [-0.4, 0.0, 0.4]:
							toys.part(nd, at + Vector3(toe, 0.0, 0.65), Vector3(0.3, 0.08, 0.45), "6b3f1d", 2),
			}


## Jump straight to one game (from the sticker book)
func play_now(id: String) -> void:
	mission_index = maxi(0, ORDER.find(id))
	_spawn_next_mission(4.4)


## [picture, done, total] for the picture banner
func mission_info() -> Array:
	var pic: String = str(QuestKit.info("dino", mission_type)["icon"])
	if quest.active:
		return [pic, quest.lit_count(), quest.total()]
	return [pic, mission_targets.filter(func(mt): return bool(mt["done"])).size(), mission_targets.size()]


func _sync_quest() -> void:
	mission_pos = quest.target
	if is_instance_valid(dino_beacon):
		dino_beacon.position = Vector3(mission_pos.x, get_ground_height(mission_pos.x, mission_pos.z) + 0.12, mission_pos.z)
		dino_beacon.visible = true


func trigger_dino_action() -> void:
	if not visible or not is_instance_valid(car):
		return
	GameManager.haptic(24)
	car.pulse_squash(-3.8)
	car.sound("13_dino_roar.wav")
	on_horn_honked(car.position)
	if mission_active:
		var cp: Vector3 = car.position
		if mission_type in ["geyser", "jeep"] and cp.distance_to(mission_pos) < 12.0:
			_complete_mission()
			return
	if game and game.toybox:
		game.toybox.spawn_splash(car.position + Vector3(0, 1.2, 0), "22c55e", 7)


func _complete_mission() -> void:
	mission_active = false
	mission_cooldown = 2.4
	dino_rescues += 1
	_clear_mission_props()
	if is_instance_valid(dino_beacon):
		dino_beacon.visible = false
	GameManager.total_stars += 1
	if GameManager.turn_taking:
		GameManager.team_rescues += 1
	GameManager.save_profile()
	GameManager.haptic(38)
	if game and game.toybox:
		game.toybox.spawn_confetti_3d(car.position + Vector3(0, 2.6, 0))
	car.sound("07_party_kazoo.wav" if dino_rescues % 2 == 0 else "13_dino_roar.wav")
	game.finish_minigame("dino", mission_type)


func on_horn_honked(origin: Vector3) -> void:
	if not visible:
		return
	quest.poke()
	var roared: bool = false
	for dn in dinos:
		if origin.distance_to(dn["home"]) < 52.0:
			dn["cheer"] = 2.6
			roared = true
	if roared and horn_cd <= 0.0:
		horn_cd = 1.6
		car.sound("13_dino_roar.wav")
		GameManager.haptic(22)


func tick_scenery(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	ramp_cd = maxf(0.0, ramp_cd - dt)
	horn_cd = maxf(0.0, horn_cd - dt)
	# Animate Volcano Mt. Rumble Lava-Lamp Bubbles!
	for lb in lava_bubbles:
		var nd: Node3D = lb["node"]
		if is_instance_valid(nd):
			var p: float = fposmod(clock * 0.45 + float(lb["phase"]), 1.0)
			nd.position = Vector3(lb["base"]) + Vector3(sin(p * TAU) * 1.4, p * 6.5, cos(p * TAU) * 1.4)
			var s: float = sin(p * PI) * 1.15
			nd.scale = Vector3.ONE * maxf(0.15, s)
	# Animate Friendly Dinosaurs (stomp, wag tails, nod heads, jump happily when cheered!)
	for dn in dinos:
		dn["cheer"] = maxf(0.0, float(dn["cheer"]) - dt)
		var ch: float = float(dn["cheer"])
		var ph: float = float(dn["phase"])
		var dnode: Node3D = dn["node"]
		var hop: float = absf(sin(clock * 7.2 + ph)) * 1.5 if ch > 0.0 else absf(sin(clock * 2.0 + ph)) * 0.22
		dnode.position = Vector3(dn["home"]) + Vector3(0, hop, 0)
		if is_instance_valid(dn["tail"]):
			dn["tail"].rotation.y = sin(clock * (6.5 if ch > 0.0 else 2.6) + ph) * 0.36
		if is_instance_valid(dn["head"]):
			dn["head"].rotation.x = sin(clock * (5.2 if ch > 0.0 else 1.8) + ph) * 0.20
	# Wooden Log Safari Jump Ramps!
	if not car.flight and car.jumping <= 0.05 and ramp_cd <= 0.0 and car.velocity.length() > 3.0:
		for rm in log_ramps:
			var tip: Vector3 = Vector3(rm["pos"]) + Vector3(rm["dir"]) * (float(rm["len"]) * 0.85)
			if Vector2(car.position.x - tip.x, car.position.z - tip.z).length() < 3.3:
				ramp_cd = 1.4
				car.jumping = 1.0
				car.pulse_squash(-4.4)
				car.sound("08_boing_spring.wav")
				GameManager.haptic(22)
				break


func tick(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	tick_scenery(dt, clock)
	quest.tick_voice(dt)
	if is_instance_valid(dino_beacon) and dino_beacon.visible:
		var ps: float = 1.0 + sin(clock * 5.0) * 0.10
		dino_beacon.scale = Vector3(ps, 1.0, ps)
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
	if mission_type in ["berries", "eggs"]:
		var done_cnt: int = 0
		for mt in mission_targets:
			var nd: Node3D = mt["node"]
			if not bool(mt["done"]):
				if is_instance_valid(nd):
					nd.rotation.y += dt * 3.0
					nd.position.y = 1.3 + sin(clock * 4.0 + float(mt["pos"].x)) * 0.3
				if Vector2(cp.x - mt["pos"].x, cp.z - mt["pos"].z).length() < 4.8:
					mt["done"] = true
					if is_instance_valid(nd):
						nd.visible = false
					car.sound("18_magic_sparkle.wav" if mission_type == "eggs" else "08_boing_spring.wav")
					GameManager.haptic(20)
					if game and game.toybox:
						game.toybox.spawn_splash(mt["pos"] + Vector3(0, 1.4, 0), "ffd440" if mission_type == "eggs" else "ff424b", 7)
			if bool(mt["done"]):
				done_cnt += 1
		if done_cnt >= 3:
			_complete_mission()
		else:
			for mt in mission_targets:
				if not bool(mt["done"]):
					mission_pos = mt["pos"]
					dino_beacon.position = Vector3(mission_pos.x, 0.15, mission_pos.z)
					break
	elif mission_type in ["geyser", "jeep"]:
		if Vector2(cp.x - mission_pos.x, cp.z - mission_pos.z).length() < 6.5:
			_complete_mission()
