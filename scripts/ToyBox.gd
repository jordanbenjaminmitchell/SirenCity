extends Node3D

## Rescue City 1.8a — The Toy Box
## Modular live vehicle equipment + ridiculous emergent physics toys for Free Drive.
## Kept separate from Main.gd so 1.8b (Playable Stations) can plug in cleanly.

var toys = preload("res://scripts/Toys.gd").new()
var game = null
var car = null

# --- Live Equipment State ---
var equip_active: bool = false
var water_drops: Array = []          # Pooled: [MeshInstance3D, Vector3 vel, float life]
var water_pool: Array = []
var water_spawn_t: float = 0.0
var roadblocks: Array = []           # Array[Node3D]
var dug_holes: Array = []            # Array[Node3D]
var dumped_piles: Array = []         # Array[Node3D]
var dump_loaded: bool = true
var stretcher_node: Node3D = null
var stretcher_out: bool = false
var heli_landed: bool = false

# Tow / Crane / Helicopter Carry State
var attached_prop: Dictionary = {}   # Reference to a prop dict in `props`
var cable_mesh: MeshInstance3D = null

# --- Ridiculous Physics Props ---
# Each prop: {"node": Node3D, "pos": Vector3, "home": Vector3, "vel": Vector3, "radius": float, "kind": String, "reset_t": float, "extra": Variant}
var props: Array = []
var hydrants: Array = []             # {"node": Node3D, "pos": Vector3, "geyser": Node3D, "timer": float}
var windmills: Array = []            # {"blades": Node3D, "pos": Vector3, "speed": float}
var trampolines: Array = []          # Vector3 positions
var inflatables: Array = []          # {"node": Node3D, "pos": Vector3, "wobble": float}
var fences: Array = []               # {"node": Node3D, "home": Vector3, "broken_t": float}

# --- Duck Parade, Mud Tracks & Rainbow Car Wash ---
var ducks: Array = []                # Array[Node3D]
var ducks_following: bool = false
var duck_trail: Array = []           # Array[Vector3]
var mud_tracks: Array = []           # Pooled: [MeshInstance3D, float life]
var mud_pool: Array = []
var mud_track_t: float = 0.0
var mud_timer: float = 0.0
var rainbow_timer: float = 0.0
var rainbow_mat: StandardMaterial3D = null
var rainbow_orig_mats: Dictionary = {}
var dig_anim_t: float = 0.0
var shove_anim_t: float = 0.0
var mail_anim_t: float = 0.0
var fx_puffs: Array = []             # Pooled: [MeshInstance3D, Vector3 vel, float life, float max_life]
var puff_pool: Array = []
var dust_particles: CPUParticles3D = null
var water_spray_particles: CPUParticles3D = null
var confetti_particles: CPUParticles3D = null
var dust_t: float = 0.0
var prev_jumping: float = 0.0
var fx_root: Node3D = null           # Outside the town, so effects still show in Siren Bay, Moon & Dino worlds

# --- Silly Getaway Car (Police Chase Toy) ---
var getaway_node: Node3D = null
var getaway_angle: float = 0.0
var getaway_active: bool = false


func setup(g, vehicle) -> void:
	game = g
	car = vehicle
	fx_root = Node3D.new()
	fx_root.name = "WorldFX"
	game.add_child(fx_root)
	_build_toy_world()


