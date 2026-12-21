extends Node3D

## Siren City — The 9-Neighborhood Living World (MultiMesh-Batched & Upgraded Architecture)
## 3x3 world (-135..+135) with 8 colorful neighborhoods surrounding Downtown,
## MultiMesh-batched static geometry, distance-culled animations, wildlife reactions,
## secret golden collectibles, and multi-step neighborhood rescue chains.

const ModelKit = preload("res://scripts/ModelKit.gd")
var toys = preload("res://scripts/Toys.gd").new()
const SUB_MODELS: Array = ["sub_a.glb", "sub_b.glb", "sub_c.glb", "sub_d.glb", "sub_e.glb", "sub_f.glb"]
var game = null
var car = null
var _batches: Dictionary = {}

# 9 Neighborhood definitions (3x3 grid, each cell 90x90)
const ZONES := [
	{"id": "airport",    "name": "SKYPORT AIRPORT",  "cx": -90, "cz": -90, "ground": "697a8c", "map_col": "7d93ab", "icon": "✈"},
	{"id": "forest",     "name": "PINEWOOD FOREST",  "cx":   0, "cz": -90, "ground": "3f9e59", "map_col": "2f8548", "icon": "🌲"},
	{"id": "quarry",     "name": "SUNSTONE QUARRY",  "cx":  90, "cz": -90, "ground": "c98a55", "map_col": "c98a55", "icon": "🪨"},
	{"id": "suburbs",    "name": "SUNNY SUBURBS",    "cx": -90, "cz":   0, "ground": "86d978", "map_col": "7cd16f", "icon": "🏡"},
	{"id": "downtown",   "name": "RESCUE DOWNTOWN",  "cx":   0, "cz":   0, "ground": "79cf82", "map_col": "5ea870", "icon": "🚨"},
	{"id": "beach",      "name": "TURQUOISE BEACH",  "cx":  90, "cz":   0, "ground": "f5d782", "map_col": "45c4e0", "icon": "🏖"},
	{"id": "mountains",  "name": "ALPINE MOUNTAINS", "cx": -90, "cz":  90, "ground": "d6e6f2", "map_col": "c3d9eb", "icon": "❄"},
	{"id": "farm",       "name": "MEADOW FARM",      "cx":   0, "cz":  90, "ground": "a8cf5b", "map_col": "9dc44d", "icon": "🚜"},
	{"id": "amusement",  "name": "FUNFAIR PARK",     "cx":  90, "cz":  90, "ground": "ffcf70", "map_col": "ff85a2", "icon": "🎈"},
]

# Animated set-pieces
var airplane: Node3D = null
var radar_dish: Node3D = null
var lighthouse_beam: Node3D = null
var ferris_wheel: Node3D = null
var carousel: Node3D = null
var cable_car: Node3D = null
var farm_windmill: Node3D = null
var campfire_smoke: CPUParticles3D = null
var boats: Array = []          # [Node3D, base_pos, phase]
var dolphins: Array = []       # [Node3D, base_pos, phase, excited]
var animals: Array = []        # {"node": Node3D, "home": Vector3, "angle": float, "speed": float, "radius": float, ...}

# Secret Golden Collectibles (1 hidden in each of the 9 neighborhoods!)
var collectibles: Array = []   # {"node": Node3D, "pos": Vector3, "found": bool, "zone": String}
var secrets_found: int = 0

# Optional Emergent Multi-Step Rescue Chains
var fallen_tree_node: Node3D = null
var fallen_tree_pos: Vector3 = Vector3(0, 0, -56)
var chain_stage: int = 0
var chain_car_node: Node3D = null
var chain_cooldown: float = 0.0
var extra_chains: Array = []

# Neighborhood Welcome Banners (2-minute per-zone cooldown!) & Gentle Zone Ambience
const ZONE_BANNER_COOLDOWN: float = 120.0
var current_zone_id: String = "downtown"
var zone_clock: float = 0.0
var zone_visit_times: Dictionary = {}
var banner_text: String = ""
var banner_icon: String = ""
var banner_color: String = "ffcf44"
var banner_timer: float = 0.0
var animal_sfx_cd: float = 0.0
var ambience_player: AudioStreamPlayer = null
var ambience_streams: Dictionary = {}
var current_ambience: String = ""

# Dynamic Day/Night Cycle
var auto_cycle: bool = false
var time_of_day: float = 0.25


func _wz_part(pos: Vector3, size: Vector3, c: String, kind: int = 0) -> void:
	if not _batches.has(kind):
		_batches[kind] = []
	_batches[kind].append([Transform3D(Basis.from_scale(size), pos), Color(c)])


func _wz_part_rot(pos: Vector3, size: Vector3, rot_y: float, c: String, kind: int = 0) -> void:
	if not _batches.has(kind):
		_batches[kind] = []
	_batches[kind].append([Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(size), pos), Color(c)])


func _wz_flush_batches() -> void:
	for kind in _batches:
		var list: Array = _batches[kind]
		var node := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var mesh: Mesh = game.district.make_batch_mesh(int(kind))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		mat.roughness = 0.65
		mat.rim_enabled = true
		mat.rim = 0.22
		mat.rim_tint = 0.4
		if mesh is PrimitiveMesh:
			mesh.material = mat
		elif mesh is ArrayMesh and mesh.get_surface_count() > 0:
			mesh.surface_set_material(0, mat)
		mm.mesh = mesh
		mm.instance_count = list.size()
		for j in mm.instance_count:
			mm.set_instance_transform(j, list[j][0])
			mm.set_instance_color(j, list[j][1])
		node.multimesh = mm
		add_child(node)
	_batches.clear()


func setup(g, vehicle) -> void:
	game = g
	car = vehicle
	_build_highways()
	_build_all_neighborhoods()
	_wz_flush_batches()
	_build_collectibles()
	_build_emergent_chain()
	_setup_ambience()


func get_zone_at(pos: Vector3) -> Dictionary:
	var gx := -90 if pos.x < -45 else (90 if pos.x > 45 else 0)
	var gz := -90 if pos.z < -45 else (90 if pos.z > 45 else 0)
	for z in ZONES:
		if z.cx == gx and z.cz == gz:
			return z
	return ZONES[4]


func _build_highways() -> void:
	for x in [-90, 0, 90]:
		_wz_part(Vector3(x, 0.02, 0), Vector3(8.5, 0.05, 264), "4c6078")
		for z in range(-128, 129, 8):
			if abs(z) < 42 and x == 0: continue
			_wz_part(Vector3(x, 0.055, z), Vector3(0.28, 0.02, 3.4), "ffcf44")
	for z in [-90, 0, 90]:
		_wz_part(Vector3(0, 0.025, z), Vector3(264, 0.05, 8.5), "4c6078")
		for x in range(-128, 129, 8):
			if abs(x) < 42 and z == 0: continue
			_wz_part(Vector3(x, 0.06, z), Vector3(3.4, 0.02, 0.28), "ffcf44")


