extends Node3D

## Siren City 3.0 — Milestone 10: Playable Siren Bay Archipelago Boating Level
## Dedicated ocean level centered at ORIGIN = Vector3(300, 0, 0) (completely separate
## from Downtown/Super-City [-45..135] so land & water collisions never conflict!).
## Features 5 sculpted islands, shimmering ocean water shader, jumping dolphins,
## channel buoys, boat foam wake trail, and 5 kid-friendly water rescue mini-games!

const ModelKit = preload("res://scripts/ModelKit.gd")
var toys = preload("res://scripts/Toys.gd").new()
const ORDER: Array = ["fire", "cleanup", "ring", "treasure", "tow", "dolphins", "mail", "slalom"]
const QuestKit = preload("res://scripts/QuestKit.gd")
var quest = QuestKit.new()

const ORIGIN := Vector3(300.0, 0.0, 0.0)
const BOUNDS_MIN := Vector3(222.0, 0.0, -78.0)
const BOUNDS_MAX := Vector3(378.0, 0.0, 78.0)
const MARINA_DROP := Vector3(275.0, 0.0, 0.0)
const SPAWN_POS := Vector3(286.0, 0.0, 4.0)

var game = null
var car = null
var built: bool = false

# World animation & FX nodes
var ocean_mesh: MeshInstance3D = null
var lighthouse_beam: Node3D = null
var wake_fx: CPUParticles3D = null
var spray_fx: CPUParticles3D = null
var buoys: Array = []
var dolphins: Array = []
var island_centers: Array = [] # Array of {"pos": Vector3, "r": float, "name": String, "pier": Vector3}

# Active Water Mini-Game State
# Types: "fire", "ring", "tow", "mail", "slalom"
var mission_type: String = ""
var mission_label: String = ""
var mission_pos: Vector3 = SPAWN_POS
var mission_progress: float = 0.0
var mission_active: bool = false
var mission_cooldown: float = 0.0
var mission_index: int = 0
var harbor_rescues: int = 0
var boat_action_t: float = 0.0
var spray_hold_t: float = 0.0
var horn_cd: float = 0.0
var wait_t: float = 0.0          # Waiting beside a job for a moment does it too

# Mini-game prop nodes
var mission_root: Node3D = null
var fire_flames: Array = []
var ring_targets: Array = [] # Array of {"node": Node3D, "pos": Vector3, "saved": bool}
var tow_boat_node: Node3D = null
var tow_hooked: bool = false
var tow_rope_mesh: MeshInstance3D = null
var slalom_gates: Array = [] # Array of {"node": Node3D, "pos": Vector3, "passed": bool}
var flying_props: Array = [] # Array of {"node": Node3D, "start": Vector3, "end": Vector3, "t": float}
var harbor_beacon: Node3D = null


func setup(g, c) -> void:
	game = g
	car = c
	if built:
		return
	built = true
	position = Vector3.ZERO
	_build_ocean()
	_build_islands()
	_build_channel_buoys()
	_build_dolphins()
	_build_fx()
	mission_root = Node3D.new()
	mission_root.name = "HarborMissionProps"
	add_child(mission_root)
	add_child(quest)
	quest.setup(game, car, toys)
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


func _build_ocean() -> void:
	ocean_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(240.0, 240.0)
	pm.subdivide_width = 36
	pm.subdivide_depth = 36
	ocean_mesh.mesh = pm
	if ResourceLoader.exists("res://shaders/ocean_water.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/ocean_water.gdshader")
		sm.set_shader_parameter("deep_color", Color(0.05, 0.44, 0.72, 1.0))
		sm.set_shader_parameter("shallow_color", Color(0.14, 0.76, 0.88, 1.0))
		sm.set_shader_parameter("wave_amp", 0.14)
		ocean_mesh.material_override = sm
	else:
		ocean_mesh.material_override = toys.get_mat("199fd4")
	ocean_mesh.position = ORIGIN + Vector3(0.0, 0.0, 0.0)
	add_child(ocean_mesh)

	# Glowing Harbor Target Beacon Ring (floats on water surface)
	harbor_beacon = Node3D.new()
	harbor_beacon.visible = false
	add_child(harbor_beacon)
	toys.part(harbor_beacon, Vector3(0.0, 0.16, 0.0), Vector3(7.4, 0.16, 7.4), "ffcf44", 2)
	toys.part(harbor_beacon, Vector3(0.0, 0.22, 0.0), Vector3(5.6, 0.18, 5.6), "20b8e6", 2)


func _island_sign(pos: Vector3, text: String, col: String = "ffcf44") -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.outline_size = 16
	lbl.outline_modulate = Color("123557")
	lbl.modulate = Color(col)
	lbl.pixel_size = 0.030
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	add_child(lbl)


func _build_palm_tree(pos: Vector3, yaw: float) -> void:
	var tr := Node3D.new()
	tr.position = pos
	tr.rotation.y = yaw
	add_child(tr)
	for i in 4:
		var seg: MeshInstance3D = toys.part(tr, Vector3(float(i) * 0.22, 0.7 + float(i) * 1.15, 0.0), Vector3(0.46 - float(i) * 0.04, 1.25, 0.46 - float(i) * 0.04), "9c6644", 2)
		seg.rotation.z = -0.14
	var top := Vector3(0.75, 4.95, 0.0)
	for fi in 6:
		var fa: float = float(fi) * TAU / 6.0
		var leaf: MeshInstance3D = toys.part(tr, top + Vector3(cos(fa) * 1.4, -0.15, sin(fa) * 1.4), Vector3(2.4, 0.14, 0.78), "2ec4b6" if fi % 2 == 0 else "38b000", 1)
		leaf.rotation.y = -fa
		leaf.rotation.z = -0.35
	for ci in 3:
		var ca: float = float(ci) * TAU / 3.0
		toys.part(tr, top + Vector3(cos(ca) * 0.35, -0.42, sin(ca) * 0.35), Vector3(0.36, 0.36, 0.36), "6f4518", 1)