func _build_toy_world() -> void:
	# 1. Erupting Fire Hydrants (6 street corners)
	var hydrant_spots := [
		Vector3(-5, 0, -5), Vector3(5, 0, 5), Vector3(-17, 0, 17),
		Vector3(17, 0, -17), Vector3(-26, 0, -4), Vector3(26, 0, 4)
	]
	for pos in hydrant_spots:
		var h := Node3D.new()
		h.position = pos
		add_child(h)
		toys.part(h, Vector3(0, 0.55, 0), Vector3(0.55, 1.1, 0.55), "ff3935", 2)
		toys.part(h, Vector3(0, 1.15, 0), Vector3(0.68, 0.25, 0.68), "ffcf44", 1)
		toys.part(h, Vector3(0, 0.72, 0), Vector3(0.85, 0.22, 0.22), "99b7cc", 2)
		var geyser := Node3D.new()
		geyser.visible = false
		h.add_child(geyser)
		toys.part(geyser, Vector3(0, 3.0, 0), Vector3(0.55, 5.2, 0.55), "38bbec", 2)
		toys.part(geyser, Vector3(0, 5.6, 0), Vector3(1.5, 0.85, 1.5), "e0f7ff", 1)
		hydrants.append({"node": h, "pos": pos, "geyser": geyser, "timer": 0.0})

	# 2. Tumbling Cardboard Box Stacks (4 stacks of 4 chunky boxes)
	var stack_spots := [Vector3(-14, 0, 4), Vector3(14, 0, -4), Vector3(4, 0, 18), Vector3(-4, 0, -18)]
	for base in stack_spots:
		for i in 4:
			var bx = base + Vector3((i % 2) * 1.05 - 0.5, 0.5 + (i / 2) * 1.0, 0.0)
			var box_n := Node3D.new()
			box_n.position = bx
			add_child(box_n)
			toys.part(box_n, Vector3.ZERO, Vector3(0.95, 0.95, 0.95), "d99b52")
			toys.part(box_n, Vector3(0, 0.49, 0), Vector3(0.97, 0.06, 0.22), "fff2ce")
			props.append({"node": box_n, "pos": bx, "home": bx, "vel": Vector3.ZERO, "radius": 0.85, "kind": "box", "reset_t": 0.0})

	# 3. Giant Rolling Pumpkins (4)
	var pumpkin_spots := [Vector3(-19, 1.0, -14), Vector3(19, 1.0, 14), Vector3(-8, 1.0, 26), Vector3(8, 1.0, -26)]
	for p in pumpkin_spots:
		var pk := Node3D.new()
		pk.position = p
		add_child(pk)
		toys.part(pk, Vector3.ZERO, Vector3(2.0, 1.75, 2.0), "ff7925", 1)
		toys.part(pk, Vector3(0, 0.95, 0), Vector3(0.28, 0.45, 0.28), "389462", 2)
		props.append({"node": pk, "pos": p, "home": p, "vel": Vector3.ZERO, "radius": 1.25, "kind": "pumpkin", "reset_t": 0.0})

	# 4. Breakable Picket Fences (4)
	var fence_spots := [Vector3(-15, 0, -25), Vector3(15, 0, 25), Vector3(-25, 0, 15), Vector3(25, 0, -15)]
	for fp in fence_spots:
		var fn := Node3D.new()
		fn.position = fp
		add_child(fn)
		for k in 5:
			toys.part(fn, Vector3((k - 2) * 0.65, 0.6, 0), Vector3(0.22, 1.2, 0.16), "fff7db")
		toys.part(fn, Vector3(0, 0.75, 0), Vector3(3.1, 0.18, 0.14), "fff7db")
		fences.append({"node": fn, "home": fp, "broken_t": 0.0})

	# 5. Bouncy Inflatable Pillars (3, clear of parked cars & roads)
	var inf_spots := [Vector3(-4.0, 0, 15.8), Vector3(6, 0, -11), Vector3(24, 0, 0)]
	for ip in inf_spots:
		var inf := Node3D.new()
		inf.position = ip
		add_child(inf)
		toys.part(inf, Vector3(0, 1.4, 0), Vector3(1.5, 2.8, 1.5), "ff66b2", 2)
		toys.part(inf, Vector3(0, 2.9, 0), Vector3(1.7, 1.3, 1.7), "ffcf44", 1)
		inflatables.append({"node": inf, "pos": ip, "wobble": 0.0})

	# 6. Bouncy Trampolines (3)
	trampolines = [Vector3(-11, 0.15, 22), Vector3(11, 0.15, -22), Vector3(-22, 0.15, 0)]
	for tp in trampolines:
		var tr := Node3D.new()
		tr.position = tp
		add_child(tr)
		toys.part(tr, Vector3(0, 0.18, 0), Vector3(4.2, 0.25, 4.2), "9b5de5", 2)
		toys.part(tr, Vector3(0, 0.34, 0), Vector3(3.4, 0.12, 3.4), "6df3c8", 2)

	# 7. Spinning Park Windmills (3)
	var wm_spots := [Vector3(28, 0, 16), Vector3(-28, 0, -16), Vector3(0, 0, -28)]
	for wp in wm_spots:
		var wm := Node3D.new()
		wm.position = wp
		add_child(wm)
		toys.part(wm, Vector3(0, 2.2, 0), Vector3(0.45, 4.4, 0.45), "fff7db", 2)
		var blades := Node3D.new()
		blades.position = Vector3(0, 4.2, 0.35)
		wm.add_child(blades)
		toys.part(blades, Vector3.ZERO, Vector3(3.6, 0.32, 0.12), "ff424b")
		toys.part(blades, Vector3.ZERO, Vector3(0.32, 3.6, 0.12), "ffcf44")
		toys.part(blades, Vector3.ZERO, Vector3(0.5, 0.5, 0.25), "203354", 2)
		windmills.append({"blades": blades, "pos": wp, "speed": 1.6})

	# 8. Park Pond Duck Parade (5 cute yellow ducklings)
	for i in 5:
		var dk := Node3D.new()
		dk.position = Vector3(30 + (i % 3) * 1.2, 0.35, 8 + (i / 3) * 1.2)
		add_child(dk)
		toys.part(dk, Vector3(0, 0.15, 0), Vector3(0.75, 0.55, 0.9), "ffd440", 1)
		toys.part(dk, Vector3(0, 0.52, 0.32), Vector3(0.48, 0.48, 0.48), "ffd440", 1)
		toys.part(dk, Vector3(0, 0.48, 0.62), Vector3(0.28, 0.14, 0.32), "ff7925")
		ducks.append(dk)

	# 9. Tow/Crane Cable Visual
	cable_mesh = toys.part(self, Vector3.ZERO, Vector3(0.14, 1.0, 0.14), "ffcf44", 2)
	cable_mesh.visible = false

	# 10. Pre-allocate FX object pools (zero mid-drive add_child/queue_free churn on Android!)
	for _i in 34:
		var pn: MeshInstance3D = toys.part(fx_root, Vector3.ZERO, Vector3.ONE * 0.35, "e5edf5", 1)
		pn.visible = false
		puff_pool.append(pn)
	for _i in 24:
		var wn: MeshInstance3D = toys.part(self, Vector3.ZERO, Vector3(0.45, 0.45, 0.45), "38bbec", 1)
		wn.visible = false
		water_pool.append(wn)
	for _i in 24:
		var mn: MeshInstance3D = toys.part(self, Vector3.ZERO, Vector3(1.5, 0.04, 0.65), "704224", 0)
		mn.visible = false
		mud_pool.append(mn)

	# 11. Real CPUParticles3D Systems (soft alpha billboard puffs, water mist & 3D confetti!)
	_build_particles()