func _build_all_neighborhoods() -> void:
	for z in ZONES:
		if z.id == "downtown":
			continue
		_wz_part(Vector3(z.cx, -0.22, z.cz), Vector3(90, 0.36, 90), z.ground)

	_build_airport(Vector3(-90, 0, -90))
	_build_forest(Vector3(0, 0, -90))
	_build_quarry(Vector3(90, 0, -90))
	_build_suburbs(Vector3(-90, 0, 0))
	_build_beach(Vector3(90, 0, 0))
	_build_mountains(Vector3(-90, 0, 90))
	_build_farm(Vector3(0, 0, 90))
	_build_amusement(Vector3(90, 0, 90))


func _zone_sign(pos: Vector3, text: String, col: String = "ffcf44") -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 72
	lbl.outline_size = 18
	lbl.outline_modulate = Color("123557")
	lbl.modulate = Color(col)
	lbl.pixel_size = 0.032
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	add_child(lbl)


# 1. AIRPORT (-90, -90) — Modern glass terminal & multi-tier control tower
func _build_airport(c: Vector3) -> void:
	_wz_part(c + Vector3(0, 0.04, -14), Vector3(72, 0.06, 12), "2c3847")
	for i in range(-30, 31, 8):
		_wz_part(c + Vector3(i, 0.08, -14), Vector3(4.2, 0.02, 0.6), "ffffff")
		_wz_part(c + Vector3(i, 0.3, -20.5), Vector3(0.4, 0.5, 0.4), "38bbec", 1)
		_wz_part(c + Vector3(i, 0.3, -7.5), Vector3(0.4, 0.5, 0.4), "ffcf44", 1)
	# Sculpted Kenney Airport Terminal (ind_terminal.glb)
	var term := c + Vector3(-16, 0, 16)
	game.district.solid_building(term + Vector3(0, 2.5, 0), Vector3(22, 5.0, 10), 1.0)
	_wz_part(term + Vector3(0, 0.05, 0), Vector3(23.0, 0.06, 11.0), "4d5e70")
	if ModelKit.place(self, "ind_terminal.glb", term, Vector3(21.6, 9.0, 9.8), PI, true) == null:
		_wz_part(term + Vector3(0, 2.6, 0), Vector3(21.4, 4.0, 9.6), "e8f4fc")
	# Tapered Control Tower with panoramic cab
	var tw := c + Vector3(14, 0, 16)
	game.district.solid_building(tw + Vector3(0, 5.5, 0), Vector3(4.5, 11, 4.5), 0.75)
	_wz_part(tw + Vector3(0, 0.4, 0), Vector3(5.2, 0.8, 5.2), "94a3b8")
	_wz_part(tw + Vector3(0, 5.2, 0), Vector3(4.2, 9.2, 4.2), "f8fafc")
	_wz_part(tw + Vector3(0, 9.8, 0), Vector3(5.8, 0.65, 5.8), "cbd5e1")
	_wz_part(tw + Vector3(0, 11.3, 0), Vector3(6.8, 2.3, 6.8), "38bbec", 2)
	_wz_part(tw + Vector3(0, 12.6, 0), Vector3(7.4, 0.55, 7.4), "e2e8f0", 2)
	radar_dish = Node3D.new()
	radar_dish.position = c + Vector3(14, 13.4, 16)
	add_child(radar_dish)
	toys.part(radar_dish, Vector3(0, 0.4, 0), Vector3(3.8, 0.35, 0.7), "ff424b")
	# Moving 3D Jet Airplane!
	airplane = Node3D.new()
	airplane.position = c + Vector3(-20, 1.5, -14)
	add_child(airplane)
	toys.part(airplane, Vector3(0, 0, 0), Vector3(1.6, 1.4, 7.5), "ffffff", 1)
	toys.part(airplane, Vector3(0, 0, 0.5), Vector3(8.5, 0.22, 2.0), "27b3ff")
	toys.part(airplane, Vector3(0, 1.2, -3.0), Vector3(0.25, 2.0, 1.6), "ff424b")
	toys.part(airplane, Vector3(0, 0.2, -3.2), Vector3(3.2, 0.18, 1.0), "27b3ff")
	_zone_sign(c + Vector3(0, 8.5, 16), "AIRPORT")


