extends RefCounted

## Siren City 4.0 — Build-a-Super-Truck 3D Sculptor, Live Animator & Dynamic GP Stat Compiler
## Builds a richly detailed 3D custom vehicle from any combination of:
##   chassis (6) x wheels (6) x roof (6) x bumper (5) x tail (5) x paint (10) x accent (8)
## and computes real dynamic Speed/Accel/Handling/Weight stats + Signature Passives!

var catalog: Dictionary = {}


func load_catalog() -> Dictionary:
	if not catalog.is_empty():
		return catalog
	if FileAccess.file_exists("res://data/custom_truck_parts.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/custom_truck_parts.json"))
		if parsed is Dictionary:
			catalog = parsed
	return catalog


func default_recipe(slot_idx: int = 0) -> Dictionary:
	match slot_idx % 3:
		1:
			return {
				"name": "Rocket Racer",
				"chassis": "race_wedge", "wheels": "sport_slicks", "roof": "jet_booster",
				"bumper": "rainbow_horns", "tail": "spoiler_wing", "paint": "2563eb", "accent": "ffd440"
			}
		2:
			return {
				"name": "Dino Chomper",
				"chassis": "monster_cab", "wheels": "monster_tires", "roof": "disco_bar",
				"bumper": "dino_chomp", "tail": "bubble_cannon", "paint": "22c55e", "accent": "ff66b2"
			}
		_:
			return {
				"name": "Super Rescue",
				"chassis": "fire_rig", "wheels": "monster_tires", "roof": "fire_ladder",
				"bumper": "dozer_blade", "tail": "twin_turbos", "paint": "ff3b30", "accent": "ffd440"
			}


func _find_part(cat_key: String, pid: String) -> Dictionary:
	load_catalog()
	for entry in catalog.get(cat_key, []):
		if str(entry.get("id", "")) == pid:
			return entry
	var arr: Array = catalog.get(cat_key, [])
	return arr[0] if not arr.is_empty() else {}


func compute_gp_profile(recipe: Dictionary) -> Dictionary:
	var ch: Dictionary = _find_part("chassis", str(recipe.get("chassis", "fire_rig")))
	var wh: Dictionary = _find_part("wheels", str(recipe.get("wheels", "monster_tires")))
	var rf: Dictionary = _find_part("roof", str(recipe.get("roof", "fire_ladder")))
	var bm: Dictionary = _find_part("bumper", str(recipe.get("bumper", "dozer_blade")))
	var tl: Dictionary = _find_part("tail", str(recipe.get("tail", "twin_turbos")))

	var spd: int = clampi(3 + int(ch.get("spd", 0)) + int(wh.get("spd", 0)) + int(bm.get("spd", 0)) + int(tl.get("spd", 0)), 1, 5)
	var acc: int = clampi(3 + int(ch.get("acc", 0)) + int(wh.get("acc", 0)) + int(bm.get("acc", 0)) + int(tl.get("acc", 0)), 1, 5)
	var hnd: int = clampi(3 + int(ch.get("hnd", 0)) + int(wh.get("hnd", 0)) + int(bm.get("hnd", 0)) + int(tl.get("hnd", 0)), 1, 5)
	var wgt: int = clampi(3 + int(ch.get("wgt", 0)) + int(wh.get("wgt", 0)) + int(bm.get("wgt", 0)) + int(tl.get("wgt", 0)), 1, 5)
	return {
		"speed": spd,
		"accel": acc,
		"handling": hnd,
		"weight": wgt,
		"affinity": str(rf.get("affinity", "turbo")),
		"passive_id": str(rf.get("passive_id", "hose_boost")),
		"passive_name": str(rf.get("passive_name", "Super Builder")),
		"passive_desc": str(rf.get("passive_desc", "Custom built Super-Truck!")),
	}