func _make_particle_quad(col: Color, size: float, use_vertex_col: bool = false) -> QuadMesh:
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = toys.get_soft_circle_tex()
	pm.albedo_color = col
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.vertex_color_use_as_albedo = use_vertex_col
	qm.material = pm
	return qm


func _build_particles() -> void:
	# Continuous biome wheel dust/spray ribbon
	dust_particles = CPUParticles3D.new()
	dust_particles.mesh = _make_particle_quad(Color.WHITE, 0.85, true)
	dust_particles.amount = 28
	dust_particles.lifetime = 0.55
	dust_particles.emitting = false
	dust_particles.local_coords = false
	dust_particles.direction = Vector3(0, 1, 0)
	dust_particles.spread = 45.0
	dust_particles.gravity = Vector3(0, -2.5, 0)
	dust_particles.initial_velocity_min = 1.0
	dust_particles.initial_velocity_max = 2.6
	dust_particles.scale_amount_min = 0.5
	dust_particles.scale_amount_max = 1.25
	dust_particles.color = Color("e5edf5cc")
	fx_root.add_child(dust_particles)

	# Sparkling water cannon mist stream
	water_spray_particles = CPUParticles3D.new()
	water_spray_particles.mesh = _make_particle_quad(Color("8ce6ff"), 0.72, false)
	water_spray_particles.amount = 36
	water_spray_particles.lifetime = 0.72
	water_spray_particles.emitting = false
	water_spray_particles.local_coords = false
	water_spray_particles.direction = Vector3(0, 0.25, 1)
	water_spray_particles.spread = 11.0
	water_spray_particles.gravity = Vector3(0, -12.5, 0)
	water_spray_particles.initial_velocity_min = 15.0
	water_spray_particles.initial_velocity_max = 19.5
	water_spray_particles.scale_amount_min = 0.65
	water_spray_particles.scale_amount_max = 1.3
	fx_root.add_child(water_spray_particles)

	# 3D celebration confetti burst
	confetti_particles = CPUParticles3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.32, 0.08, 0.32)
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = cmat
	confetti_particles.mesh = cm
	confetti_particles.amount = 36
	confetti_particles.lifetime = 1.15
	confetti_particles.one_shot = true
	confetti_particles.explosiveness = 0.92
	confetti_particles.emitting = false
	confetti_particles.local_coords = false
	confetti_particles.direction = Vector3(0, 1, 0)
	confetti_particles.spread = 65.0
	confetti_particles.gravity = Vector3(0, -9.5, 0)
	confetti_particles.initial_velocity_min = 6.5
	confetti_particles.initial_velocity_max = 12.0
	confetti_particles.angular_velocity_min = -360.0
	confetti_particles.angular_velocity_max = 360.0
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("ff424b"), Color("ffd440"), Color("6df3c8"), Color("27b3ff"), Color("ff66b2")])
	confetti_particles.color_initial_ramp = grad
	fx_root.add_child(confetti_particles)


func spawn_confetti_3d(origin: Vector3) -> void:
	if is_instance_valid(confetti_particles):
		confetti_particles.position = origin
		confetti_particles.restart()
		confetti_particles.emitting = true


func reset_vehicle_state() -> void:
	equip_active = false
	heli_landed = false
	if car:
		car.landed = false
	attached_prop = {}
	_restore_rainbow_mats()
	rainbow_timer = 0.0
	mud_timer = 0.0
	dig_anim_t = 0.0
	shove_anim_t = 0.0
	prev_jumping = 0.0
	if car:
		car.anim_state.clear()
	if is_instance_valid(cable_mesh):
		cable_mesh.visible = false
	if is_instance_valid(stretcher_node):
		stretcher_node.queue_free()
		stretcher_node = null
	stretcher_out = false


func clear_ephemeral() -> void:
	for wd in water_drops:
		if is_instance_valid(wd[0]):
			wd[0].visible = false
			water_pool.append(wd[0])
	water_drops.clear()
	for mt in mud_tracks:
		if is_instance_valid(mt[0]):
			mt[0].visible = false
			mud_pool.append(mt[0])
	mud_tracks.clear()
	for pf in fx_puffs:
		if is_instance_valid(pf[0]):
			pf[0].visible = false
			puff_pool.append(pf[0])
	fx_puffs.clear()
	if is_instance_valid(dust_particles): dust_particles.emitting = false
	if is_instance_valid(water_spray_particles): water_spray_particles.emitting = false
	if is_instance_valid(confetti_particles): confetti_particles.emitting = false
	getaway_active = false
	if is_instance_valid(getaway_node):
		getaway_node.queue_free()
		getaway_node = null


func _restore_rainbow_mats() -> void:
	for mesh in rainbow_orig_mats:
		if is_instance_valid(mesh):
			mesh.material_override = rainbow_orig_mats[mesh]
	rainbow_orig_mats.clear()