func _build_wooden_pier(pos: Vector3, rot_y: float) -> void:
	var pr := Node3D.new()
	pr.position = pos
	pr.rotation.y = rot_y
	add_child(pr)
	toys.part(pr, Vector3(0.0, 0.55, 0.0), Vector3(3.6, 0.28, 7.2), "b07d4f")
	for pi in 6:
		var pz: float = -2.8 + float(pi) * 1.12
		toys.part(pr, Vector3(0.0, 0.70, pz), Vector3(3.45, 0.06, 0.85), "c89666")
	for side in [-1, 1]:
		for pz in [-2.8, 0.0, 2.8]:
			toys.part(pr, Vector3(side * 1.65, 0.55, pz), Vector3(0.36, 1.8, 0.36), "7f5539", 2)
	# Classic blue island mailbox on the pier end!
	toys.part(pr, Vector3(1.1, 1.28, 2.4), Vector3(0.55, 0.92, 0.50), "1d4ed8")
	toys.part(pr, Vector3(1.1, 1.78, 2.4), Vector3(0.55, 0.32, 0.50), "1d4ed8", 2)


func _build_islands() -> void:
	island_centers.clear()

	# 1. MARINA HQ PIER (West-Center: 256, 0) — Rescue Boathouse + Tow Drop-Off Dock!
	var m_pos := Vector3(254.0, 0.0, 0.0)
	_add_solid_cyl(m_pos, 13.5)
	island_centers.append({"pos": m_pos, "r": 14.5, "name": "Marina HQ", "pier": MARINA_DROP})
	toys.part(self, m_pos + Vector3(0, 0.35, 0), Vector3(26.0, 0.8, 26.0), "f4d58d", 2)
	toys.part(self, m_pos + Vector3(0, 0.85, 0), Vector3(20.5, 0.8, 20.5), "67c96b", 2)
	# Red & White Harbor Boathouse
	toys.part(self, m_pos + Vector3(-2.0, 3.0, 0.0), Vector3(8.5, 4.2, 10.5), "e63946")
	toys.part(self, m_pos + Vector3(-2.0, 5.6, 0.0), Vector3(9.4, 2.4, 11.2), "fff7db", 4)
	toys.part(self, m_pos + Vector3(2.35, 2.4, 0.0), Vector3(0.25, 3.0, 4.8), "1e293b")
	toys.part(self, m_pos + Vector3(2.45, 3.8, 0.0), Vector3(0.35, 0.45, 5.2), "ffcf44")
	_build_wooden_pier(m_pos + Vector3(14.0, 0.0, 0.0), PI * 0.5)
	_build_palm_tree(m_pos + Vector3(-4.0, 1.1, -6.5), 0.4)
	_build_palm_tree(m_pos + Vector3(-3.5, 1.1, 6.8), 2.1)
	_island_sign(m_pos + Vector3(0.0, 9.8, 0.0), "MARINA HQ", "ffcf44")

	# 2. LIGHTHOUSE ROCK (North-East: 348, -48) — Towering Striped Lighthouse + Beam!
	var lh_pos := Vector3(348.0, 0.0, -48.0)
	_add_solid_cyl(lh_pos, 13.0)
	island_centers.append({"pos": lh_pos, "r": 14.0, "name": "Lighthouse Rock", "pier": Vector3(332.0, 0.0, -38.0)})
	toys.part(self, lh_pos + Vector3(0, 0.45, 0), Vector3(25.0, 1.1, 25.0), "94a3b8", 2)
	toys.part(self, lh_pos + Vector3(0, 1.35, 0), Vector3(19.0, 1.4, 19.0), "67c96b", 2)
	for i in 5:
		toys.part(self, lh_pos + Vector3(0, 2.8 + float(i) * 2.1, 0), Vector3(4.5 - float(i) * 0.36, 2.1, 4.5 - float(i) * 0.36), "ff424b" if i % 2 == 0 else "ffffff", 2)
	toys.part(self, lh_pos + Vector3(0, 12.6, 0), Vector3(4.0, 0.30, 4.0), "1e293b", 2)
	toys.part(self, lh_pos + Vector3(0, 13.5, 0), Vector3(2.9, 1.5, 2.9), "72e1ff", 2)
	toys.part(self, lh_pos + Vector3(0, 14.8, 0), Vector3(3.3, 1.4, 3.3), "e63946", 4)
	lighthouse_beam = Node3D.new()
	lighthouse_beam.position = lh_pos + Vector3(0, 13.6, 0)
	add_child(lighthouse_beam)
	var cone_mi := MeshInstance3D.new()
	var cone_m := CylinderMesh.new()
	cone_m.top_radius = 0.5
	cone_m.bottom_radius = 3.2
	cone_m.height = 18.0
	cone_m.radial_segments = 16
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.96, 0.65, 0.26)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cone_m.material = cone_mat
	cone_mi.mesh = cone_m
	cone_mi.rotation.x = PI * 0.5
	cone_mi.position = Vector3(0, 0, 9.2)
	lighthouse_beam.add_child(cone_mi)
	_build_wooden_pier(lh_pos + Vector3(-11.5, 0.0, 7.5), -PI * 0.35)
	_island_sign(lh_pos + Vector3(0.0, 17.5, 0.0), "LIGHTHOUSE ROCK", "72e1ff")

	# 3. PALM ATOLL (South-East: 346, 44) — Sandy Tropical Beach, Palms & Tiki Hut!
	var pa_pos := Vector3(346.0, 0.0, 44.0)
	_add_solid_cyl(pa_pos, 13.5)
	island_centers.append({"pos": pa_pos, "r": 14.5, "name": "Palm Atoll", "pier": Vector3(330.0, 0.0, 34.0)})
	toys.part(self, pa_pos + Vector3(0, 0.35, 0), Vector3(26.5, 0.85, 26.5), "f6d983", 2)
	toys.part(self, pa_pos + Vector3(0, 0.95, 0), Vector3(17.5, 1.0, 17.5), "58c964", 2)
	# Cozy Tropical Tiki Hut
	toys.part(self, pa_pos + Vector3(2.0, 2.6, 1.5), Vector3(5.2, 2.8, 5.2), "e09f3e")
	toys.part(self, pa_pos + Vector3(2.0, 4.9, 1.5), Vector3(7.4, 2.4, 7.4), "f4d35e", 4)
	_build_palm_tree(pa_pos + Vector3(-4.5, 1.1, -3.2), 0.2)
	_build_palm_tree(pa_pos + Vector3(5.2, 1.1, -4.5), 1.8)
	_build_palm_tree(pa_pos + Vector3(-3.8, 1.1, 5.2), 3.7)
	_build_palm_tree(pa_pos + Vector3(4.8, 1.1, 6.2), 5.0)
	_build_wooden_pier(pa_pos + Vector3(-11.8, 0.0, -7.2), -PI * 0.65)
	_island_sign(pa_pos + Vector3(0.0, 9.2, 0.0), "PALM ATOLL", "6df3c8")

	# 4. STARFISH COVE (North-West: 260, -50) — Rocky Green Cove + Giant Starfish!
	var sc_pos := Vector3(260.0, 0.0, -50.0)
	_add_solid_cyl(sc_pos, 11.5)
	island_centers.append({"pos": sc_pos, "r": 12.5, "name": "Starfish Cove", "pier": Vector3(272.0, 0.0, -39.0)})
	toys.part(self, sc_pos + Vector3(0, 0.35, 0), Vector3(22.5, 0.8, 22.5), "f4d58d", 2)
	toys.part(self, sc_pos + Vector3(0, 1.05, 0), Vector3(15.0, 1.2, 15.0), "4cc97a", 2)
	toys.part(self, sc_pos + Vector3(-2.0, 2.6, -2.0), Vector3(6.8, 2.4, 6.8), "7c8a99", 1)
	_build_palm_tree(sc_pos + Vector3(3.2, 1.2, -2.8), 1.2)
	_build_palm_tree(sc_pos + Vector3(-4.0, 1.2, 3.2), 4.1)
	# Playful giant coral starfish on the beach!
	for si in 5:
		var sa: float = float(si) * TAU / 5.0
		var arm: MeshInstance3D = toys.part(self, sc_pos + Vector3(4.5 + cos(sa) * 0.85, 0.82, 4.2 + sin(sa) * 0.85), Vector3(1.5, 0.25, 0.55), "ff66b2", 1)
		arm.rotation.y = -sa
	_build_wooden_pier(sc_pos + Vector3(9.5, 0.0, 8.2), PI * 0.28)
	_island_sign(sc_pos + Vector3(0.0, 8.6, 0.0), "STARFISH COVE", "ff9ebb")

	# 5. CORAL SANDBAR (South-West: 262, 50) — Sunny Fishing Shack & Beach Umbrella!
	var sb_pos := Vector3(262.0, 0.0, 50.0)
	_add_solid_cyl(sb_pos, 11.0)
	island_centers.append({"pos": sb_pos, "r": 12.0, "name": "Coral Sandbar", "pier": Vector3(274.0, 0.0, 39.0)})
	toys.part(self, sb_pos + Vector3(0, 0.32, 0), Vector3(21.5, 0.72, 21.5), "ffe6a7", 2)
	toys.part(self, sb_pos + Vector3(-2.5, 1.85, 1.5), Vector3(5.2, 2.7, 4.4), "27b3ff")
	toys.part(self, sb_pos + Vector3(-2.5, 3.65, 1.5), Vector3(5.8, 1.4, 5.0), "fff7db", 4)
	toys.part(self, sb_pos + Vector3(4.0, 1.9, -2.0), Vector3(0.22, 3.0, 0.22), "fff7db", 2)
	toys.part(self, sb_pos + Vector3(4.0, 3.35, -2.0), Vector3(4.2, 0.75, 4.2), "ff424b", 4)
	_build_palm_tree(sb_pos + Vector3(2.8, 0.7, 4.5), 2.5)
	_build_wooden_pier(sb_pos + Vector3(9.2, 0.0, -7.8), PI * 0.72)
	_island_sign(sb_pos + Vector3(0.0, 8.2, 0.0), "CORAL SANDBAR", "ffcf44")