# 2. PINEWOOD FOREST & CAMPGROUND (0, -90) — A-frame tents & Timber Log Cabin
func _build_forest(c: Vector3) -> void:
	for i in 16:
		var ang := i * 0.41
		var rad := 16.0 + (i % 3) * 10.0
		var tx := c.x + cos(ang) * rad
		var tz := c.z + sin(ang) * rad
		if abs(tx - c.x) < 9.0 or abs(tz - c.z) < 9.0: continue
		game.district.solid_cyl(Vector3(tx, 1.4, tz), 0.55, 2.8)
		var p_file: String = "tree_pine_tall.glb" if i % 2 == 0 else "tree_pine_round.glb"
		if ModelKit.place(self, p_file, Vector3(tx, 0.0, tz), Vector3(4.4, 8.2, 4.4), ang, true) == null:
			_wz_part(Vector3(tx, 1.4, tz), Vector3(0.8, 2.8, 0.8), "7a4829", 2)
			_wz_part(Vector3(tx, 3.2, tz), Vector3(4.2, 2.6, 4.2), "1d6e3f", 1)
	# Sculpted Kenney Campground Tents!
	for i in 4:
		var tp := c + Vector3(-22 + i * 14, 0, -18)
		game.district.solid_building(tp + Vector3(0, 1.2, 0), Vector3(3.4, 2.4, 3.6), 0.55)
		if ModelKit.place(self, "tent_open.glb", tp, Vector3(3.5, 2.8, 3.5), 0.0, true) == null:
			_wz_part(tp + Vector3(0, 1.35, 0), Vector3(3.6, 2.6, 3.8), "ff595e", 3)
	# Sculpted Stone Campfire Ring + Flame + Rising Campfire Smoke Particles
	game.district.solid_cyl(c + Vector3(-14, 0.8, -10), 0.95, 1.6, game.district, 1, false)
	ModelKit.place(self, "campfire_stones.glb", c + Vector3(-14, 0.0, -10), Vector3(2.4, 1.0, 2.4), 0.0, true)
	_wz_part(c + Vector3(-14, 0.9, -10), Vector3(0.95, 1.3, 0.95), "ff7925", 1)
	_wz_part(c + Vector3(-14, 1.4, -10), Vector3(0.55, 0.8, 0.55), "ffd440", 1)
	campfire_smoke = CPUParticles3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.1, 1.1)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = toys.get_soft_circle_tex()
	sm.albedo_color = Color("f1f5f999")
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = sm
	campfire_smoke.mesh = sq
	campfire_smoke.amount = 14
	campfire_smoke.lifetime = 2.0
	campfire_smoke.direction = Vector3(0, 1, 0)
	campfire_smoke.spread = 18.0
	campfire_smoke.gravity = Vector3(0, 0.4, 0)
	campfire_smoke.initial_velocity_min = 1.6
	campfire_smoke.initial_velocity_max = 2.6
	campfire_smoke.scale_amount_min = 0.45
	campfire_smoke.scale_amount_max = 1.35
	campfire_smoke.position = c + Vector3(-14, 1.7, -10)
	add_child(campfire_smoke)
	# Sculpted Cozy Forest Cabin (sub_d.glb)
	var cab := c + Vector3(20, 0, 18)
	game.district.solid_building(cab + Vector3(0, 2.2, 0), Vector3(9.5, 4.4, 7.5), 0.85)
	if ModelKit.place(self, "sub_d.glb", cab, Vector3(9.4, 7.5, 7.4), PI, true) == null:
		_wz_part(cab + Vector3(0, 2.2, 0), Vector3(9.4, 4.4, 7.2), "8f5633")
	# Rigged Animated Forest Wildlife (Panda Bear & Forest Deer with real AnimationPlayer!)
	var forest_specs := [
		{"file": "anim_panda.glb", "h": 2.1, "sfx": "13_dino_roar.wav", "sx": 1.9, "sz": 2.0},
		{"file": "anim_deer.glb",  "h": 2.25, "sfx": "08_boing_spring.wav", "sx": 1.7, "sz": 1.9},
	]
	for i in forest_specs.size():
		var fs: Dictionary = forest_specs[i]
		var bear := Node3D.new()
		var home := c + Vector3(-18 + i * 36, 0.0, 16)
		bear.position = home
		add_child(bear)
		toys.add_shadow(bear, float(fs.sx), float(fs.sz), 0.05)
		var placed: Dictionary = ModelKit.place_animated(bear, str(fs.file), Vector3.ZERO, float(fs.h), 0.0)
		var ap: AnimationPlayer = placed.get("anim", null)
		var b_legs: Array = []
		var walk_c: String = ""
		var exc_c: String = ""
		if ap != null:
			ModelKit.configure_loops(ap, ["walk", "run", "idle", "dance", "jump", "yes"])
			walk_c = ModelKit.pick_anim(ap, ["Walk", "walk", "Idle"])
			exc_c = ModelKit.pick_anim(ap, ["Dance", "Jump", "Yes", "Walk"])
			if walk_c != "":
				ap.play(walk_c)
		else:
			toys.part(bear, Vector3(0, 0.85, 0), Vector3(1.4, 1.05, 1.8), "6e4228", 1)
			toys.part(bear, Vector3(0, 1.4, 0.85), Vector3(0.95, 0.85, 0.9), "6e4228", 1)
			for lx in [-0.42, 0.42]:
				for lz in [-0.52, 0.52]:
					var lg := Node3D.new()
					lg.position = Vector3(lx, 0.52, lz)
					bear.add_child(lg)
					toys.part(lg, Vector3(0, -0.24, 0), Vector3(0.32, 0.52, 0.32), "54321e", 2)
					b_legs.append(lg)
		animals.append({"node": bear, "home": home, "angle": i * 2.1, "speed": 0.72, "radius": 6.0, "kind": "bear", "sfx": str(fs.sfx), "excited": 0.0, "legs": b_legs, "tail": null, "anim": ap, "walk_clip": walk_c, "exc_clip": exc_c, "cur_anim": walk_c})
	_zone_sign(c + Vector3(0, 7.5, -18), "PINEWOOD FOREST", "9bdd43")


# 3. CONSTRUCTION QUARRY (+90, -90) — Stepped canyon & industrial Rock Crusher
func _build_quarry(c: Vector3) -> void:
	game.district.solid_building(c + Vector3(26, 1.5, -22), Vector3(16, 3, 22), 1.2)
	for i in 3:
		_wz_part(c + Vector3(26, 1.5 + i * 2.4, -22 + i * 2), Vector3(16 - i * 3, 2.5, 22 - i * 3), ["b8733f", "c98a55", "d9a16c"][i])
	# Sculpted Industrial Rock Crusher (ind_crusher.glb)
	var cr := c + Vector3(-18, 0, -18)
	game.district.solid_building(cr + Vector3(0, 3.0, 0), Vector3(9, 6, 8), 0.85)
	if ModelKit.place(self, "ind_crusher.glb", cr, Vector3(9.0, 8.2, 8.0), 0.0, true) == null:
		_wz_part(cr + Vector3(0, 3.1, 0), Vector3(8.8, 4.6, 7.8), "ffb421")
	toys.rod(self, c + Vector3(-13, 1.2, -14), c + Vector3(6, 5.5, -14), 1.4, "3b5377")
	var qxs := [-24.0, -15.0, -9.0, 9.0, 16.0, 25.0]
	for i in qxs.size():
		var mp := c + Vector3(qxs[i], 0.0, 18 + (i % 2) * 5)
		game.district.solid_cyl(mp + Vector3(0, 1.1, 0), 2.15, 2.2)
		var r_file: String = "rock_a.glb" if i % 2 == 0 else "rock_b.glb"
		if ModelKit.place(self, r_file, mp, Vector3(4.5, 3.2, 4.5), i * 1.1, true) == null:
			_wz_part(mp + Vector3(0, 1.1, 0), Vector3(4.5, 2.2, 4.5), "a87c52", 1)
	_zone_sign(c + Vector3(-18, 9.5, -18), "SUNSTONE QUARRY", "ffd440")