func reset_all_toys() -> void:
	for p in props:
		p.pos = p.home
		p.vel = Vector3.ZERO
		p.reset_t = 0.0
		if is_instance_valid(p.node):
			p.node.position = p.home
			p.node.rotation = Vector3.ZERO
	for f in fences:
		f.broken_t = 0.0
		if is_instance_valid(f.node):
			f.node.position = f.home
			f.node.rotation = Vector3.ZERO
	for h in hydrants:
		h.timer = 0.0
		h.geyser.visible = false
	for r in roadblocks:
		if is_instance_valid(r): r.queue_free()
	roadblocks.clear()
	for d in dug_holes:
		if is_instance_valid(d): d.queue_free()
	dug_holes.clear()
	for dp in dumped_piles:
		if is_instance_valid(dp): dp.queue_free()
	dumped_piles.clear()
	ducks_following = false
	attached_prop = {}
	if is_instance_valid(cable_mesh): cable_mesh.visible = false
	GameManager.haptic(25)


func equip_label(v_type: String) -> Array:
	# Returns [icon, text] for the Live Toy Equipment button
	if v_type == "fire_truck":
		return ["💧", "Spray ON" if equip_active else "Water!"]
	if v_type == "police_car":
		return ["🚧", "Roadblock!"]
	if v_type == "mail_truck":
		return ["📦", "Deliver Mail!"]
	if v_type == "ambulance":
		return ["❤", "Close" if stretcher_out else "Stretcher!"]
	if v_type == "bulldozer":
		return ["🚜", "Shove!"]
	if v_type == "crane":
		return ["📦", "Drop!" if not attached_prop.is_empty() else "Lift Toy!"]
	if v_type == "tow_truck":
		return ["🪝", "Unhook!" if not attached_prop.is_empty() else "Tow Toy!"]
	if v_type == "excavator":
		return ["⛏", "Dig Hole!"]
	if v_type == "dump_truck":
		return ["⬇", "Dump!" if dump_loaded else "Fill Bed!"]
	if v_type.ends_with("helicopter"):
		if not attached_prop.is_empty():
			return ["📦", "Drop!"]
		return ["🚁", "Take Off!" if heli_landed else "Land / Lift!"]
	return ["✨", "Super Show!"]


func trigger_equipment() -> void:
	if car == null:
		return
	var t: String = car.vehicle_type
	GameManager.haptic(22)

	if t == "fire_truck":
		equip_active = not equip_active
		car.sound("05_duck_quack.wav" if not equip_active else "15_slide_whistle_up.wav")
		return

	if t == "police_car":
		# Drop a striped roadblock behind the police car + spawn silly getaway car!
		var rb := Node3D.new()
		rb.position = car.position - car.transform.basis.z * 3.0
		rb.rotation.y = car.rotation.y
		add_child(rb)
		toys.part(rb, Vector3(0, 0.55, 0), Vector3(3.2, 0.45, 0.25), "ff7925")
		toys.part(rb, Vector3(0, 0.55, 0.02), Vector3(1.1, 0.46, 0.26), "fff7db")
		toys.part(rb, Vector3(-1.2, 0.95, 0), Vector3(0.32, 0.32, 0.32), "ff3935", 1)
		toys.part(rb, Vector3(1.2, 0.95, 0), Vector3(0.32, 0.32, 0.32), "2375ee", 1)
		roadblocks.append(rb)
		if roadblocks.size() > 8:
			var old = roadblocks.pop_front()
			if is_instance_valid(old): old.queue_free()
		_spawn_getaway_car()
		car.play_horn()
		return

	if t == "mail_truck":
		mail_anim_t = 1.0
		car.pulse_squash(-2.8)
		var pkg := Node3D.new()
		pkg.position = car.position + Vector3(0, 0.33, 0) - car.transform.basis.z * 2.4
		add_child(pkg)
		toys.part(pkg, Vector3.ZERO, Vector3(0.95, 0.65, 0.95), "d99b52")
		toys.part(pkg, Vector3(0, 0.34, 0), Vector3(0.97, 0.08, 0.22), "fff2ce")
		dumped_piles.append(pkg)
		if dumped_piles.size() > 14:
			var old_pkg = dumped_piles.pop_front()
			if is_instance_valid(old_pkg): old_pkg.queue_free()
		car.sound("18_magic_sparkle.wav")
		return
	if t == "ambulance":
		stretcher_out = not stretcher_out
		if stretcher_out:
			if is_instance_valid(stretcher_node): stretcher_node.queue_free()
			stretcher_node = Node3D.new()
			car.add_child(stretcher_node)
			stretcher_node.position = Vector3(0, 0.45, -2.7)
			toys.part(stretcher_node, Vector3.ZERO, Vector3(1.1, 0.22, 1.9), "fff7db")
			toys.part(stretcher_node, Vector3(0, 0.16, 0), Vector3(0.9, 0.14, 1.5), "ff424b")
			car.sound("18_magic_sparkle.wav")
		elif is_instance_valid(stretcher_node):
			stretcher_node.queue_free()
			stretcher_node = null
		return

	if t == "bulldozer":
		shove_anim_t = 1.0
		# Big forward shove wave!
		var fwd: Vector3 = car.transform.basis.z
		for p in props:
			if p.pos.distance_to(car.position) < 7.5:
				p.vel = (p.pos - car.position).normalized() * 18.0 + fwd * 8.0
				p.vel.y = 0
		spawn_splash(car.position + fwd * 2.5, "d9a16c", 6)
		car.sound("02_big_air_horn.wav")
		return

	if t in ["crane", "tow_truck"]:
		if not attached_prop.is_empty():
			attached_prop.vel = Vector3(car.velocity.x * 0.6, -2.0, car.velocity.z * 0.6)
			attached_prop = {}
			cable_mesh.visible = false
			car.sound("08_boing_spring.wav")
		else:
			var best = _nearest_prop(car.position, 8.5)
			if not best.is_empty():
				attached_prop = best
				cable_mesh.visible = true
				car.sound("19_robot_beep.wav")
		return

	if t == "excavator":
		dig_anim_t = 1.0
		var spot: Vector3 = car.position + car.transform.basis.z * 3.2
		var hole := Node3D.new()
		hole.position = Vector3(spot.x, 0.08, spot.z)
		add_child(hole)
		toys.part(hole, Vector3.ZERO, Vector3(2.8, 0.14, 2.8), "4a3122", 2)
		toys.part(hole, Vector3(1.5, 0.45, 0), Vector3(1.4, 0.85, 1.4), "8d5b34", 1)
		dug_holes.append(hole)
		if dug_holes.size() > 12:
			var old_h = dug_holes.pop_front()
			if is_instance_valid(old_h): old_h.queue_free()
		spawn_splash(spot, "8d5b34", 6)
		car.sound("16_tuba_oompah.wav")
		return

	if t == "dump_truck":
		if dump_loaded:
			var spot: Vector3 = car.position - car.transform.basis.z * 2.8
			var pile := Node3D.new()
			pile.position = Vector3(spot.x, 0.4, spot.z)
			add_child(pile)
			for i in 5:
				toys.part(pile, Vector3(cos(i * 1.3) * 0.7, (i % 2) * 0.35, sin(i * 1.3) * 0.7), Vector3(0.8, 0.65, 0.8), ["edb345", "d99b52", "ab663d"][i % 3], 1)
			dumped_piles.append(pile)
			if dumped_piles.size() > 10:
				var old_p = dumped_piles.pop_front()
				if is_instance_valid(old_p): old_p.queue_free()
			dump_loaded = false
			car.sound("08_boing_spring.wav")
		else:
			dump_loaded = true
			car.sound("18_magic_sparkle.wav")
		return

	if t in ["custom_truck", "safari_jeep", "moon_rover", "space_shuttle"]:
		mail_anim_t = 1.0 # Also fires the Super-Truck's roof gadget
		car.pulse_squash(-3.8)
		car.sound("18_magic_sparkle.wav")
		spawn_confetti_3d(car.position + Vector3(0, 2.6, 0))
		return

	if t.ends_with("helicopter"):
		if not attached_prop.is_empty():
			attached_prop.vel = Vector3(car.velocity.x * 0.5, -2.5, car.velocity.z * 0.5)
			attached_prop = {}
			cable_mesh.visible = false
			car.sound("08_boing_spring.wav")
			return
		var best = _nearest_prop(car.position, 7.5)
		if not heli_landed and not best.is_empty():
			attached_prop = best
			cable_mesh.visible = true
			car.sound("19_robot_beep.wav")
		else:
			heli_landed = not heli_landed
			car.landed = heli_landed
			car.sound("15_slide_whistle_up.wav")