func _build_channel_buoys() -> void:
	buoys.clear()
	var b_spots: Array = [
		Vector3(286, 0, -24), Vector3(316, 0, -24), Vector3(286, 0, 24), Vector3(316, 0, 24),
		Vector3(300, 0, -56), Vector3(300, 0, 56), Vector3(356, 0, 0), Vector3(332, 0, 0),
		Vector3(244, 0, -24), Vector3(244, 0, 24), Vector3(322, 0, -64), Vector3(322, 0, 64),
	]
	for i in b_spots.size():
		var bn := Node3D.new()
		var bp: Vector3 = b_spots[i]
		bn.position = bp
		add_child(bn)
		var col: String = "ff424b" if i % 3 == 0 else ("22c55e" if i % 3 == 1 else "ffcf44")
		toys.part(bn, Vector3(0, 0.32, 0), Vector3(1.5, 0.65, 1.5), col, 2)
		toys.part(bn, Vector3(0, 1.15, 0), Vector3(0.75, 1.25, 0.75), "fff7db", 2)
		toys.part(bn, Vector3(0, 1.95, 0), Vector3(0.45, 0.45, 0.45), "fff59a", 1)
		buoys.append([bn, bp, float(i) * 0.85])


func _build_dolphins() -> void:
	dolphins.clear()
	var d_spots: Array = [
		Vector3(304, 0, -34), Vector3(312, 0, 32), Vector3(334, 0, -6), Vector3(280, 0, 40)
	]
	for i in d_spots.size():
		var dl := Node3D.new()
		var dp: Vector3 = d_spots[i]
		dl.position = dp
		add_child(dl)
		var placed: Dictionary = ModelKit.place_animated(dl, "anim_dolphin.glb", Vector3.ZERO, 1.2, 0.0)
		var dap: AnimationPlayer = placed.get("anim", null)
		if dap != null:
			ModelKit.configure_loops(dap, ["swim"])
			var clip: String = ModelKit.pick_anim(dap, ["Swim"])
			if clip != "":
				dap.play(clip)
		else:
			toys.part(dl, Vector3.ZERO, Vector3(0.9, 0.8, 2.6), "4cc9f0", 1)
		dolphins.append([dl, dp, float(i) * 1.9, 0.0])