# 4. RESIDENTIAL SUBURBS (-90, 0) — Sculpted Kenney Suburban Homes!
func _build_suburbs(c: Vector3) -> void:
	var spots := [
		Vector3(-26, 0, -20), Vector3(-12, 0, -22), Vector3(14, 0, -20),
		Vector3(-26, 0, 20),  Vector3(-12, 0, 22),  Vector3(14, 0, 20)
	]
	for i in spots.size():
		var hp: Vector3 = c + spots[i]
		game.district.solid_building(hp + Vector3(0, 2.0, 0), Vector3(8.0, 4.0, 6.8), 0.85)
		_wz_part(hp + Vector3(0, 0.04, 0), Vector3(8.4, 0.05, 7.2), "5a8f54")
		var yaw: float = 0.0 if spots[i].z < 0 else PI
		if ModelKit.place(self, SUB_MODELS[i % SUB_MODELS.size()], hp, Vector3(7.9, 7.2, 6.7), yaw, true) == null:
			_wz_part(hp + Vector3(0, 2.0, 0), Vector3(7.8, 3.8, 6.6), "f8a5b8")
		# Backyard turquoise pool on every second house
		if i % 2 == 0:
			_wz_part(hp + Vector3(0, 0.08, -6.5), Vector3(5.5, 0.12, 3.5), "38bbec")
			_wz_part(hp + Vector3(0, 0.06, -6.5), Vector3(6.2, 0.08, 4.2), "fff7db")
	# Rigged Animated Neighborhood Dogs (real skeletal AnimationPlayer + shadows!)
	var dog_heights := [1.05, 1.15, 0.94]
	for i in 3:
		var dog := Node3D.new()
		var home := c + Vector3(-14 + i * 14, 0.0, 11)
		dog.position = home
		add_child(dog)
		toys.add_shadow(dog, 1.15, 1.45, 0.05)
		var placed: Dictionary = ModelKit.place_animated(dog, "anim_dog.glb", Vector3.ZERO, float(dog_heights[i]), 0.0)
		var ap: AnimationPlayer = placed.get("anim", null)
		var d_legs: Array = []
		var d_tail: Node3D = null
		var walk_c: String = ""
		var exc_c: String = ""
		if ap != null:
			ModelKit.configure_loops(ap, ["walk", "run", "idle", "jump"])
			walk_c = ModelKit.pick_anim(ap, ["Walk", "WalkSlow", "Idle"])
			exc_c = ModelKit.pick_anim(ap, ["Jump", "Run", "Walk"])
			if walk_c != "":
				ap.play(walk_c)
				ap.seek(i * 0.25, true)
		else:
			var dc: String = ["d99b52", "fff7db", "8d5b34"][i]
			toys.part(dog, Vector3(0, 0.6, 0), Vector3(0.72, 0.58, 1.15), dc, 1)
			toys.part(dog, Vector3(0, 0.98, 0.52), Vector3(0.54, 0.52, 0.56), dc, 1)
			d_tail = Node3D.new()
			d_tail.position = Vector3(0, 0.78, -0.56)
			dog.add_child(d_tail)
			toys.part(d_tail, Vector3(0, 0.22, -0.08), Vector3(0.14, 0.46, 0.14), dc, 2)
			for lx in [-0.22, 0.22]:
				for lz in [-0.34, 0.34]:
					var lg := Node3D.new()
					lg.position = Vector3(lx, 0.38, lz)
					dog.add_child(lg)
					toys.part(lg, Vector3(0, -0.18, 0), Vector3(0.18, 0.38, 0.18), dc, 2)
					d_legs.append(lg)
		animals.append({"node": dog, "home": home, "angle": i * 1.8, "speed": 1.35, "radius": 4.5, "kind": "dog", "sfx": "08_boing_spring.wav", "excited": 0.0, "legs": d_legs, "tail": d_tail, "anim": ap, "walk_clip": walk_c, "exc_clip": exc_c, "cur_anim": walk_c})
	_zone_sign(c + Vector3(0, 7.5, -22), "SUNNY SUBURBS", "ff9ebb")


# 5. TURQUOISE BEACH & HARBOR (+90, 0)
func _build_beach(c: Vector3) -> void:
	_wz_part(c + Vector3(25, -0.08, 0), Vector3(38, 0.2, 90), "20b8e6")
	game.district.solid(c + Vector3(25, 1.5, -24.5), Vector3(38, 3.0, 41.0), game.district, 8, false)
	game.district.solid(c + Vector3(25, 1.5, 24.5), Vector3(38, 3.0, 41.0), game.district, 8, false)
	game.district.solid(c + Vector3(34.5, 1.5, 0), Vector3(19.0, 3.0, 8.0), game.district, 8, false)
	# Wooden Pier with pilings
	_wz_part(c + Vector3(14.5, 0.45, 0), Vector3(20, 0.35, 5.5), "9c6644")
	for px in [6.0, 12.0, 18.0, 23.0]:
		for pz in [-2.4, 2.4]:
			_wz_part(c + Vector3(px, 0.55, pz), Vector3(0.42, 1.2, 0.42), "6e4228", 2)
	# Beach Umbrellas
	var ucols := ["ff424b", "ffcf44", "9b5de5", "27b3ff", "6df3c8"]
	for i in 5:
		var up := c + Vector3(-12, 0, -28 + i * 14)
		_wz_part(up + Vector3(0, 1.6, 0), Vector3(0.22, 3.2, 0.22), "fff7db", 2)
		_wz_part(up + Vector3(0, 3.1, 0), Vector3(4.2, 0.7, 4.2), ucols[i], 4)
	# Tall Red & White Lighthouse with domed lantern room!
	var lh := c + Vector3(28, 0, -26)
	game.district.solid_cyl(lh + Vector3.UP * 3, 2.2, 6.0)
	for i in 5:
		_wz_part(lh + Vector3(0, 1.2 + i * 2.2, 0), Vector3(4.4 - i * 0.4, 2.2, 4.4 - i * 0.4), "ff424b" if i % 2 == 0 else "ffffff", 2)
	_wz_part(lh + Vector3(0, 12.0, 0), Vector3(3.0, 1.4, 3.0), "72e1ff", 2)
	_wz_part(lh + Vector3(0, 13.3, 0), Vector3(3.2, 1.3, 3.2), "ff424b", 4)
	lighthouse_beam = Node3D.new()
	lighthouse_beam.position = lh + Vector3(0, 12.2, 0)
	add_child(lighthouse_beam)
	toys.part(lighthouse_beam, Vector3(0, 0, 5.5), Vector3(1.6, 1.2, 11.0), "fff59a")
	# Bobbing Sailboats
	for i in 3:
		var bt := Node3D.new()
		var bp := c + Vector3(20 + (i % 2) * 12, 0.4, -14 + i * 16)
		bt.position = bp
		add_child(bt)
		toys.part(bt, Vector3(0, 0.2, 0), Vector3(2.2, 0.8, 4.5), ["ff424b", "ffcf44", "9b5de5"][i])
		toys.part(bt, Vector3(0, 2.3, 0), Vector3(0.18, 3.8, 0.18), "fff7db", 2)
		toys.part(bt, Vector3(0, 2.4, 0.8), Vector3(0.14, 2.8, 2.2), "ffffff")
		boats.append([bt, bp, i * 1.9])
	# Leaping Rigged Dolphins (real skeletal Swim animation!)
	for i in 2:
		var dl := Node3D.new()
		var dp := c + Vector3(32, 0.2, 10 + i * 14)
		dl.position = dp
		add_child(dl)
		var placed_d: Dictionary = ModelKit.place_animated(dl, "anim_dolphin.glb", Vector3.ZERO, 1.15, 0.0)
		var dap: AnimationPlayer = placed_d.get("anim", null)
		if dap != null:
			ModelKit.configure_loops(dap, ["swim"])
			var sc_d: String = ModelKit.pick_anim(dap, ["Swim"])
			if sc_d != "":
				dap.play(sc_d)
		else:
			toys.part(dl, Vector3.ZERO, Vector3(0.9, 0.8, 2.6), "4cc9f0", 1)
		dolphins.append([dl, dp, i * 3.1, 0.0])
	_zone_sign(c + Vector3(28, 15.0, -26), "TURQUOISE BEACH", "72e1ff")


