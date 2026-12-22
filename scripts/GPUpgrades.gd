extends RefCounted

## Siren City 4.0 — Milestone 3: 100-Upgrade Roguelite Modifier Compiler & Draft Roller
## Loads all 100 upgrades from res://data/gp_upgrades.json, rolls weighted 3-card
## between-race drafts (with vehicle affinity & Boss Relic pools), and compiles any
## stacked run build into a single fast runtime stats dictionary!

var catalog: Array = []
var by_id: Dictionary = {}


func load_catalog() -> void:
	if not catalog.is_empty():
		return
	if not FileAccess.file_exists("res://data/gp_upgrades.json"):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/gp_upgrades.json"))
	if parsed is Dictionary and parsed.has("upgrades"):
		catalog = parsed["upgrades"]
		by_id.clear()
		for u in catalog:
			by_id[int(u["id"])] = u


func get_upgrade(uid: int) -> Dictionary:
	load_catalog()
	return by_id.get(uid, {})


func rarity_color(rar: String) -> String:
	match rar:
		"relic": return "ffd440"
		"epic":  return "c084fc"
		"rare":  return "72e1ff"
		_:       return "6df3c8"


func roll_draft(picked_ids: Array, affinity: String, count: int = 3, boss_relic_draft: bool = false) -> Array:
	load_catalog()
	var pool: Array = []
	for u in catalog:
		var uid: int = int(u["id"])
		if picked_ids.has(uid):
			continue
		var rar: String = str(u.get("rarity", "common"))
		if boss_relic_draft:
			if rar not in ["relic", "epic"]:
				continue
		else:
			if rar == "relic":
				continue
		var w: int = 10
		if boss_relic_draft:
			w = 18 if rar == "relic" else 6
		else:
			w = 14 if rar == "common" else (9 if rar == "rare" else 5)
		if str(u.get("family", "")) == affinity:
			w += 7
		pool.append({"u": u, "w": w})

	var result: Array = []
	for _k in count:
		if pool.is_empty():
			break
		var total_w: int = 0
		for entry in pool:
			total_w += int(entry["w"])
		var r: int = randi() % maxi(1, total_w)
		var acc: int = 0
		var chosen_idx: int = 0
		for idx in pool.size():
			acc += int(pool[idx]["w"])
			if r < acc:
				chosen_idx = idx
				break
		result.append(pool[chosen_idx]["u"])
		pool.remove_at(chosen_idx)
	return result


func compile(picked_ids: Array, vehicle_profile: Dictionary) -> Dictionary:
	load_catalog()
	var m: Dictionary = {
		"speed_pct": 0.0,
		"accel_pct": 0.0,
		"handling_pct": 0.0,
		"all_stats_pct": 0.0,
		"boost_dur_pct": 0.0,
		"pad_dur_pct": 0.0,
		"start_boost": 0.0,
		"double_turbo": false,
		"drift_spark": false,
		"slipstream_all": false,
		"boost_bash": false,
		"bubble_scale": 0.0,
		"bubble_speed_pct": 0.0,
		"bubble_count": 0,
		"ducky_speed_pct": 0.0,
		"ducky_count": 0,
		"shot_boost": 0.0,
		"hit_bonus_stars": 0,
		"cone_count": 0,
		"suds_scale": 0.0,
		"trap_spin_pct": 0.0,
		"suds_speed_self": false,
		"parcel_stars": 0,
		"parcel_boost": 0.0,
		"auto_cone_s": 0.0,
		"suds_bubble": false,
		"trap_bonus_stars": 0,
		"bump_power": 0.0,
		"wall_guard": false,
		"bump_stars": 0,
		"bump_boost": 0.0,
		"bump_spin": false,
		"scale_mult": 0.0,
		"cone_smash": false,
		"tow_range_pct": 0.0,
		"tow_shield": 0.0,
		"star_magnet_r": 0.0,
		"star_speed_pct": 0.0,
		"magnet_dur_bonus": 0.0,
		"lap_bonus_stars": 0,
		"star_turbo_every": 0,
		"auto_star_s": 0.0,
		"star_shield_at": 0,
		"star_double": false,
		"fast_roulette": false,
		"lucky_weight": 0,
		"extra_slots": 0,
		"cube_stars": 0,
		"echo_chance": 0.0,
		"lap_item_refill": false,
		"rerolls_bonus": 0,
		"no_cones": false,
		"frenzy_every": 0,
		"jump_boost": 0.0,
		"jump_stars": 0,
		"jump_spin": false,
		"jump_suds": false,
		"jump_ducky": false,
		"jump_shield_every": 0,
		"cone_auto_hop": false,
		"horn_boost": 0.0,
		"horn_radius_pct": 0.0,
		"siren_speed_pct": 0.0,
		"horn_clear": false,
		"horn_item_boost": 0.0,
		"horn_shrink": false,
		"horn_stars": 0,
		"horn_spin": false,
		"horn_drop_cone": false,
		"arch_boost": 0.0,
		"arch_stars": 0,
		"recovery_pct": 0.0,
		"shield_dur_bonus": 0.0,
		"start_shield": 0.0,
		"shield_speed_bonus": 0.0,
		"comeback_boost": 0.0,
		"lap_shield": 0.0,
		"comeback_shield": false,
		"splash_to_turbo": 0.0,
		"cone_to_star": false,
		"auto_item_s": 0.0,
	}

	# Apply vehicle passive baseline hooks cleanly
	var pid: String = str(vehicle_profile.get("passive_id", ""))
	if pid == "special_delivery":
		m["extra_slots"] = int(m["extra_slots"]) + 1
	elif pid == "twin_monitors":
		m["bubble_count"] = int(m["bubble_count"]) + 1
	elif pid == "unstoppable_blade":
		m["cone_smash"] = true
		m["bump_spin"] = true
	elif pid == "tire_fender_armor":
		m["bump_spin"] = true
	elif pid == "guardian_aura":
		m["start_shield"] = maxf(float(m["start_shield"]), 3.5)
	elif pid == "basket_sweep":
		m["star_magnet_r"] = float(m["star_magnet_r"]) + 2.0
	elif pid == "low_g_bounce":
		m["jump_boost"] = float(m["jump_boost"]) + 1.0
	elif pid == "jungle_hop":
		m["jump_boost"] = float(m["jump_boost"]) + 0.7

	# Stack all collected Roguelite Upgrades!
	for uid_v in picked_ids:
		var u: Dictionary = by_id.get(int(uid_v), {})
		if u.is_empty():
			continue
		var mods: Dictionary = u.get("mods", {})
		for k in mods.keys():
			var val = mods[k]
			if typeof(val) == TYPE_BOOL:
				m[k] = bool(m.get(k, false)) or bool(val)
			elif k in ["auto_cone_s", "auto_star_s", "auto_item_s", "star_turbo_every", "star_shield_at", "frenzy_every", "jump_shield_every"]:
				var cur_n: float = float(m.get(k, 0.0))
				m[k] = minf(cur_n, float(val)) if cur_n > 0.0 else float(val)
			elif typeof(m.get(k, 0.0)) == TYPE_INT and typeof(val) == TYPE_INT:
				m[k] = int(m.get(k, 0)) + int(val)
			else:
				m[k] = float(m.get(k, 0.0)) + float(val)
	return m