func _build_fx() -> void:
	# Soft White Foam Wake Trail behind the player's boat!
	wake_fx = CPUParticles3D.new()
	wake_fx.amount = 34
	wake_fx.lifetime = 0.85
	wake_fx.local_coords = false
	wake_fx.emitting = false
	var wm := SphereMesh.new()
	wm.radius = 0.42
	wm.height = 0.24
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.92, 0.98, 1.0, 0.78)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.material = wmat
	wake_fx.mesh = wm
	wake_fx.direction = Vector3(0, 0.35, -1)
	wake_fx.spread = 32.0
	wake_fx.initial_velocity_min = 1.2
	wake_fx.initial_velocity_max = 2.6
	wake_fx.gravity = Vector3(0, -1.8, 0)
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 0.45))
	wc.add_point(Vector2(0.45, 1.15))
	wc.add_point(Vector2(1.0, 0.0))
	wake_fx.scale_amount_curve = wc
	add_child(wake_fx)

	# High-pressure Water Cannon Spray Ribbon!
	spray_fx = CPUParticles3D.new()
	spray_fx.amount = 42
	spray_fx.lifetime = 0.75
	spray_fx.local_coords = false
	spray_fx.emitting = false
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.28
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.58, 0.92, 1.0, 0.90)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	spray_fx.mesh = sm
	spray_fx.direction = Vector3(0, 0.45, 1)
	spray_fx.spread = 11.0
	spray_fx.initial_velocity_min = 12.0
	spray_fx.initial_velocity_max = 16.0
	spray_fx.gravity = Vector3(0, -12.0, 0)
	add_child(spray_fx)


func activate(boat_type: String) -> void:
	visible = true
	mission_cooldown = 0.0
	boat_action_t = 0.0
	spray_hold_t = 0.0
	if wake_fx:
		wake_fx.emitting = false
	if spray_fx:
		spray_fx.emitting = false
	_spawn_mission_for_boat(boat_type, true, 4.8)


func deactivate() -> void:
	visible = false
	_clear_mission_props()
	if wake_fx:
		wake_fx.emitting = false
	if spray_fx:
		spray_fx.emitting = false
	if harbor_beacon:
		harbor_beacon.visible = false


func _clear_mission_props() -> void:
	mission_active = false
	quest.clear()
	fire_flames.clear()
	ring_targets.clear()
	tow_boat_node = null
	tow_hooked = false
	tow_rope_mesh = null
	slalom_gates.clear()
	flying_props.clear()
	if is_instance_valid(mission_root):
		for ch in mission_root.get_children():
			ch.queue_free()


func _pick_water_spot(min_dist: float = 22.0) -> Vector3:
	var candidates: Array = [
		Vector3(304.0, 0.0, -28.0), Vector3(316.0, 0.0, 24.0), Vector3(336.0, 0.0, -4.0),
		Vector3(294.0, 0.0, 44.0), Vector3(292.0, 0.0, -44.0), Vector3(326.0, 0.0, -20.0),
		Vector3(322.0, 0.0, 14.0), Vector3(286.0, 0.0, -18.0), Vector3(284.0, 0.0, 22.0),
	]
	var cp: Vector3 = car.position if is_instance_valid(car) else SPAWN_POS
	var good: Array = []
	for p in candidates:
		if p.distance_to(cp) >= min_dist:
			good.append(p)
	if good.is_empty():
		return candidates[randi() % candidates.size()]
	return good[randi() % good.size()]