# 6. ALPINE MOUNTAINS & TUNNELS (-90, +90)
func _build_mountains(c: Vector3) -> void:
	var peaks := [Vector3(-24, 0, -22), Vector3(22, 0, -24), Vector3(-26, 0, 22), Vector3(24, 0, 20)]
	for pk in peaks:
		var mp: Vector3 = c + pk
		_wz_part(mp + Vector3(0, 4.8, 0), Vector3(16.5, 9.6, 16.5), "6b7c93", 4)
		game.district.solid_building(mp + Vector3(0, 4.0, 0), Vector3(16, 8, 16), 2.2)
		_wz_part(mp + Vector3(0, 7.6, 0), Vector3(10.2, 5.6, 10.2), "ffffff", 4)
	# Drive-Through 3D Mountain Tunnel
	var tp := c + Vector3(0, 0, -18)
	_wz_part(tp + Vector3(-6.2, 3.2, 0), Vector3(3.4, 6.4, 16), "5c6d82")
	game.district.solid(tp + Vector3(-6.2, 3.2, 0), Vector3(3.4, 6.4, 16))
	_wz_part(tp + Vector3(6.2, 3.2, 0), Vector3(3.4, 6.4, 16), "5c6d82")
	game.district.solid(tp + Vector3(6.2, 3.2, 0), Vector3(3.4, 6.4, 16))
	_wz_part(tp + Vector3(0, 6.6, 0), Vector3(16, 3.2, 16), "7a8ca3")
	_wz_part(tp + Vector3(0, 8.8, 0), Vector3(13, 2.4, 14), "ffffff", 3)
	_wz_part(tp + Vector3(0, 5.2, 8.1), Vector3(8.5, 0.45, 0.3), "ffd440")
	# Moving Ski-Lift Cable Car!
	toys.rod(self, c + Vector3(-24, 9.0, 22), c + Vector3(24, 9.0, 20), 0.16, "203354")
	cable_car = Node3D.new()
	cable_car.position = c + Vector3(0, 7.6, 21)
	add_child(cable_car)
	toys.part(cable_car, Vector3(0, 0, 0), Vector3(2.8, 2.2, 2.2), "ff424b")
	toys.part(cable_car, Vector3(0, 0.2, 0), Vector3(2.9, 0.9, 1.6), "72e1ff")
	_zone_sign(c + Vector3(0, 11.5, -18), "ALPINE MOUNTAINS", "ffffff")


# 7. SUNNY MEADOW FARM (0, +90) — Classic Gambrel-Roof Red Barn & Banded Silo
func _build_farm(c: Vector3) -> void:
	_wz_part(c + Vector3(-22, 0.03, 18), Vector3(28, 0.06, 28), "f4c95d")
	_wz_part(c + Vector3(22, 0.03, -18), Vector3(26, 0.06, 26), "7ec850")
	var bp := c + Vector3(20, 0, 18)
	game.district.solid_building(bp + Vector3(0, 3.0, 0), Vector3(12, 6.0, 10), 1.0)
	if ModelKit.place(self, "ind_barn.glb", bp, Vector3(11.8, 8.8, 9.8), 0.0, true) == null:
		_wz_part(bp + Vector3(0, 2.8, 0), Vector3(11.8, 4.4, 9.8), "d62828")
	var silo := bp + Vector3(8.5, 0, -1)
	game.district.solid_cyl(silo + Vector3(0, 5.0, 0), 2.1, 10.0)
	if ModelKit.place(self, "ind_silo.glb", silo, Vector3(4.4, 9.6, 4.4), 0.0, false) == null:
		_wz_part(silo + Vector3(0, 5.0, 0), Vector3(4.2, 10.0, 4.2), "cbd5e1", 2)
	# Spinning Farm Windmill
	_wz_part(c + Vector3(-20, 4.0, -18), Vector3(0.7, 8.0, 0.7), "94a3b8", 2)
	game.district.solid_cyl(c + Vector3(-20, 2.0, -18), 0.65, 4.0)
	farm_windmill = Node3D.new()
	farm_windmill.position = c + Vector3(-20, 7.6, -17.3)
	add_child(farm_windmill)
	for i in 4:
		var blade = toys.part(farm_windmill, Vector3.ZERO, Vector3(5.2, 0.45, 0.14), "fff7db")
		blade.rotation.z = i * PI / 4.0
	# Rigged Animated Farm Animals (Cows, Sheep & Pigs with real AnimationPlayer!)
	var farm_specs := [
		{"file": "anim_cow.glb",   "h": 1.85, "sx": 1.6, "sz": 2.2, "sfx": "12_cow_moo.wav"},
		{"file": "anim_sheep.glb", "h": 1.32, "sx": 1.3, "sz": 1.6, "sfx": "12_cow_moo.wav"},
		{"file": "anim_pig.glb",   "h": 1.22, "sx": 1.3, "sz": 1.8, "sfx": "08_boing_spring.wav"},
		{"file": "anim_cow.glb",   "h": 1.76, "sx": 1.6, "sz": 2.1, "sfx": "12_cow_moo.wav"},
		{"file": "anim_sheep.glb", "h": 1.26, "sx": 1.3, "sz": 1.6, "sfx": "12_cow_moo.wav"},
	]
	for i in farm_specs.size():
		var fsp: Dictionary = farm_specs[i]
		var an := Node3D.new()
		var home := c + Vector3(-16 + i * 8, 0.0, -8 + (i % 2) * 18)
		an.position = home
		add_child(an)
		toys.add_shadow(an, float(fsp.sx), float(fsp.sz), 0.05)
		var placed: Dictionary = ModelKit.place_animated(an, str(fsp.file), Vector3.ZERO, float(fsp.h), 0.0)
		var ap: AnimationPlayer = placed.get("anim", null)
		var f_legs: Array = []
		var f_tail: Node3D = null
		var walk_c: String = ""
		var exc_c: String = ""
		if ap != null:
			ModelKit.configure_loops(ap, ["walk", "run", "idle", "jump"])
			walk_c = ModelKit.pick_anim(ap, ["Walk", "WalkSlow", "Idle"])
			exc_c = ModelKit.pick_anim(ap, ["Jump", "Run", "Walk"])
			if walk_c != "":
				ap.play(walk_c)
				ap.seek(i * 0.22, true)
		else:
			toys.part(an, Vector3(0, 0.72, 0), Vector3(1.1, 0.8, 1.4), "ffffff", 1)
			toys.part(an, Vector3(0, 1.02, 0.72), Vector3(0.64, 0.58, 0.64), "203354", 1)
			for lx in [-0.32, 0.32]:
				for lz in [-0.42, 0.42]:
					var lg := Node3D.new()
					lg.position = Vector3(lx, 0.42, lz)
					an.add_child(lg)
					toys.part(lg, Vector3(0, -0.2, 0), Vector3(0.2, 0.42, 0.2), "203354", 2)
					f_legs.append(lg)
		animals.append({"node": an, "home": home, "angle": i * 1.2, "speed": 1.05, "radius": 5.5, "kind": "farm", "sfx": str(fsp.sfx), "excited": 0.0, "legs": f_legs, "tail": f_tail, "anim": ap, "walk_clip": walk_c, "exc_clip": exc_c, "cur_anim": walk_c})
	_zone_sign(bp + Vector3(0, 10.2, 0), "MEADOW FARM", "ffcf44")