func build_3d(toys, p: Node3D, recipe: Dictionary) -> void:
	var ch_id: String = str(recipe.get("chassis", "fire_rig"))
	var wh_id: String = str(recipe.get("wheels", "monster_tires"))
	var rf_id: String = str(recipe.get("roof", "fire_ladder"))
	var bm_id: String = str(recipe.get("bumper", "dozer_blade"))
	var tl_id: String = str(recipe.get("tail", "twin_turbos"))
	var c: String = str(recipe.get("paint", "ff3b30"))
	var acc: String = str(recipe.get("accent", "ffd440"))
	var ink: String = "1c3153"
	var glass: String = "7ae1ff"
	var chrome: String = "dbe7f4"
	var white: String = "fff7e9"

	# Lift body slightly for Monster Tires / Mega Springs / Hover Skids!
	var lift_y: float = 0.28 if wh_id in ["monster_tires", "spring_wheels"] else (0.16 if wh_id == "hover_skids" else 0.0)
	var body := Node3D.new()
	body.name = "CustomBody"
	body.position.y = lift_y
	p.add_child(body)

	# 1. SCULPTED CHASSIS BODY (6 Unique Silhouettes!)
	var roof_y: float = 2.08
	var cab_z: float = 0.72
	match ch_id:
		"monster_cab":
			toys.part(body, Vector3(0, 0.72, 0.0), Vector3(2.04, 0.66, 3.85), c)
			toys.part(body, Vector3(0, 1.06, 0.0), Vector3(2.10, 0.14, 3.65), acc) # Bold side stripe!
			toys.part(body, Vector3(0, 1.56, 0.45), Vector3(1.78, 1.05, 1.72), ink)
			toys.part(body, Vector3(0, 1.62, 1.32), Vector3(1.56, 0.56, 0.06), glass)
			toys.part(body, Vector3(0, 2.08, 0.45), Vector3(1.88, 0.16, 1.82), c)
			# Pickup bed rails & roll-bar!
			for s in [-1, 1]:
				toys.part(body, Vector3(s * 0.92, 1.18, -1.12), Vector3(0.18, 0.48, 1.48), c)
				toys.rod(body, Vector3(s * 0.76, 1.25, -0.45), Vector3(s * 0.65, 2.02, -0.45), 0.14, chrome)
			toys.rod(body, Vector3(-0.65, 2.02, -0.45), Vector3(0.65, 2.02, -0.45), 0.14, chrome)
			roof_y = 2.16
			cab_z = 0.45
		"mail_van":
			toys.part(body, Vector3(0, 0.65, 0.0), Vector3(1.88, 0.56, 3.76), c)
			toys.part(body, Vector3(0, 1.52, -0.25), Vector3(1.86, 1.42, 3.05), c)
			toys.part(body, Vector3(0, 1.04, -0.25), Vector3(1.92, 0.22, 3.12), acc)
			toys.part(body, Vector3(0, 1.68, 1.29), Vector3(1.58, 0.62, 0.07), glass)
			toys.part(body, Vector3(0, 0.96, 1.52), Vector3(1.76, 0.52, 0.72), c)
			toys.part(body, Vector3(0, 2.26, -0.25), Vector3(1.92, 0.14, 3.10), white)
			roof_y = 2.34
			cab_z = 0.10
		"dozer_armored":
			toys.part(body, Vector3(0, 0.74, 0.0), Vector3(2.14, 0.78, 3.75), c)
			toys.part(body, Vector3(0, 1.18, 1.05), Vector3(1.58, 0.54, 1.42), acc) # Armored engine hood
			toys.part(body, Vector3(0, 1.66, -0.35), Vector3(1.84, 1.14, 1.72), ink)
			toys.part(body, Vector3(0, 1.72, 0.52), Vector3(1.60, 0.58, 0.06), glass)
			toys.part(body, Vector3(0, 2.24, -0.35), Vector3(1.98, 0.18, 1.84), c)
			roof_y = 2.33
			cab_z = -0.35
		"race_wedge":
			toys.part(body, Vector3(0, 0.54, 0.0), Vector3(2.06, 0.46, 4.10), c)
			var nose: MeshInstance3D = toys.part(body, Vector3(0, 0.72, 1.28), Vector3(1.84, 0.36, 1.45), c)
			nose.rotation.x = 0.16
			toys.part(body, Vector3(0, 0.80, 0.0), Vector3(0.48, 0.14, 3.92), acc) # Center racing stripe!
			toys.part(body, Vector3(0, 1.16, -0.15), Vector3(1.56, 0.76, 1.75), ink)
			toys.part(body, Vector3(0, 1.22, 0.74), Vector3(1.38, 0.44, 0.06), glass)
			toys.part(body, Vector3(0, 1.56, -0.15), Vector3(1.64, 0.14, 1.78), c)
			for s in [-1, 1]:
				toys.part(body, Vector3(s * 1.04, 0.64, -0.35), Vector3(0.24, 0.34, 1.65), acc) # Side aero pods
			roof_y = 1.64
			cab_z = -0.15
		"boat_hull":
			toys.part(body, Vector3(0, 0.58, -0.15), Vector3(2.12, 0.64, 3.65), c, 1)
			toys.part(body, Vector3(0, 0.64, 1.78), Vector3(1.62, 0.56, 1.25), c, 1) # Sculpted V-bow
			toys.part(body, Vector3(0, 0.90, 0.0), Vector3(2.18, 0.16, 3.72), acc)
			toys.part(body, Vector3(0, 1.44, 0.18), Vector3(1.62, 0.92, 1.78), white)
			toys.part(body, Vector3(0, 1.54, 1.09), Vector3(1.42, 0.48, 0.06), glass)
			toys.part(body, Vector3(0, 1.92, 0.18), Vector3(1.74, 0.16, 1.88), c)
			roof_y = 2.00
			cab_z = 0.18
		_: # "fire_rig"
			toys.part(body, Vector3(0, 0.66, 0.0), Vector3(1.94, 0.64, 3.92), c)
			toys.part(body, Vector3(0, 1.48, -0.96), Vector3(1.94, 1.22, 1.96), c)
			toys.part(body, Vector3(0, 1.04, 0.0), Vector3(2.00, 0.18, 3.96), acc)
			toys.part(body, Vector3(0, 1.50, 0.92), Vector3(1.74, 1.06, 1.66), ink)
			toys.part(body, Vector3(0, 1.58, 1.76), Vector3(1.54, 0.54, 0.06), glass)
			toys.part(body, Vector3(0, 2.04, 0.92), Vector3(1.88, 0.16, 1.76), c)
			for s in [-1, 1]:
				for ri in 3:
					toys.part(body, Vector3(s * 0.99, 1.24 + float(ri) * 0.22, -0.96), Vector3(0.06, 0.16, 1.46), chrome)
			roof_y = 2.14
			cab_z = 0.85

	# Expressive Round Glowing Headlights & Taillights on EVERY Custom Chassis!
	for s in [-1, 1]:
		var hl: MeshInstance3D = toys.part(body, Vector3(s * 0.66, 0.72, 1.96), Vector3(0.36, 0.36, 0.12), "fff5b3", 1)
		hl.set_meta("headlight", true)
		hl.set_meta("hl_base", Vector3(0.36, 0.36, 0.12))
		hl.set_meta("finish", "emissive_lamp")
		var tl_m: MeshInstance3D = toys.part(body, Vector3(s * 0.68, 0.74, -1.96), Vector3(0.34, 0.24, 0.10), "ff424b")
		tl_m.set_meta("finish", "emissive_lamp")

	# 2. DRIVE / WHEELS SYSTEM (6 Distinct 3D Under-Rigs!)
	match wh_id:
		"monster_tires":
			for az in [-1.26, 1.26]:
				toys.wheel(p, 1.18, az, 0.74, acc, az > 0.0)
			# Heavy chrome axle bars!
			for az in [-1.26, 1.26]:
				toys.part(p, Vector3(0, 0.74, az), Vector3(2.15, 0.20, 0.20), chrome, 2).rotation.z = PI * 0.5
		"sport_slicks":
			for az in [-1.24, 1.24]:
				toys.wheel(p, 1.06, az, 0.50, "ffd440", az > 0.0)
		"tank_treads":
			for s in [-1, 1]:
				toys.part(p, Vector3(s * 1.08, 0.42, 0.0), Vector3(0.48, 0.68, 3.65), ink)
				for ti in 5:
					var tz: float = -1.35 + float(ti) * 0.68
					var roller: MeshInstance3D = toys.part(p, Vector3(s * 1.14, 0.42, tz), Vector3(0.54, 0.52, 0.52), acc, 2)
					roller.rotation.z = PI * 0.5
					roller.set_meta("hub", true)
					roller.set_meta("hub_side", float(s))
		"hover_skids":
			for s in [-1, 1]:
				var pod: MeshInstance3D = toys.part(p, Vector3(s * 1.12, 0.26, 0.0), Vector3(0.38, 0.28, 3.72), ink)
				var glow: MeshInstance3D = toys.part(p, Vector3(s * 1.12, 0.12, 0.0), Vector3(0.44, 0.14, 3.55), "6df3c8")
				glow.set_meta("finish", "emissive_lamp")
				for hi in [-1.15, 1.15]:
					var thr: MeshInstance3D = toys.part(p, Vector3(s * 1.12, 0.18, hi), Vector3(0.62, 0.20, 0.62), "72e1ff", 2)
					thr.set_meta("finish", "emissive_lamp")
		"spring_wheels":
			for az in [-1.24, 1.24]:
				toys.wheel(p, 1.06, az, 0.54, chrome, az > 0.0)
				for s in [-1, 1]:
					for ci in 3:
						toys.part(p, Vector3(s * 0.88, 0.58 + float(ci) * 0.14, az), Vector3(0.32, 0.08, 0.32), "ff424b", 2)
		"boat_pontoons":
			for s in [-1, 1]:
				var pn: MeshInstance3D = toys.part(p, Vector3(s * 1.22, 0.34, 0.0), Vector3(0.62, 0.54, 4.15), "22d3ee", 2)
				pn.rotation.x = PI * 0.5
				var strip: MeshInstance3D = toys.part(p, Vector3(s * 1.22, 0.54, 0.0), Vector3(0.66, 0.12, 3.65), acc)
				strip.set_meta("finish", "emissive_lamp")
			# Hidden small land wheels tucked neatly inside for smooth road roll!
			for az in [-1.1, 1.1]:
				toys.wheel(p, 0.72, az, 0.36, chrome, az > 0.0)

	# 3. INTERACTIVE ANIMATED ROOF SUPER-GADGET (6 Distinct Animated Rigs!)
	match rf_id:
		"fire_ladder":
			toys.part(body, Vector3(0, roof_y + 0.12, -0.95), Vector3(1.18, 0.24, 1.18), chrome, 2)
			var ladder := Node3D.new()
			ladder.name = "LadderPivot"
			ladder.position = Vector3(0, roof_y + 0.30, -0.95)
			body.add_child(ladder)
			for s in [-1, 1]:
				toys.part(ladder, Vector3(s * 0.46, 0.0, 1.35), Vector3(0.14, 0.18, 4.10), white)
			for i in 9:
				toys.part(ladder, Vector3(0, 0.01, -0.45 + float(i) * 0.44), Vector3(0.92, 0.10, 0.10), white)
			toys.part(ladder, Vector3(0, 0.18, 3.35), Vector3(0.28, 0.24, 0.50), acc, 2).rotation.x = PI * 0.5
		"mega_crane":
			var boom := Node3D.new()
			boom.name = "BoomPivot"
			boom.position = Vector3(0, roof_y + 0.10, -0.55)
			body.add_child(boom)
			var b_tip := Vector3(0, 1.85, -2.10)
			toys.rod(boom, Vector3(-0.32, 0, 0), b_tip, 0.26, "ffd440")
			toys.rod(boom, Vector3(0.32, 0, 0), b_tip, 0.26, "ffd440")
			var hook := Node3D.new()
			hook.name = "HookSwing"
			hook.position = b_tip
			boom.add_child(hook)
			toys.rod(hook, Vector3.ZERO, Vector3(0, -1.35, 0), 0.09, ink)
			toys.part(hook, Vector3(0, -1.46, 0), Vector3(0.52, 0.52, 0.52), "ff424b", 1)
		"jet_booster":
			var jet_root := Node3D.new()
			jet_root.name = "JetFlames"
			jet_root.position = Vector3(0, roof_y + 0.34, -0.35)
			body.add_child(jet_root)
			for s in [-1, 1]:
				toys.part(body, Vector3(s * 0.58, roof_y + 0.34, -0.35), Vector3(0.62, 0.62, 2.25), chrome, 2).rotation.x = PI * 0.5
				toys.part(body, Vector3(s * 0.58, roof_y + 0.34, 0.72), Vector3(0.66, 0.66, 0.28), acc, 2).rotation.x = PI * 0.5
				var fl: MeshInstance3D = toys.part(jet_root, Vector3(s * 0.58, 0.0, -1.48), Vector3(0.46, 0.46, 1.15), "38bdf8", 4)
				fl.rotation.x = -PI * 0.5
				fl.set_meta("finish", "emissive_lamp")
				var core: MeshInstance3D = toys.part(jet_root, Vector3(s * 0.58, 0.0, -1.32), Vector3(0.28, 0.28, 0.72), "ffd440", 4)
				core.rotation.x = -PI * 0.5
				core.set_meta("finish", "emissive_lamp")
		"disco_bar":
			var disco := Node3D.new()
			disco.name = "DiscoSpin"
			disco.position = Vector3(0, roof_y + 0.58, cab_z)
			body.add_child(disco)
			toys.part(body, Vector3(0, roof_y + 0.18, cab_z), Vector3(1.52, 0.24, 0.42), ink)
			var d_cols: Array = ["ff424b", "ffd440", "6df3c8", "38bdf8", "a855f7", "ff66b2"]
			var ball: MeshInstance3D = toys.part(disco, Vector3.ZERO, Vector3(0.74, 0.74, 0.74), "ffffff", 1)
			ball.set_meta("finish", "emissive_lamp")
			for di in 6:
				var da: float = float(di) * TAU / 6.0
				var orb: MeshInstance3D = toys.part(disco, Vector3(cos(da) * 0.78, 0.0, sin(da) * 0.78), Vector3(0.32, 0.32, 0.32), d_cols[di], 1)
				orb.set_meta("finish", "emissive_lamp")
		"rotor_blades":
			toys.part(body, Vector3(0, roof_y + 0.36, cab_z), Vector3(0.30, 0.76, 0.30), ink, 2)
			var rot_p := Node3D.new()
			rot_p.name = "RotorPivot"
			rot_p.position = Vector3(0, roof_y + 0.76, cab_z)
			body.add_child(rot_p)
			toys.part(rot_p, Vector3.ZERO, Vector3(0.46, 0.22, 0.46), acc, 2)
			toys.part(rot_p, Vector3.ZERO, Vector3(4.65, 0.08, 0.28), ink)
			toys.part(rot_p, Vector3.ZERO, Vector3(0.28, 0.08, 4.65), acc)
		"royal_crown":
			var crn := Node3D.new()
			crn.name = "CrownSpin"
			crn.position = Vector3(0, roof_y + 0.45, cab_z)
			body.add_child(crn)
			var band: MeshInstance3D = toys.part(crn, Vector3.ZERO, Vector3(1.26, 0.36, 1.26), "ffd440", 2)
			band.set_meta("finish", "emissive_lamp")
			for ci in 5:
				var ca: float = float(ci) * TAU / 5.0
				var spk: MeshInstance3D = toys.part(crn, Vector3(cos(ca) * 0.50, 0.42, sin(ca) * 0.50), Vector3(0.26, 0.58, 0.26), "ffd440", 4)
				spk.set_meta("finish", "emissive_lamp")
				var gem: MeshInstance3D = toys.part(crn, Vector3(cos(ca) * 0.64, 0.04, sin(ca) * 0.64), Vector3(0.22, 0.22, 0.22), "ff424b" if ci % 2 == 0 else "38bdf8", 1)
				gem.set_meta("finish", "emissive_lamp")

	# 4. SCULPTED FRONT BUMPER / NOSE GADGET (5 Options!)
	match bm_id:
		"dozer_blade":
			var bl := Node3D.new()
			bl.name = "BladePivot"
			bl.position = Vector3(0, 0.58, 2.02)
			body.add_child(bl)
			toys.part(bl, Vector3(0, 0.0, 0.22), Vector3(2.38, 0.88, 0.28), "ffd440")
			for s in [-1, 1]:
				toys.part(bl, Vector3(s * 0.72, -0.05, -0.10), Vector3(0.18, 0.22, 0.56), ink)
		"chrome_grille":
			toys.part(body, Vector3(0, 0.54, 2.12), Vector3(2.08, 0.24, 0.22), chrome)
			for s in [-0.52, 0.52]:
				toys.part(body, Vector3(s, 0.78, 2.16), Vector3(0.14, 0.66, 0.14), chrome)
			toys.part(body, Vector3(0, 0.94, 2.18), Vector3(1.18, 0.12, 0.12), chrome)
			for s in [-0.36, 0.36]:
				var fg: MeshInstance3D = toys.part(body, Vector3(s, 0.80, 2.22), Vector3(0.24, 0.24, 0.14), "ffd440", 1)
				fg.set_meta("finish", "emissive_lamp")
		"tow_winch":
			toys.part(body, Vector3(0, 0.58, 2.12), Vector3(1.42, 0.34, 0.36), ink)
			toys.part(body, Vector3(0, 0.64, 2.18), Vector3(0.76, 0.32, 0.32), chrome, 2).rotation.z = PI * 0.5
			toys.part(body, Vector3(0, 0.62, 2.42), Vector3(0.32, 0.32, 0.32), "ff424b", 1)
		"dino_chomp":
			toys.part(body, Vector3(0, 0.56, 2.14), Vector3(2.14, 0.44, 0.36), "22c55e")
			for ti in 5:
				var tx: float = -0.72 + float(ti) * 0.36
				toys.part(body, Vector3(tx, 0.82, 2.22), Vector3(0.22, 0.28, 0.22), "ffffff", 4)
			for s in [-0.62, 0.62]:
				toys.part(body, Vector3(s, 1.06, 2.02), Vector3(0.34, 0.34, 0.34), "ffffff", 1)
				toys.part(body, Vector3(s, 1.08, 2.18), Vector3(0.14, 0.14, 0.10), ink, 1)
		"rainbow_horns":
			toys.part(body, Vector3(0, 0.62, 2.10), Vector3(1.96, 0.24, 0.22), acc)
			var st_m: MeshInstance3D = toys.part(body, Vector3(0, 0.84, 2.22), Vector3(0.54, 0.54, 0.20), "ffd440", 1)
			st_m.set_meta("finish", "emissive_lamp")
			for s in [-1, 1]:
				var hrn: MeshInstance3D = toys.part(body, Vector3(s * 0.82, 0.92, 2.16), Vector3(0.22, 0.62, 0.22), white, 4)
				hrn.rotation.z = -float(s) * 0.68

	# 5. SCULPTED REAR TAIL / EXHAUST GADGET (5 Options!)
	match tl_id:
		"twin_turbos":
			for s in [-1, 1]:
				toys.part(body, Vector3(s * 0.92, 1.72, -1.78), Vector3(0.22, 1.88, 0.22), chrome, 2)
				toys.part(body, Vector3(s * 0.92, 2.66, -1.86), Vector3(0.26, 0.20, 0.34), acc, 2)
		"spoiler_wing":
			for s in [-0.68, 0.68]:
				toys.part(body, Vector3(s, 1.48, -1.86), Vector3(0.14, 0.92, 0.32), ink)
			toys.part(body, Vector3(0, 1.94, -1.96), Vector3(2.26, 0.14, 0.56), acc)
			for s in [-1.14, 1.14]:
				toys.part(body, Vector3(s, 1.94, -1.96), Vector3(0.10, 0.42, 0.62), c)
		"cargo_parcels":
			toys.part(body, Vector3(0, 1.12, -2.14), Vector3(1.76, 0.14, 0.62), chrome)
			toys.part(body, Vector3(-0.42, 1.46, -2.14), Vector3(0.68, 0.58, 0.54), "ffcf44")
			toys.part(body, Vector3(-0.42, 1.46, -2.14), Vector3(0.72, 0.14, 0.58), "ff424b")
			toys.part(body, Vector3(0.42, 1.42, -2.14), Vector3(0.64, 0.50, 0.52), "38bdf8")
			toys.part(body, Vector3(0.42, 1.42, -2.14), Vector3(0.68, 0.14, 0.56), "ffffff")
		"bubble_cannon":
			var tank: MeshInstance3D = toys.part(body, Vector3(0, 1.38, -2.16), Vector3(1.12, 0.92, 0.88), "72e1ff", 1)
			tank.set_meta("finish", "emissive_lamp")
			toys.part(body, Vector3(0, 1.38, -2.62), Vector3(0.46, 0.46, 0.36), chrome, 2).rotation.x = PI * 0.5
		"flag_poles":
			var flg_r := Node3D.new()
			flg_r.name = "TailFlags"
			flg_r.position = Vector3(0, 1.15, -2.02)
			body.add_child(flg_r)
			for s in [-1, 1]:
				toys.part(flg_r, Vector3(s * 0.78, 0.82, 0), Vector3(0.10, 1.75, 0.10), white, 2)
				toys.part(flg_r, Vector3(s * 0.78, 1.46, -0.44), Vector3(0.08, 0.58, 0.86), "ffd440" if s < 0 else "ff424b")