func _spawn_mission_for_boat(boat_type: String, prefer_specialty: bool = false, say_delay: float = 0.3) -> void:
	_clear_mission_props()
	var info: Dictionary = GameManager.get_vehicle_info(boat_type)
	var spec: String = str(info.get("job", "fire"))
	if spec == "patrol":
		spec = "slalom"
	if prefer_specialty and spec in ORDER:
		mission_type = spec
	else:
		mission_index = (mission_index + 1) % ORDER.size()
		mission_type = ORDER[mission_index]
	mission_progress = 0.0
	mission_active = true
	harbor_beacon.visible = true
	var about: Dictionary = QuestKit.info("bay", mission_type)
	mission_label = str(about["label"])
	if mission_type in ["cleanup", "treasure", "dolphins"]:
		quest.start(_quest_def(mission_type))
		quest.announce(str(about["say"]), say_delay)
		_sync_quest()
		return
	quest.announce(str(about["say"]), say_delay)

	if mission_type == "fire":
		mission_pos = _pick_water_spot(20.0)
		var barge := Node3D.new()
		barge.position = mission_pos
		mission_root.add_child(barge)
		toys.part(barge, Vector3(0, 0.32, 0), Vector3(4.2, 0.72, 6.2), "8d5524")
		toys.part(barge, Vector3(0, 0.78, 0), Vector3(3.6, 0.22, 5.4), "b07d4f")
		toys.part(barge, Vector3(0, 1.35, -1.2), Vector3(2.2, 1.1, 2.2), "e63946")
		for fi in 5:
			var fa: float = float(fi) * TAU / 5.0
			var fl: MeshInstance3D = toys.part(barge, Vector3(cos(fa) * 0.9, 1.85 + float(fi % 2) * 0.4, 0.6 + sin(fa) * 0.9), Vector3(1.15, 2.2, 1.15), "ff5924" if fi % 2 == 0 else "ffd440", 1)
			fire_flames.append(fl)
		harbor_beacon.position = mission_pos

	elif mission_type == "ring":
		var base_p: Vector3 = _pick_water_spot(22.0)
		var offsets: Array = [Vector3(-9.0, 0, -6.0), Vector3(9.5, 0, -2.0), Vector3(0.0, 0, 10.0)]
		for i in 3:
			var rp: Vector3 = (base_p + offsets[i]).clamp(BOUNDS_MIN + Vector3(14, 0, 14), BOUNDS_MAX - Vector3(14, 0, 14))
			var dn := Node3D.new()
			dn.position = rp
			mission_root.add_child(dn)
			# Adorable giant floating rubber ducky waiting for a life ring!
			toys.part(dn, Vector3(0, 0.45, 0), Vector3(1.45, 0.95, 1.85), "ffd440", 1)
			toys.part(dn, Vector3(0, 1.15, 0.55), Vector3(0.95, 0.92, 0.95), "ffd440", 1)
			toys.part(dn, Vector3(0, 1.10, 1.05), Vector3(0.46, 0.24, 0.50), "ff6b2b", 1)
			for side in [-1, 1]:
				toys.part(dn, Vector3(side * 0.24, 1.32, 0.92), Vector3(0.14, 0.14, 0.14), "1e293b", 1)
			ring_targets.append({"node": dn, "pos": rp, "saved": false})
		mission_pos = ring_targets[0]["pos"]
		harbor_beacon.position = mission_pos

	elif mission_type == "tow":
		mission_pos = _pick_water_spot(24.0)
		tow_hooked = false
		tow_boat_node = Node3D.new()
		tow_boat_node.position = mission_pos
		mission_root.add_child(tow_boat_node)
		toys.part(tow_boat_node, Vector3(0, 0.35, 0), Vector3(2.2, 0.85, 4.8), "ff424b", 1)
		toys.part(tow_boat_node, Vector3(0, 0.72, 0), Vector3(1.85, 0.16, 4.1), "d4a373")
		toys.part(tow_boat_node, Vector3(0, 2.75, 0.1), Vector3(0.16, 4.4, 0.16), "fff7db", 2)
		toys.part(tow_boat_node, Vector3(0.14, 2.8, -0.65), Vector3(0.12, 2.7, 1.9), "ffffff")
		toys.part(tow_boat_node, Vector3(-0.10, 2.4, 1.05), Vector3(0.10, 2.0, 1.2), "ffcf44")
		tow_rope_mesh = toys.part(mission_root, Vector3.ZERO, Vector3(0.16, 1.0, 0.16), "ffcf44", 2)
		tow_rope_mesh.visible = false
		harbor_beacon.position = mission_pos

	elif mission_type == "mail":
		var mail_islands: Array = [island_centers[1], island_centers[2], island_centers[3], island_centers[4]]
		var chosen: Dictionary = mail_islands[randi() % mail_islands.size()]
		mission_pos = chosen["pier"]
		mission_label = "Deliver Mail to " + str(chosen["name"]) + "!"
		var post := Node3D.new()
		post.position = mission_pos
		mission_root.add_child(post)
		toys.part(post, Vector3(0, 1.2, 0), Vector3(1.2, 1.6, 1.0), "1d4ed8")
		toys.part(post, Vector3(0, 2.1, 0), Vector3(1.2, 0.6, 1.0), "1d4ed8", 2)
		toys.part(post, Vector3(0, 2.85, 0), Vector3(0.95, 0.65, 0.16), "fff7db")
		harbor_beacon.position = mission_pos

	else: # slalom
		var ring_pts: Array = [
			Vector3(294.0, 0.0, -24.0), Vector3(320.0, 0.0, -18.0),
			Vector3(322.0, 0.0, 18.0), Vector3(292.0, 0.0, 22.0)
		]
		for i in 4:
			var gp: Vector3 = ring_pts[i]
			var gn := Node3D.new()
			gn.position = gp
			gn.rotation.y = float(i) * 0.7
			mission_root.add_child(gn)
			# Twin bright buoys + shimmering golden arch gate!
			for side in [-1, 1]:
				toys.part(gn, Vector3(side * 3.4, 0.65, 0), Vector3(1.1, 1.3, 1.1), "ff424b" if i % 2 == 0 else "27b3ff", 2)
				toys.part(gn, Vector3(side * 3.4, 2.4, 0), Vector3(0.32, 3.2, 0.32), "ffcf44", 2)
			toys.part(gn, Vector3(0, 4.0, 0), Vector3(7.1, 0.45, 0.45), "6df3c8")
			slalom_gates.append({"node": gn, "pos": gp, "passed": false})
		mission_pos = slalom_gates[0]["pos"]
		harbor_beacon.position = mission_pos