# 8. AMUSEMENT PARK (+90, +90)
func _build_amusement(c: Vector3) -> void:
	var fw_base := c + Vector3(20, 0, -16)
	toys.rod(self, fw_base + Vector3(-4, 0, 0), fw_base + Vector3(0, 11, 0), 0.5, "fff7db")
	toys.rod(self, fw_base + Vector3(4, 0, 0), fw_base + Vector3(0, 11, 0), 0.5, "fff7db")
	game.district.solid(fw_base + Vector3(-3.5, 1.5, 0), Vector3(1.4, 3.0, 1.4))
	game.district.solid(fw_base + Vector3(3.5, 1.5, 0), Vector3(1.4, 3.0, 1.4))
	ferris_wheel = Node3D.new()
	ferris_wheel.position = fw_base + Vector3(0, 11, 0.8)
	add_child(ferris_wheel)
	var gcols := ["ff424b", "ffcf44", "27b3ff", "6df3c8", "a65cef", "ff66b2", "9bdd43", "ff832a"]
	for i in 8:
		var ang := i * TAU / 8.0
		var gx := cos(ang) * 7.5
		var gy := sin(ang) * 7.5
		toys.rod(ferris_wheel, Vector3.ZERO, Vector3(gx, gy, 0), 0.24, "ffcf44")
		toys.part(ferris_wheel, Vector3(gx, gy, 0.5), Vector3(1.7, 1.7, 1.5), gcols[i])

	var cp := c + Vector3(-20, 0, 18)
	_wz_part(cp + Vector3(0, 0.3, 0), Vector3(10.5, 0.6, 10.5), "ff66b2", 2)
	game.district.solid_cyl(cp + Vector3(0, 2.5, 0), 5.2, 5.0)
	carousel = Node3D.new()
	carousel.position = cp
	add_child(carousel)
	toys.part(carousel, Vector3(0, 2.8, 0), Vector3(0.8, 5.2, 0.8), "ffcf44", 2)
	toys.part(carousel, Vector3(0, 5.6, 0), Vector3(11.0, 1.4, 11.0), "ff424b", 2)
	for i in 6:
		var ang := i * TAU / 6.0
		var hx := cos(ang) * 3.6
		var hz := sin(ang) * 3.6
		toys.part(carousel, Vector3(hx, 2.8, hz), Vector3(0.18, 4.8, 0.18), "fff7db", 2)
		toys.part(carousel, Vector3(hx, 1.7 + (i % 2) * 0.5, hz), Vector3(0.9, 1.0, 1.5), gcols[i], 1)

	# Striped Circus Big-Top Tent with conical peak & golden flag!
	var tent := c + Vector3(18, 0, 20)
	game.district.solid_cyl(tent + Vector3(0, 2.6, 0), 6.4, 5.2)
	_wz_part(tent + Vector3(0, 2.5, 0), Vector3(12.8, 5.0, 12.8), "ff424b", 2)
	_wz_part(tent + Vector3(0, 5.1, 0), Vector3(13.4, 0.45, 13.4), "ffcf44", 2)
	_wz_part(tent + Vector3(0, 7.2, 0), Vector3(13.2, 4.4, 13.2), "fff7db", 4)
	_wz_part(tent + Vector3(0, 9.8, 0), Vector3(0.28, 1.6, 0.28), "ffd440", 2)
	_wz_part(tent + Vector3(0.8, 10.3, 0), Vector3(1.5, 0.65, 0.15), "ff424b")
	_zone_sign(fw_base + Vector3(0, 20.5, 0), "FUNFAIR PARK", "ff66b2")


# 9. SECRET GOLDEN COLLECTIBLES (1 in each of the 9 zones!)
func _build_collectibles() -> void:
	for z in ZONES:
		var sp := Vector3(z.cx + 16, 1.6, z.cz + 12)
		if z.id == "downtown": sp = Vector3(26, 1.6, 26)
		sp = game.district.safe(sp, 2.8)
		var star := Node3D.new()
		star.position = sp
		add_child(star)
		toys.part(star, Vector3.ZERO, Vector3(1.5, 1.5, 0.55), "ffd440")
		var s2 = toys.part(star, Vector3.ZERO, Vector3(1.5, 1.5, 0.55), "ffd440")
		s2.rotation.z = PI / 4.0
		collectibles.append({"node": star, "pos": sp, "found": false, "zone": z.name})


# 10. OPTIONAL EMERGENT MULTI-STEP CHAINS
func _build_emergent_chain() -> void:
	fallen_tree_node = Node3D.new()
	fallen_tree_node.position = fallen_tree_pos
	add_child(fallen_tree_node)
	toys.part(fallen_tree_node, Vector3(0, 0.65, 0), Vector3(7.5, 1.2, 1.2), "7a4829", 2).rotation.z = PI / 2.0
	toys.part(fallen_tree_node, Vector3(3.2, 1.2, 0), Vector3(3.2, 2.6, 3.2), "2c8c53", 1)

	chain_car_node = Node3D.new()
	chain_car_node.position = fallen_tree_pos + Vector3(0, 0, -7.5)
	chain_car_node.visible = false
	add_child(chain_car_node)
	toys.truck(chain_car_node, "police_car", {"body": "a65cef", "trim": "ffcf44"})
	chain_stage = 0

	var chain_defs := [
		{"pos": Vector3(-84, 0, -82), "col_a": "2375ee", "col_b": "ffcf44", "kind": "luggage", "vehicles": ["tow_truck", "mail_truck", "crane"]},
		{"pos": Vector3(74, 0, -82),  "col_a": "a87c52", "col_b": "72e1ff", "kind": "crystal", "vehicles": ["bulldozer", "excavator", "dump_truck"]},
		{"pos": Vector3(72, 0, 14),   "col_a": "f5d782", "col_b": "ffd440", "kind": "treasure", "vehicles": ["fire_truck", "excavator", "sar_helicopter"]},
		{"pos": Vector3(-12, 0, 76),  "col_a": "f4c95d", "col_b": "ffffff", "kind": "hay", "vehicles": ["bulldozer", "dump_truck", "tow_truck"]},
	]
	for cd in chain_defs:
		var base_p: Vector3 = game.district.safe(cd.pos, 2.0)
		var sa := Node3D.new()
		sa.position = base_p
		add_child(sa)
		for k in 3:
			toys.part(sa, Vector3((k - 1) * 1.1, 0.55 + (k % 2) * 0.45, (k % 2) * 0.5), Vector3(1.15, 0.95, 1.15), cd.col_a, 1 if cd.kind in ["crystal", "hay"] else 0)
		var pos_b: Vector3 = game.district.safe(base_p + Vector3(5.0, 0, 0), 1.8)
		var sb := Node3D.new()
		sb.position = pos_b + Vector3(0, 0.75, 0)
		sb.visible = false
		add_child(sb)
		toys.part(sb, Vector3.ZERO, Vector3(1.6, 1.1, 1.2), cd.col_b, 1 if cd.kind == "crystal" else 0)
		toys.part(sb, Vector3(0, 0.75, 0), Vector3(0.9, 0.45, 0.9), "ff424b", 1)
		extra_chains.append({"stage_a": sa, "stage_b": sb, "pos": base_p, "pos_b": pos_b, "stage": 0, "cd": 0.0, "delay": 0.0, "vehicles": cd.vehicles})