func on_horn_honked() -> void:
	# Honking near the pond toggles the 5-duckling parade!
	if car and car.position.distance_to(Vector3(31, 0, 10)) < 14.0:
		ducks_following = not ducks_following
		if ducks_following:
			car.sound("05_duck_quack.wav")
			GameManager.haptic(20)
	elif ducks_following:
		ducks_following = false


func trigger_rainbow_wash() -> void:
	rainbow_timer = 15.0
	if rainbow_mat == null:
		rainbow_mat = StandardMaterial3D.new()
		rainbow_mat.roughness = 0.55
	if car and is_instance_valid(car.model) and rainbow_orig_mats.is_empty():
		for child in car.model.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D:
				rainbow_orig_mats[child] = child.material_override
				child.material_override = rainbow_mat
	GameManager.haptic(25)


func trigger_mud_tracks() -> void:
	mud_timer = 6.5


func _spawn_getaway_car() -> void:
	if is_instance_valid(getaway_node):
		getaway_active = true
		return
	getaway_node = Node3D.new()
	add_child(getaway_node)
	toys.truck(getaway_node, "police_car", {"body": "ff66b2", "trim": "ffcf44"})
	getaway_angle = 0.0
	getaway_active = true


func _nearest_prop(origin: Vector3, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_d
	for p in props:
		var d := Vector2(origin.x - p.pos.x, origin.z - p.pos.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best


func _acquire_puff(origin: Vector3, scale_v: Vector3, color: String) -> MeshInstance3D:
	var puff: MeshInstance3D
	if not puff_pool.is_empty():
		puff = puff_pool.pop_back()
	elif not fx_puffs.is_empty():
		puff = fx_puffs.pop_front()[0]
	else:
		puff = toys.part(fx_root, origin, scale_v, color, 1)
	puff.position = origin
	puff.scale = scale_v
	puff.material_override = toys.get_mat(color)
	puff.visible = true
	return puff


func spawn_splash(origin: Vector3, color: String, count: int = 5) -> void:
	for i in count:
		var ang := i * TAU / maxf(1.0, float(count)) + randf_range(-0.3, 0.3)
		var spd := randf_range(2.2, 4.8)
		var puff: MeshInstance3D = _acquire_puff(origin + Vector3(0, 0.35, 0), Vector3.ONE * randf_range(0.32, 0.54), color)
		fx_puffs.append([puff, Vector3(cos(ang) * spd, randf_range(2.6, 4.6), sin(ang) * spd), 0.55, 0.55])


func tick_fx(dt: float) -> void:
	if car == null:
		return
	dig_anim_t = maxf(0.0, dig_anim_t - dt * 1.6)
	shove_anim_t = maxf(0.0, shove_anim_t - dt * 2.2)
	mail_anim_t = maxf(0.0, mail_anim_t - dt * 1.8)
	if game and game.mode == 4 and game.stage == "drive":
		_tick_shared_fx(dt) # HarborWorld owns the boats' spray / mail / tow animation state
		return
	car.anim_state["spray"] = equip_active and car.vehicle_type == "fire_truck"
	car.anim_state["dumped"] = (not dump_loaded) and car.vehicle_type == "dump_truck"
	car.anim_state["dig"] = dig_anim_t
	car.anim_state["shove"] = shove_anim_t
	car.anim_state["mail"] = mail_anim_t
	car.anim_state["stretcher"] = stretcher_out and car.vehicle_type == "ambulance"
	car.anim_state["towing"] = (not attached_prop.is_empty()) and (car.vehicle_type in ["tow_truck", "crane"])

	_tick_shared_fx(dt)


func _tick_shared_fx(dt: float) -> void:
	# Landing splash ring after jumping a ramp or trampoline
	if prev_jumping > 0.0 and car.jumping <= 0.0 and not car.flight:
		spawn_splash(car.position, "eef7ff", 6)
		spawn_confetti_3d(car.position + Vector3(0, 1.5, 0))
	prev_jumping = car.jumping

	# Drive continuous CPUParticles3D wheel dust & water mist!
	if is_instance_valid(dust_particles):
		var moving_ground: bool = (not car.flight and car.jumping <= 0.0 and car.velocity.length() > 3.0)
		dust_particles.emitting = moving_ground
		if moving_ground:
			dust_particles.position = car.position - car.transform.basis.z * 1.65 + Vector3(0, 0.28, 0)
			var dcol := "e5edf5"
			if game and game.weather == 1: dcol = "b2e6ff"
			elif game and game.weather == 2: dcol = "ffffff"
			elif mud_timer > 0.0: dcol = "8d5b34"
			elif game and game.zones:
				match str(game.zones.get_zone_at(car.position).id):
					"quarry": dcol = "d9a16c"
					"beach": dcol = "f5d782"
					"mountains": dcol = "eef7ff"
					"farm": dcol = "c8a96e"
					"forest": dcol = "6db86a"
			dust_particles.color = Color(dcol + "cc")
	if is_instance_valid(water_spray_particles):
		var spraying: bool = (equip_active and car.vehicle_type == "fire_truck")
		water_spray_particles.emitting = spraying
		if spraying:
			water_spray_particles.position = car.position + Vector3(0, 2.45, 0) + car.transform.basis.z * 1.4
			water_spray_particles.rotation.y = car.rotation.y

	# Biome-colored wheel dust puffs & weather spray behind rear wheels (pooled!)
	if not car.flight and car.jumping <= 0.0 and car.velocity.length() > 3.2:
		dust_t -= dt
		if dust_t <= 0.0:
			dust_t = 0.095
			var col := "d9e2ec"
			if game and game.weather == 1:
				col = "b2e6ff"
			elif game and game.weather == 2:
				col = "ffffff"
			elif mud_timer > 0.0:
				col = "8d5b34"
			elif game and game.zones:
				var zid: String = game.zones.get_zone_at(car.position).id
				match zid:
					"quarry": col = "d9a16c"
					"beach": col = "f5d782"
					"mountains": col = "eef7ff"
					"farm": col = "c8a96e"
					"forest": col = "6db86a"
					_: col = "e5edf5"
			var side: float = -0.75 if (fx_puffs.size() % 2 == 0) else 0.75
			var rear: Vector3 = car.position - car.transform.basis.z * 1.65 + car.transform.basis.x * side + Vector3(0, 0.25, 0)
			var puff: MeshInstance3D = _acquire_puff(rear, Vector3.ONE * 0.36, col)
			var pvel: Vector3 = -car.velocity * 0.15 + Vector3(randf_range(-0.6, 0.6), randf_range(0.9, 1.8), randf_range(-0.6, 0.6))
			fx_puffs.append([puff, pvel, 0.45, 0.45])

	for i in range(fx_puffs.size() - 1, -1, -1):
		var pf = fx_puffs[i]
		var node: MeshInstance3D = pf[0]
		pf[2] -= dt
		if not is_instance_valid(node) or pf[2] <= 0.0:
			if is_instance_valid(node):
				node.visible = false
				puff_pool.append(node)
			fx_puffs.remove_at(i)
			continue
		pf[1].y -= 6.5 * dt
		node.position += pf[1] * dt
		node.position.y = maxf(0.12, node.position.y)
		var ratio: float = pf[2] / pf[3]
		var s := lerpf(0.05, 0.52, sin(ratio * PI))
		node.scale = Vector3.ONE * s


func tick(dt: float, clock: float) -> void:
	if car == null:
		return

	# 1. Sync helicopter landing state cleanly with VehicleController
	if car.flight:
		car.landed = heli_landed

	# 2. Fire Truck Continuous Water Cannon (pooled!)
	if equip_active and car.vehicle_type == "fire_truck":
		water_spawn_t -= dt
		if water_spawn_t <= 0.0:
			water_spawn_t = 0.055
			var drop: MeshInstance3D
			if not water_pool.is_empty():
				drop = water_pool.pop_back()
			elif not water_drops.is_empty():
				drop = water_drops.pop_front()[0]
			else:
				drop = toys.part(self, Vector3.ZERO, Vector3(0.45, 0.45, 0.45), "38bbec", 1)
			drop.position = car.position + Vector3(0, 2.2, 0) + car.transform.basis.z * 1.6
			drop.visible = true
			var vel: Vector3 = car.transform.basis.z * 18.0 + Vector3(randf_range(-1.5, 1.5), 3.6, randf_range(-1.5, 1.5))
			water_drops.append([drop, vel, 0.85])

	for i in range(water_drops.size() - 1, -1, -1):
		var wd = water_drops[i]
		var node: MeshInstance3D = wd[0]
		wd[1].y -= 13.0 * dt
		node.position += wd[1] * dt
		wd[2] -= dt
		for wm in windmills:
			if node.position.distance_to(wm.pos + Vector3(0, 3.0, 0)) < 3.5:
				wm.speed = 18.0
		for h in hydrants:
			if node.position.distance_to(h.pos + Vector3(0, 1.0, 0)) < 2.2:
				h.timer = 6.0
				h.geyser.visible = true
		for p in props:
			if node.position.distance_to(p.pos) < p.radius + 1.2:
				p.vel += Vector3(wd[1].x, 0, wd[1].z) * 0.45
		if wd[2] <= 0.0 or node.position.y < 0.0:
			node.visible = false
			water_pool.append(node)
			water_drops.remove_at(i)

	# 3. Windmills spin
	for wm in windmills:
		if car.flight and car.position.distance_to(wm.pos) < 8.0:
			wm.speed = maxf(wm.speed, 14.0)
		wm.blades.rotation.z += wm.speed * dt
		wm.speed = lerpf(wm.speed, 1.6, dt * 0.8)

	# 4. Erupting Fire Hydrants
	for h in hydrants:
		if not car.flight and car.position.distance_to(h.pos) < 2.3 and h.timer <= 0.0:
			h.timer = 6.0
			h.geyser.visible = true
			car.sound("15_slide_whistle_up.wav")
			GameManager.haptic(25)
		if h.timer > 0.0:
			h.timer = maxf(0.0, h.timer - dt)
			h.geyser.scale.y = 0.85 + sin(clock * 18.0) * 0.25
			if h.timer == 0.0:
				h.geyser.visible = false

	# 5. Physics Props (Boxes & Pumpkins) + Attached Tow/Crane/Chopper Carry (never disappears!)
	for p in props:
		p.node.visible = true
		p.node.scale = Vector3.ONE
		if attached_prop == p:
			var sway := Vector3(sin(clock * 4.0) * 0.18, 0.0, cos(clock * 3.5) * 0.18)
			if car.vehicle_type == "tow_truck":
				var target_p: Vector3 = car.position - car.transform.basis.z * 4.5
				p.pos = p.pos.lerp(Vector3(target_p.x, p.home.y, target_p.z), minf(1.0, dt * 7.0))
			elif car.vehicle_type == "crane":
				p.pos = p.pos.lerp(car.position + Vector3(0, 4.0, 0) - car.transform.basis.z * 2.4 + sway, minf(1.0, dt * 8.0))
			else: # Helicopter airlift: hangs clearly below the chopper
				p.pos = p.pos.lerp(car.position + Vector3(0, 2.8, 0) + sway, minf(1.0, dt * 8.0))
			p.vel = Vector3.ZERO
			p.node.position = p.pos
			continue

		if not car.flight and p.pos.y <= p.home.y + 0.6 and car.position.distance_to(p.pos) < p.radius + 1.65:
			var push = p.pos - car.position
			push.y = 0
			if push.length() < 0.05: push = Vector3.RIGHT
			var mult := 2.4 if car.vehicle_type == "bulldozer" else 1.5
			p.vel = push.normalized() * maxf(10.0, car.velocity.length() * mult)
			car.sound("08_boing_spring.wav")
			GameManager.haptic(15)

		# Toys at rest need no physics
		if p.vel == Vector3.ZERO and p.pos.y <= p.home.y and p.get("still", false):
			continue
		p["still"] = p.vel == Vector3.ZERO and p.pos.y <= p.home.y
		# Smooth gravity when dropped from Crane or Helicopter so it lands gently instead of vanishing/floating
		if p.pos.y > p.home.y:
			p.vel.y -= 18.0 * dt
		p.pos += p.vel * dt
		if p.pos.y <= p.home.y:
			p.pos.y = p.home.y
			if p.vel.y < -3.0:
				p.vel.y = -p.vel.y * 0.35
			else:
				p.vel.y = 0.0
		p.vel.x = move_toward(p.vel.x, 0.0, dt * 9.0)
		p.vel.z = move_toward(p.vel.z, 0.0, dt * 9.0)
		if p.pos.y <= p.home.y + 1.5 and game and game.district:
			var resolved: Array = game.district.resolve_circle(p.pos, p.vel, p.radius)
			p.pos = resolved[0]
			p.vel = resolved[1]
		p.pos.x = clampf(p.pos.x, -41.0, 131.0)
		p.pos.z = clampf(p.pos.z, -41.0, 131.0)
		p.node.position = p.pos
		if Vector2(p.vel.x, p.vel.z).length() > 0.4:
			p.node.rotation.x += p.vel.z * dt * 0.8
			p.node.rotation.z -= p.vel.x * dt * 0.8

	# Update 3D cable visual
	if not attached_prop.is_empty() and is_instance_valid(cable_mesh):
		var a: Vector3 = car.position + Vector3(0, 5.2 if car.flight else 2.2, 0)
		var b: Vector3 = attached_prop.pos
		var diff := b - a
		cable_mesh.position = (a + b) * 0.5
		cable_mesh.scale = Vector3(0.14, maxf(0.2, diff.length()), 0.14)
		if diff.length() > 0.05:
			cable_mesh.quaternion = Quaternion(Vector3.UP, diff.normalized())
		cable_mesh.visible = true

	# 6. Breakable Fences
	for f in fences:
		if f.broken_t > 0.0:
			f.broken_t = maxf(0.0, f.broken_t - dt)
			if f.broken_t == 0.0:
				f.node.position = f.home
				f.node.rotation = Vector3.ZERO
		elif not car.flight and car.position.distance_to(f.home) < 2.6:
			f.broken_t = 12.0
			f.node.rotation.x = PI * 0.48
			f.node.position.y = 0.2
			car.sound("03_awooga.wav")
			GameManager.haptic(20)

	# 7. Bouncy Inflatables
	for inf in inflatables:
		if not car.flight and car.position.distance_to(inf.pos) < 2.5 and inf.wobble <= 0.0:
			inf.wobble = 1.2
			var away = (car.position - inf.pos)
			away.y = 0
			if away.length() < 0.05: away = Vector3.RIGHT
			car.kick = away.normalized() * 9.5
			car.bump = 0.34
			car.sound("08_boing_spring.wav")
			GameManager.haptic(25)
		if inf.wobble > 0.0:
			inf.wobble = maxf(0.0, inf.wobble - dt)
			inf.node.rotation.z = sin(clock * 22.0) * 0.35 * inf.wobble

	# 8. Trampolines
	if not car.flight:
		for tp in trampolines:
			if car.position.distance_to(tp) < 2.6 and car.jumping <= 0.0:
				car.jumping = 1.0
				car.pulse_squash(-4.5)
				car.sound("08_boing_spring.wav")
				GameManager.haptic(30)

	# 9. Duck Parade
	if ducks_following:
		if duck_trail.is_empty() or car.position.distance_to(duck_trail.back()) > 0.9:
			duck_trail.append(car.position)
		while duck_trail.size() > 36:
			duck_trail.pop_front()
		for i in ducks.size():
			var idx := maxi(0, duck_trail.size() - 1 - (i + 1) * 4)
			var goal: Vector3 = duck_trail[idx]
			var dk: Node3D = ducks[i]
			var d := goal - dk.position
			d.y = 0
			if d.length() > 0.4:
				dk.position += d.limit_length(dt * 11.0)
				dk.rotation.y = atan2(d.x, d.z)
			dk.position.y = 0.35 + absf(sin(clock * 12.0 + i)) * 0.25
	else:
		for i in ducks.size():
			var dk: Node3D = ducks[i]
			dk.position.y = 0.35 + sin(clock * 3.0 + i) * 0.08

	# 10. Mud Tire Tracks (pooled!)
	if mud_timer > 0.0 and not car.flight:
		mud_timer = maxf(0.0, mud_timer - dt)
		mud_track_t -= dt
		if mud_track_t <= 0.0 and car.velocity.length() > 1.5:
			mud_track_t = 0.14
			var tr: MeshInstance3D
			if not mud_pool.is_empty():
				tr = mud_pool.pop_back()
			elif not mud_tracks.is_empty():
				tr = mud_tracks.pop_front()[0]
			else:
				tr = toys.part(self, Vector3.ZERO, Vector3(1.5, 0.04, 0.65), "704224")
			tr.position = Vector3(car.position.x, 0.07, car.position.z)
			tr.rotation.y = car.rotation.y
			tr.visible = true
			mud_tracks.append([tr, 4.5])
	for i in range(mud_tracks.size() - 1, -1, -1):
		mud_tracks[i][1] -= dt
		if mud_tracks[i][1] <= 0.0:
			mud_tracks[i][0].visible = false
			mud_pool.append(mud_tracks[i][0])
			mud_tracks.remove_at(i)

	# 11. Rainbow Car Wash Shimmer (15 seconds, zero per-frame material leaks!)
	if rainbow_timer > 0.0:
		rainbow_timer = maxf(0.0, rainbow_timer - dt)
		if rainbow_mat != null:
			rainbow_mat.albedo_color = Color.from_hsv(fposmod(clock * 0.8, 1.0), 0.78, 1.0)
		if rainbow_timer == 0.0:
			_restore_rainbow_mats()

	# 12. Silly Getaway Car loop (follows actual +-22 Downtown perimeter roads cleanly)
	if getaway_active and is_instance_valid(getaway_node):
		getaway_angle = fposmod(getaway_angle + dt * 11.0, 176.0)
		var seg := getaway_angle
		var next_p := Vector3.ZERO
		if seg < 44.0:
			next_p = Vector3(-22.0 + seg, 0.0, -22.0)
		elif seg < 88.0:
			next_p = Vector3(22.0, 0.0, -22.0 + (seg - 44.0))
		elif seg < 132.0:
			next_p = Vector3(22.0 - (seg - 88.0), 0.0, 22.0)
		else:
			next_p = Vector3(-22.0, 0.0, 22.0 - (seg - 132.0))
		var dir := next_p - getaway_node.position
		if dir.length() > 0.01:
			getaway_node.rotation.y = atan2(dir.x, dir.z)
		getaway_node.position = next_p