func _quest_def(id: String) -> Dictionary:
	match id:
		"cleanup":
			return {
				"kind": "collect", "reach": 5.2,
				"spots": [Vector3(296, 0, -30), Vector3(318, 0, -10), Vector3(306, 0, 18), Vector3(290, 0, -8), Vector3(324, 0, 26)],
				"build": func(nd, i):
					var col: String = ["22c55e", "ff66b2", "ffcf44", "38bdf8", "ff832a"][i]
					var tilt := Node3D.new()
					tilt.rotation.z = 0.9
					tilt.position.y = 0.7
					nd.add_child(tilt)
					toys.part(tilt, Vector3.ZERO, Vector3(1.3, 2.0, 1.3), col, 2)
					toys.part(tilt, Vector3(0, 1.3, 0), Vector3(0.6, 0.8, 0.6), col, 2)
					toys.part(tilt, Vector3(0, 1.75, 0), Vector3(0.7, 0.25, 0.7), "ffffff", 2),
			}
		"treasure":
			return {
				"kind": "collect", "ordered": true, "reach": 5.4,
				"spots": [Vector3(300, 0, -48), Vector3(334, 0, 8), Vector3(310, 0, 30), Vector3(292, 0, 44)],
				"build": func(nd, i):
					if i == 3:
						toys.part(nd, Vector3(0, 0.8, 0), Vector3(2.8, 1.5, 1.9), "9c6644")
						toys.part(nd, Vector3(0, 1.75, -0.7), Vector3(2.9, 0.5, 1.9), "7f5539").rotation.x = -0.7
						for gi in 5:
							toys.part(nd, Vector3(-0.9 + float(gi) * 0.45, 1.7, 0.1), Vector3(0.6, 0.6, 0.6), "ffd440", 1)
						return
					toys.part(nd, Vector3(0, 0.3, 0), Vector3(3.2, 0.5, 3.2), "f4d58d", 2)
					for r in [-1, 1]:
						toys.part(nd, Vector3(0, 0.65, 0), Vector3(0.6, 0.2, 2.8), "ff424b").rotation.y = float(r) * PI * 0.25,
			}
		_: # dolphins
			return {
				"kind": "poke",
				"spots": dolphins.map(func(dl): return Vector3(dl[0].position.x, 0, dl[0].position.z)),
				"build": func(nd, _i): quest.badge(nd, "🐟", 3.4),
				"on_done": func(i): dolphins[i][3] = 3.0,
			}


## Jump straight to one game (from the sticker book)
func play_now(id: String) -> void:
	mission_index = maxi(0, ORDER.find(id)) - 1
	_spawn_mission_for_boat(car.vehicle_type, false, 4.8)


## [picture, done, total] for the picture banner
func mission_info() -> Array:
	var pic: String = str(QuestKit.info("bay", mission_type)["icon"])
	if quest.active:
		return [pic, quest.lit_count(), quest.total()]
	if mission_type == "ring":
		return [pic, ring_targets.filter(func(rt): return bool(rt["saved"])).size(), ring_targets.size()]
	if mission_type == "slalom":
		return [pic, slalom_gates.filter(func(sg): return bool(sg["passed"])).size(), slalom_gates.size()]
	if mission_type == "fire":
		return [pic, floori(mission_progress * 3.0), 3]
	return [pic, 0, 1]


func _sync_quest() -> void:
	mission_pos = quest.target
	harbor_beacon.position = mission_pos


func is_action_ready() -> bool:
	if not visible or not mission_active or not is_instance_valid(car):
		return false
	if quest.active:
		return quest.near_poke()
	var cp: Vector3 = car.position
	if mission_type == "fire":
		return cp.distance_to(mission_pos) < 11.5
	if mission_type == "ring":
		for rt in ring_targets:
			if not bool(rt["saved"]) and cp.distance_to(rt["pos"]) < 9.5:
				return true
		return false
	if mission_type == "tow":
		return (not tow_hooked) and is_instance_valid(tow_boat_node) and cp.distance_to(tow_boat_node.position) < 9.5
	if mission_type == "mail":
		return cp.distance_to(mission_pos) < 10.5
	return false


func get_action_meta() -> Dictionary:
	if not mission_active:
		return {"icon": "🌊", "label": "Splash!", "col": "6df3c8"}
	match mission_type:
		"fire":
			return {"icon": "💧", "label": "SPRAY!", "col": "72e1ff"}
		"ring":
			return {"icon": "🛟", "label": "TOSS RING!", "col": "ff9f43"}
		"tow":
			return {"icon": "⛵", "label": "HOOK TOW!", "col": "ffcf44"}
		"dolphins":
			return {"icon": "🐟", "label": "FEED!", "col": "ffcf44"}
		"mail":
			return {"icon": "📦", "label": "DROP MAIL!", "col": "85cfff"}
		_:
			return {"icon": "🌊", "label": "SPLASH!", "col": "6df3c8"}


func trigger_boat_action() -> void:
	if not visible or not is_instance_valid(car):
		return
	GameManager.haptic(26)
	car.pulse_squash(-3.6)
	boat_action_t = 1.0

	if not mission_active:
		car.sound("18_magic_sparkle.wav")
		return

	if quest.poke():
		return
	var cp: Vector3 = car.position
	if mission_type == "fire" and cp.distance_to(mission_pos) < 12.0:
		spray_hold_t = 0.85
		mission_progress = minf(1.0, mission_progress + 0.36)
		car.sound("15_slide_whistle_up.wav")
		if game and game.toybox:
			game.toybox.spawn_splash(mission_pos + Vector3(0, 1.6, 0), "72e1ff", 8)
		if mission_progress >= 0.99:
			_complete_mission()
		return

	if mission_type == "ring":
		var saved_now: int = 0
		var total_saved: int = 0
		for rt in ring_targets:
			if not bool(rt["saved"]) and cp.distance_to(rt["pos"]) < 10.5 and saved_now == 0:
				rt["saved"] = true
				saved_now += 1
				var rn := Node3D.new()
				toys.part(rn, Vector3.ZERO, Vector3(1.1, 0.25, 1.1), "ff6b2b", 2)
				mission_root.add_child(rn)
				flying_props.append({"node": rn, "start": cp + Vector3(0, 1.4, 0), "end": rt["pos"] + Vector3(0, 0.6, 0), "t": 0.0})
				rt["node"].visible = false
				car.sound("08_boing_spring.wav")
				if game and game.toybox:
					game.toybox.spawn_splash(rt["pos"] + Vector3(0, 0.8, 0), "ffcf44", 7)
			if bool(rt["saved"]):
				total_saved += 1
		if total_saved >= 3:
			_complete_mission()
		else:
			for rt in ring_targets:
				if not bool(rt["saved"]):
					mission_pos = rt["pos"]
					harbor_beacon.position = mission_pos
					break
		return

	if mission_type == "tow" and not tow_hooked and is_instance_valid(tow_boat_node) and cp.distance_to(tow_boat_node.position) < 10.5:
		tow_hooked = true
		mission_pos = MARINA_DROP
		harbor_beacon.position = MARINA_DROP
		mission_label = "Tow Sailboat into Marina HQ!"
		car.sound("20_trumpet_charge.wav")
		return

	if mission_type == "mail" and cp.distance_to(mission_pos) < 11.5:
		car.anim_state["mail"] = 1.0
		var parcel := Node3D.new()
		toys.part(parcel, Vector3.ZERO, Vector3(0.75, 0.60, 0.75), "d4a373")
		toys.part(parcel, Vector3.ZERO, Vector3(0.78, 0.14, 0.78), "e63946")
		mission_root.add_child(parcel)
		flying_props.append({"node": parcel, "start": cp + Vector3(0, 1.5, 0), "end": mission_pos + Vector3(0, 1.4, 0), "t": 0.0})
		car.sound("18_magic_sparkle.wav")
		_complete_mission()
		return

	# Fun splash boost when pressed in open water!
	spray_hold_t = 0.55
	car.sound("08_boing_spring.wav")