func _setup_ambience() -> void:
	ambience_player = AudioStreamPlayer.new()
	ambience_player.volume_db = -32.0
	add_child(ambience_player)
	ambience_streams["beach"] = _make_ambience_wav(0.18, 220.0, true)
	ambience_streams["forest"] = _make_ambience_wav(0.11, 540.0, false)
	ambience_streams["mountains"] = _make_ambience_wav(0.14, 320.0, true)
	ambience_streams["amusement"] = _make_ambience_wav(0.12, 660.0, false)


func _make_ambience_wav(mod_hz: float, tone_hz: float, airy: bool) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 11025
	var frames := 22050
	var data := PackedByteArray()
	data.resize(frames * 2)
	var lp := 0.0
	var seed_v := 1337
	for i in frames:
		var t := float(i) / 11025.0
		var env := 0.55 + 0.45 * sin(TAU * mod_hz * t)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var white := (float(seed_v) / 2147483647.0) * 2.0 - 1.0
		lp = lp * 0.92 + white * 0.08
		var v := lp * 1450.0 * env if airy else (sin(TAU * tone_hz * t) * 260.0 * pow(maxf(0.0, sin(TAU * (mod_hz * 3.0) * t)), 3.0) + lp * 650.0 * env)
		data.encode_s16(2 * i, clampi(int(v), -30000, 30000))
	sample.data = data
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_end = frames
	return sample


func stop_ambience() -> void:
	if is_instance_valid(ambience_player):
		ambience_player.stop()
	current_ambience = ""


func show_zone_banner(z: Dictionary, force: bool = false) -> void:
	current_zone_id = z.id
	var last_t: float = float(zone_visit_times.get(z.id, -999.0))
	if not force and (zone_clock - last_t) < ZONE_BANNER_COOLDOWN:
		return
	zone_visit_times[z.id] = zone_clock
	banner_text = z.name
	banner_icon = z.icon
	banner_color = z.map_col
	banner_timer = 3.2


func on_horn_honked(origin: Vector3) -> void:
	var reacted := false
	var reaction_sfx := ""
	for an in animals:
		if origin.distance_to(an.node.position) < 16.0:
			an.excited = 2.4
			reacted = true
			if reaction_sfx == "":
				reaction_sfx = str(an.get("sfx", "08_boing_spring.wav"))
	for dl in dolphins:
		if origin.distance_to(dl[0].position) < 20.0:
			dl[3] = 2.6
			reacted = true
			if reaction_sfx == "":
				reaction_sfx = "15_slide_whistle_up.wav"
	if reacted and animal_sfx_cd <= 0.0 and car != null and reaction_sfx != "":
		animal_sfx_cd = 1.4
		car.sound(reaction_sfx)
		GameManager.haptic(18)