func animate_custom(p: Node3D, dt: float, state: Dictionary) -> void:
	var t_ms: float = float(Time.get_ticks_msec()) * 0.001
	var body: Node = p.get_node_or_null("CustomBody")
	if body == null:
		return
	var test_pulse: float = float(state.get("mail", 0.0))
	var spd: float = float(state.get("speed", 0.0))
	var active_fx: bool = bool(state.get("siren", false)) or bool(state.get("spray", false)) or test_pulse > 0.05
	if body.has_node("DiscoSpin"):
		body.get_node("DiscoSpin").rotation.y += dt * (9.0 if active_fx else 2.6)
	if body.has_node("CrownSpin"):
		var cr: Node3D = body.get_node("CrownSpin")
		cr.rotation.y += dt * (5.2 if active_fx else 1.8)
		cr.position.y += sin(t_ms * 4.5) * 0.002
	if body.has_node("RotorPivot"):
		body.get_node("RotorPivot").rotation.y += dt * (22.0 if (active_fx or spd > 1.0) else 8.5)
	if body.has_node("JetFlames"):
		var jf: Node3D = body.get_node("JetFlames")
		var pulse_s: float = (1.35 + sin(t_ms * 26.0) * 0.25) if (active_fx or spd > 3.5) else (0.72 + sin(t_ms * 10.0) * 0.12)
		jf.scale = Vector3(1.0, 1.0, pulse_s)
	if body.has_node("TailFlags"):
		body.get_node("TailFlags").rotation.y = sin(t_ms * 5.4) * 0.18
	if body.has_node("LadderPivot"):
		var lp: Node3D = body.get_node("LadderPivot")
		lp.rotation.x = lerpf(lp.rotation.x, -0.45 if active_fx else 0.0, minf(1.0, dt * 6.0))
		lp.rotation.y = lerpf(lp.rotation.y, sin(t_ms * 2.6) * 0.28 if active_fx else 0.0, minf(1.0, dt * 6.0))
	if body.has_node("BoomPivot"):
		var bp: Node3D = body.get_node("BoomPivot")
		bp.rotation.x = lerpf(bp.rotation.x, -0.25 if active_fx else 0.0, minf(1.0, dt * 6.0))
		if bp.has_node("HookSwing"):
			bp.get_node("HookSwing").rotation.z = sin(t_ms * 4.2) * (0.28 if active_fx else 0.08)
	if body.has_node("BladePivot"):
		var bl: Node3D = body.get_node("BladePivot")
		bl.position.z = lerpf(bl.position.z, 2.38 if active_fx else 2.02, minf(1.0, dt * 10.0))