func _complete_mission() -> void:
	mission_active = false
	mission_cooldown = 2.6
	harbor_rescues += 1
	harbor_beacon.visible = false
	quest.clear()
	tow_hooked = false
	if is_instance_valid(tow_rope_mesh):
		tow_rope_mesh.visible = false
	if is_instance_valid(tow_boat_node):
		tow_boat_node.visible = false
	for fl in fire_flames:
		if is_instance_valid(fl):
			fl.visible = false
	for rt in ring_targets:
		if is_instance_valid(rt["node"]):
			rt["node"].visible = false
	for sg in slalom_gates:
		if is_instance_valid(sg["node"]):
			sg["node"].visible = false
	GameManager.total_stars += 1
	if GameManager.turn_taking:
		GameManager.team_rescues += 1
	GameManager.save_profile()
	GameManager.haptic(40)
	if game and game.toybox:
		game.toybox.spawn_confetti_3d(car.position + Vector3(0, 2.4, 0))
	car.sound("07_party_kazoo.wav" if harbor_rescues % 3 == 0 else "20_trumpet_charge.wav")
	game.finish_minigame("bay", mission_type)


func on_horn_honked(origin: Vector3) -> void:
	if not visible:
		return
	quest.poke()
	if car.vehicle_type == "mail_ferry":
		car.anim_state["mail"] = 1.0
	var excited_any: bool = false
	for dl in dolphins:
		if origin.distance_to(dl[0].position) < 28.0:
			dl[3] = 2.6
			excited_any = true
	if excited_any and horn_cd <= 0.0:
		horn_cd = 1.5
		car.sound("15_slide_whistle_up.wav")
		GameManager.haptic(20)


func activate_scenery_only() -> void:
	visible = true
	mission_active = false
	mission_cooldown = 999.0
	_clear_mission_props()
	if is_instance_valid(harbor_beacon):
		harbor_beacon.visible = false
	if is_instance_valid(spray_fx):
		spray_fx.emitting = false