func tick(dt: float, clock: float) -> void:
	if car == null:
		return
	var cp: Vector3 = car.position
	const CULL_SQ: float = 85.0 * 85.0

	# 1. Distance-culled world set-piece animations (zero wasted CPU on far neighborhoods!)
	if is_instance_valid(radar_dish) and cp.distance_squared_to(radar_dish.position) < CULL_SQ:
		radar_dish.rotation.y += dt * 1.8
	if is_instance_valid(lighthouse_beam) and cp.distance_squared_to(lighthouse_beam.position) < CULL_SQ:
		lighthouse_beam.rotation.y += dt * 1.4
	if is_instance_valid(ferris_wheel) and cp.distance_squared_to(ferris_wheel.position) < CULL_SQ:
		ferris_wheel.rotation.z += dt * 0.45
	if is_instance_valid(carousel) and cp.distance_squared_to(carousel.position) < CULL_SQ:
		carousel.rotation.y += dt * 0.9
	if is_instance_valid(farm_windmill) and cp.distance_squared_to(farm_windmill.position) < CULL_SQ:
		farm_windmill.rotation.z += dt * 1.5
	if is_instance_valid(cable_car) and cp.distance_squared_to(cable_car.position) < CULL_SQ:
		cable_car.position.x = -90.0 + sin(clock * 0.35) * 20.0
	if is_instance_valid(airplane) and cp.distance_squared_to(Vector3(-90, 0, -90)) < CULL_SQ:
		var a := clock * 0.38
		var next_p := Vector3(-90.0 + cos(a) * 32.0, 10.5 + sin(a * 2.0) * 2.5, -90.0 + sin(a) * 24.0)
		var d := next_p - airplane.position
		if d.length() > 0.01:
			airplane.rotation.y = atan2(d.x, d.z)
		airplane.position = next_p

	for b in boats:
		if cp.distance_squared_to(b[1]) >= CULL_SQ: continue
		b[0].position.y = b[1].y + sin(clock * 2.2 + float(b[2])) * 0.25
		b[0].rotation.z = sin(clock * 1.8 + float(b[2])) * 0.1
	for dl in dolphins:
		if cp.distance_squared_to(dl[1]) >= CULL_SQ: continue
		dl[3] = maxf(0.0, float(dl[3]) - dt)
		var boost: float = 1.6 if float(dl[3]) > 0.0 else 1.0
		var arc: float = sin(clock * (4.2 if float(dl[3]) > 0.0 else 2.5) + float(dl[2]))
		dl[0].position.y = maxf(-0.3, arc * 2.4 * boost)
		dl[0].rotation.x = -cos(clock * 2.5 + float(dl[2])) * 0.6
		dl[0].rotation.z = float(dl[3]) * TAU if float(dl[3]) > 0.0 else 0.0

	if is_instance_valid(campfire_smoke):
		campfire_smoke.emitting = cp.distance_squared_to(campfire_smoke.position) < 3025.0

	for an in animals:
		var ap = an.get("anim", null)
		if cp.distance_squared_to(an.home) >= CULL_SQ:
			if ap != null and is_instance_valid(ap):
				ap.speed_scale = 0.0
			continue
		var exc: float = maxf(0.0, float(an.get("excited", 0.0)) - dt)
		an["excited"] = exc
		an.angle += dt * float(an.speed) * (1.8 if exc > 0.0 else 1.0)
		var target_p: Vector3 = an.home + Vector3(cos(an.angle) * float(an.radius), 0.0, sin(an.angle) * float(an.radius))
		var dir: Vector3 = target_p - an.node.position
		dir.y = 0
		if exc > 0.0:
			an.node.rotation.y += dt * 7.5
		elif dir.length() > 0.05:
			an.node.rotation.y = lerp_angle(an.node.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 8.0))
		if ap != null and is_instance_valid(ap):
			var hop: float = pow(absf(sin(clock * 6.5 + float(an.angle))), 0.75) * 0.95 if exc > 0.0 else 0.0
			an.node.position = Vector3(target_p.x, hop, target_p.z)
			var want_c: String = str(an.get("exc_clip", "")) if exc > 0.0 else str(an.get("walk_clip", ""))
			if want_c != "" and want_c != str(an.get("cur_anim", "")):
				ap.play(want_c, 0.2)
				an["cur_anim"] = want_c
			ap.speed_scale = 1.45 if exc > 0.0 else 1.0
		else:
			var hop: float = pow(absf(sin(clock * 7.5 + float(an.angle))), 0.75) * 1.45 if exc > 0.0 else absf(sin(clock * 8.0 + float(an.angle))) * 0.16
			an.node.position = Vector3(target_p.x, hop, target_p.z)
			var legs: Array = an.get("legs", [])
			for li in legs.size():
				var lg: Node3D = legs[li]
				var sgn: float = 1.0 if (li == 0 or li == 3) else -1.0
				lg.rotation.x = sin(clock * (14.0 if exc > 0.0 else 8.0) + float(an.angle)) * 0.55 * sgn
			var tl = an.get("tail", null)
			if tl != null and is_instance_valid(tl):
				tl.rotation.z = sin(clock * (22.0 if exc > 0.0 else 9.0)) * (0.65 if exc > 0.0 else 0.3)

	zone_clock += dt
	animal_sfx_cd = maxf(0.0, animal_sfx_cd - dt)
	banner_timer = maxf(0.0, banner_timer - dt)
	var active_zone := get_zone_at(cp)
	if active_zone.id != current_zone_id:
		show_zone_banner(active_zone, false)
	if is_instance_valid(ambience_player):
		var want_amb: String = active_zone.id if (MusicManager.enabled and ambience_streams.has(active_zone.id)) else ""
		if want_amb != current_ambience:
			current_ambience = want_amb
			if want_amb == "":
				ambience_player.stop()
			else:
				ambience_player.stream = ambience_streams[want_amb]
				ambience_player.play()

	update_sky(dt)
	var free_mode: bool = (game.mode == 2)
	if is_instance_valid(fallen_tree_node):
		fallen_tree_node.visible = free_mode and chain_stage == 0
	if is_instance_valid(chain_car_node):
		chain_car_node.visible = free_mode and chain_stage == 1
	for ec in extra_chains:
		ec.stage_a.visible = free_mode and ec.stage == 0
		ec.stage_b.visible = free_mode and ec.stage == 1
		if ec.stage == 1 and cp.distance_squared_to(ec.pos_b) < CULL_SQ:
			ec.stage_b.rotation.y += dt * 2.2
	for c in collectibles:
		c.node.visible = free_mode and not c.found
	if not free_mode: return
	# 2. Spin & collect Secret Golden Stars
	for c in collectibles:
		if c.found: continue
		if cp.distance_squared_to(c.pos) < CULL_SQ:
			c.node.rotation.y += dt * 2.6
			c.node.position.y = c.pos.y + sin(clock * 3.5) * 0.35
		if cp.distance_to(Vector3(c.pos.x, 0, c.pos.z)) < 4.0:
			c.found = true
			c.node.visible = false
			secrets_found += 1
			if not c.zone in GameManager.profile.secret_zones:
				GameManager.profile.secret_zones.append(c.zone)
			GameManager.total_stars += 1
			GameManager.save_profile()
			GameManager.haptic(35)
			if game and game.toybox: game.toybox.spawn_confetti_3d(c.pos + Vector3(0, 1.2, 0))
			car.sound("07_party_kazoo.wav" if secrets_found >= 9 else "20_trumpet_charge.wav")
			VoiceManager.named("Great work, {kid}!")

	# 3. Emergent Multi-Step Rescue Chain (Fallen Tree -> Broken Car -> Bonus Star!)
	if chain_stage == 0:
		if cp.distance_to(fallen_tree_pos) < 5.5 and (car.vehicle_type in ["bulldozer", "crane", "excavator", "skycrane_helicopter"] or car.siren_active):
			chain_stage = 1
			fallen_tree_node.visible = false
			chain_car_node.visible = true
			car.sound("08_boing_spring.wav")
			GameManager.haptic(25)
	elif chain_stage == 1:
		if cp.distance_to(chain_car_node.position) < 5.5:
			chain_stage = 2
			chain_car_node.visible = false
			chain_cooldown = 25.0
			GameManager.total_stars += 1
			GameManager.save_profile()
			car.sound("20_trumpet_charge.wav")
			GameManager.haptic(35)
			VoiceManager.named("Great work, {kid}!")
	else:
		chain_cooldown -= dt
		if chain_cooldown <= 0.0 and cp.distance_to(fallen_tree_pos) > 30.0:
			chain_stage = 0
			fallen_tree_node.visible = true
			chain_car_node.visible = false

	# 3b. Neighborhood Emergent Chains (Airport, Quarry, Beach, Farm!)
	for ec in extra_chains:
		if ec.stage == 0:
			if cp.distance_to(ec.pos) < 5.8 and (car.vehicle_type in ec.vehicles or car.siren_active):
				ec.stage = 1
				ec.delay = 0.8
				car.sound("08_boing_spring.wav")
				GameManager.haptic(22)
		elif ec.stage == 1:
			ec.delay = maxf(0.0, float(ec.delay) - dt)
			if ec.delay <= 0.0 and cp.distance_to(ec.pos_b) < 5.5:
				ec.stage = 2
				ec.cd = 30.0
				GameManager.total_stars += 1
				GameManager.save_profile()
				if game and game.toybox: game.toybox.spawn_confetti_3d(ec.pos_b + Vector3(0, 1.5, 0))
				car.sound("20_trumpet_charge.wav")
				GameManager.haptic(35)
				VoiceManager.named("Great work, {kid}!")
		else:
			ec.cd -= dt
			if ec.cd <= 0.0 and cp.distance_to(ec.pos) > 30.0:
				ec.stage = 0


func update_sky(dt):
	if auto_cycle and game != null:
		time_of_day = fposmod(time_of_day + dt * 0.018, 1.0)
		var sun_h := sin(time_of_day * TAU)
		game.light.light_energy = lerpf(0.08, 0.56, clampf((sun_h + 0.3) / 1.3, 0.0, 1.0))
		game.cam.environment.ambient_light_energy = lerpf(0.16, 0.36, clampf((sun_h + 0.3) / 1.3, 0.0, 1.0))
		if sun_h < -0.15:
			game.cam.environment.ambient_light_color = Color("768aff")
			game.cam.environment.fog_light_color = Color("2b3c6e")
			car.headlights.visible = true
			game.district.set_night(true)
		elif sun_h < 0.25:
			game.cam.environment.ambient_light_color = Color("ffbe86")
			game.cam.environment.fog_light_color = Color("ffcf9e")
			car.headlights.visible = false
			game.district.set_night(false)
		else:
			game.cam.environment.ambient_light_color = Color("eaf4ff")
			game.cam.environment.fog_light_color = Color("d8eeff")
			car.headlights.visible = false
			game.district.set_night(false)


func restore_stars():
	if not GameManager.profile.has("secret_zones"): GameManager.profile.secret_zones = []
	secrets_found = 0
	for c in collectibles:
		c.found = c.zone in GameManager.profile.secret_zones
		c.node.visible = not c.found
		if c.found: secrets_found += 1