func tick_scenery(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	if is_instance_valid(lighthouse_beam):
		lighthouse_beam.rotation.y += dt * 1.35
	for b in buoys:
		b[0].position.y = sin(clock * 2.4 + float(b[2])) * 0.24
		b[0].rotation.z = sin(clock * 1.9 + float(b[2])) * 0.14
	for dl in dolphins:
		dl[3] = maxf(0.0, float(dl[3]) - dt)
		var boost: float = 1.65 if float(dl[3]) > 0.0 else 1.0
		var arc: float = sin(clock * (3.8 if boost > 1.0 else 2.2) + float(dl[2]))
		dl[0].position.y = maxf(-0.35, arc * 2.5 * boost)
		dl[0].rotation.x = -cos(clock * 2.2 + float(dl[2])) * 0.55
		dl[0].rotation.z = float(dl[3]) * TAU if float(dl[3]) > 0.0 else 0.0
	if is_instance_valid(wake_fx):
		wake_fx.position = car.position - car.transform.basis.z * 2.2 + Vector3(0, 0.22, 0)
		wake_fx.emitting = car.velocity.length() > 1.2 and not car.flight
		wake_fx.direction = -car.transform.basis.z + Vector3(0, 0.25, 0)


func tick(dt: float, clock: float) -> void:
	if not visible or not is_instance_valid(car):
		return
	quest.tick_voice(dt)
	wait_t = wait_t + dt if (is_action_ready() and car.velocity.length() < 2.5) else 0.0
	if wait_t > 2.6:
		wait_t = 1.4
		trigger_boat_action()
	horn_cd = maxf(0.0, horn_cd - dt)
	boat_action_t = maxf(0.0, boat_action_t - dt * 1.3)
	spray_hold_t = maxf(0.0, spray_hold_t - dt)
	if float(car.anim_state.get("mail", 0.0)) > 0.0:
		car.anim_state["mail"] = maxf(0.0, float(car.anim_state["mail"]) - dt * 1.1)
	car.anim_state["spray"] = spray_hold_t > 0.0
	car.anim_state["towing"] = tow_hooked

	# Rotate Harbor Lighthouse Beam!
	if is_instance_valid(lighthouse_beam):
		lighthouse_beam.rotation.y += dt * 1.35

	# Bob channel buoys & leap dolphins
	for b in buoys:
		b[0].position.y = sin(clock * 2.4 + float(b[2])) * 0.24
		b[0].rotation.z = sin(clock * 1.9 + float(b[2])) * 0.14
	for dl in dolphins:
		dl[3] = maxf(0.0, float(dl[3]) - dt)
		var boost: float = 1.65 if float(dl[3]) > 0.0 else 1.0
		var arc: float = sin(clock * (3.8 if boost > 1.0 else 2.2) + float(dl[2]))
		dl[0].position.y = maxf(-0.35, arc * 2.5 * boost)
		dl[0].rotation.x = -cos(clock * 2.2 + float(dl[2])) * 0.55
		dl[0].rotation.z = float(dl[3]) * TAU if float(dl[3]) > 0.0 else 0.0

	# Live Foam Boat Wake & Water Cannon Spray FX!
	var spd: float = car.velocity.length()
	var stern_p: Vector3 = car.position - car.transform.basis.z * 2.2 + Vector3(0, 0.22, 0)
	if is_instance_valid(wake_fx):
		wake_fx.position = stern_p
		wake_fx.emitting = spd > 1.2
		wake_fx.direction = -car.transform.basis.z + Vector3(0, 0.25, 0)
	if is_instance_valid(spray_fx):
		var bow_p: Vector3 = car.position + car.transform.basis.z * 1.6 + Vector3(0, 1.85, 0)
		spray_fx.position = bow_p
		var aim_dir: Vector3 = (mission_pos - bow_p).normalized() if (mission_active and mission_type == "fire") else car.transform.basis.z
		spray_fx.direction = (aim_dir + Vector3(0, 0.45, 0)).normalized()
		spray_fx.emitting = spray_hold_t > 0.0

	# Pulse Harbor Target Beacon
	if is_instance_valid(harbor_beacon) and harbor_beacon.visible:
		var ps: float = 1.0 + sin(clock * 5.0) * 0.10
		harbor_beacon.scale = Vector3(ps, 1.0, ps)

	# Animate Flying Rescue Rings & Mail Parcels
	for i in range(flying_props.size() - 1, -1, -1):
		var fp: Dictionary = flying_props[i]
		fp["t"] = float(fp["t"]) + dt * 2.2
		var t: float = clampf(float(fp["t"]), 0.0, 1.0)
		var nd: Node3D = fp["node"]
		if is_instance_valid(nd):
			var p_lerp: Vector3 = Vector3(fp["start"]).lerp(Vector3(fp["end"]), t)
			p_lerp.y += sin(t * PI) * 3.8
			nd.position = p_lerp
			nd.rotation.y += dt * 9.0
		if t >= 1.0:
			if is_instance_valid(nd):
				nd.queue_free()
			flying_props.remove_at(i)

	# Update Active Water Mini-Game Logic!
	if not mission_active:
		mission_cooldown -= dt
		if mission_cooldown <= 0.0:
			_spawn_mission_for_boat(car.vehicle_type, false)
		return

	if quest.active:
		if quest.tick(dt, clock):
			_complete_mission()
		else:
			_sync_quest()
		return
	var cp: Vector3 = car.position
	if mission_type == "fire":
		var rem: float = maxf(0.15, 1.0 - mission_progress)
		for fi in fire_flames.size():
			var fl: MeshInstance3D = fire_flames[fi]
			if is_instance_valid(fl):
				var flick: float = 0.85 + sin(clock * 9.5 + float(fi) * 1.4) * 0.22
				fl.scale = Vector3(1.15 * rem, 2.2 * rem * flick, 1.15 * rem)
		if spray_hold_t > 0.0 and cp.distance_to(mission_pos) < 12.5:
			mission_progress = minf(1.0, mission_progress + dt * 0.42)
			if mission_progress >= 0.99:
				_complete_mission()

	elif mission_type == "ring":
		for rt in ring_targets:
			if not bool(rt["saved"]) and is_instance_valid(rt["node"]):
				rt["node"].position.y = sin(clock * 3.0 + float(rt["pos"].x)) * 0.25
				rt["node"].rotation.y += dt * 1.4

	elif mission_type == "tow" and is_instance_valid(tow_boat_node):
		tow_boat_node.position.y = sin(clock * 2.2) * 0.22
		if tow_hooked:
			var desired_p: Vector3 = cp - car.transform.basis.z * 7.2
			desired_p.y = 0.0
			var diff: Vector3 = desired_p - tow_boat_node.position
			diff.y = 0.0
			if diff.length() > 0.25:
				tow_boat_node.position += diff * minf(1.0, dt * 3.8)
				tow_boat_node.rotation.y = lerp_angle(tow_boat_node.rotation.y, atan2(diff.x, diff.z), minf(1.0, dt * 5.0))
			if is_instance_valid(tow_rope_mesh):
				var a: Vector3 = cp - car.transform.basis.z * 2.0 + Vector3(0, 1.1, 0)
				var b: Vector3 = tow_boat_node.position + Vector3(0, 0.9, 0)
				var rv: Vector3 = b - a
				var rlen: float = maxf(0.2, rv.length())
				tow_rope_mesh.visible = true
				tow_rope_mesh.position = (a + b) * 0.5
				tow_rope_mesh.scale = Vector3(0.16, rlen, 0.16)
				tow_rope_mesh.quaternion = Quaternion(Vector3.UP, rv.normalized())
			if tow_boat_node.position.distance_to(MARINA_DROP) < 8.5 or cp.distance_to(MARINA_DROP) < 7.5:
				tow_hooked = false
				_complete_mission()

	elif mission_type == "slalom":
		var passed_cnt: int = 0
		for sg in slalom_gates:
			if not bool(sg["passed"]) and cp.distance_to(sg["pos"]) < 6.0:
				sg["passed"] = true
				sg["node"].visible = false
				car.sound("18_magic_sparkle.wav")
				GameManager.haptic(22)
				if game and game.toybox:
					game.toybox.spawn_splash(sg["pos"] + Vector3(0, 1.2, 0), "6df3c8", 8)
				for dl in dolphins:
					dl[3] = 2.0
			if bool(sg["passed"]):
				passed_cnt += 1
		if passed_cnt >= 4:
			_complete_mission()
		else:
			for sg in slalom_gates:
				if not bool(sg["passed"]):
					mission_pos = sg["pos"]
					harbor_beacon.position = mission_pos
					break
