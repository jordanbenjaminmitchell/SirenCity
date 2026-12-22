extends Node3D

## Siren City 4.0 — Milestone 1: Siren Grand Prix Core Racing Engine
## Supports all 21 existing vehicles with unique stats & signature passives,
## spline track circuits, checkered Start/Finish arch, glowing boost pads,
## spinning track stars, 5 AI rival racers with kid-friendly rubber-banding,
## Little Driver Assist vs Pro Cup, and full real-time standings!

const RacerAIScript = preload("res://scripts/RacerAI.gd")
const GPUpgradesScript = preload("res://scripts/GPUpgrades.gd")
var toys = preload("res://scripts/Toys.gd").new()
var upg_engine = GPUpgradesScript.new()

var game = null
var car = null
var loaded: bool = false

# Loaded JSON catalogs
var vehicle_profiles: Dictionary = {}
var tracks: Array = []
var forecasts: Array = []
var items_catalog: Array = []
var items_by_id: Dictionary = {}
var bosses_catalog: Array = []
var bosses_by_id: Dictionary = {}

# Active Race State
# States: "inactive", "countdown", "racing", "finished"
var state: String = "inactive"
var assist_mode: bool = true
var chaos_weather_enabled: bool = true
var selected_track_idx: int = -1 # -1 = Full 6-Race Cup, 0..5 = Chosen Circuit
var active_track_idx: int = 0
var active_track: Dictionary = {}
var active_forecast: Dictionary = {}
var is_water_track: bool = false
var is_moon_track: bool = false
var is_dino_track: bool = false
var waypoints: Array = [] # Array[Vector3]
var track_bounds_min := Vector2(-32.0, -32.0)
var track_bounds_max := Vector2(32.0, 32.0)
var total_laps: int = 2
var road_half_width: float = 4.2

var countdown_t: float = 0.0
var last_countdown_int: int = 4
var race_time: float = 0.0

# Player Race Progress & Buffs
var player_vehicle: String = "fire_truck"
var player_profile: Dictionary = {}
var player_lap: int = 1
var player_seg_idx: int = 0
var player_seg_t: float = 0.0
var player_prog: float = 0.0     # Segments driven since the start line (negative on the starting grid)
var player_airborne: bool = false
var player_rank: int = 1
var player_finished: bool = false
var player_finish_time: float = 0.0
var player_stars: int = 0
var player_boost_t: float = 0.0
var player_shield_t: float = 0.0
var player_magnet_t: float = 0.0
var player_spin_t: float = 0.0
var player_items: Array = []    # Array[String] of item IDs (1 slot default, 2 for Mail Truck!)
var max_item_slots: int = 1
var roulette_t: float = 0.0
var roulette_pending_id: String = ""
# Roguelite Cup Run State (8-Race World Tour Cup across Town, Harbor, Moon & Dinos!)
var cup_race_num: int = 1
var cup_total_races: int = 8
var cup_start_race: int = 1        # Only a cup driven from Race 1 earns a trophy
var picked_upgrades: Array = [] # Array[int] of upgrade IDs
var draft_choices: Array = []   # Array[Dictionary] of 3 upgrade cards
var rerolls_left: int = 1
var mods: Dictionary = {}
var items_used_count: int = 0
var jumps_count: int = 0
var star_shield_used: bool = false
var comeback_shield_used: bool = false
var auto_cone_t: float = 0.0
var auto_star_t: float = 0.0
var auto_item_t: float = 0.0
var horn_perk_cd: float = 0.0
var slipstream_t: float = 0.0
var passive_flash_t: float = 0.0
var passive_banner: String = ""
var bump_cd: float = 0.0
var splash_cd: float = 0.0
var ai_item_cd: float = 4.0
var skid_nodes: Array = []

# Boss Car Duel State (Milestone 5!)
var active_boss: Dictionary = {}
var boss_racer = null
var boss_hazard_cd: float = 4.0
var boss_defeated_this_race: bool = false
var boss_new_unlock: bool = false

# Cup Trophies, Endless Gauntlet, Victory Fireworks, Drift Sparks & Air Tricks (Milestones 6-9!)
var cup_points: int = 0
var cup_trophy_tier: String = ""
var endless_mode: bool = false
var firework_cd: float = 0.0
var drift_charge: float = 0.0
var drift_spark_cd: float = 0.0
var last_car_yaw: float = 0.0
var air_trick_active: bool = false
var flag_nodes: Array = []

# Active 3D Item Entities (Cubes, Projectiles, Traps, Zones, Tow Cable, Storm Cloud, Aura, Horn Ring)
var item_cubes: Array = []      # Array of {"node": Node3D, "pos": Vector3, "cd": float}
var projectiles: Array = []     # Array of {"node": Node3D, "kind": String, "pos": Vector3, "vel": Vector3, "owner": String, "ttl": float, "bounces": int, "target": Node3D}
var traps: Array = []           # Array of {"node": Node3D, "kind": String, "pos": Vector3, "owner": String, "ttl": float, "r": float}
var shield_aura: Node3D = null
var tow_cable_mesh: MeshInstance3D = null
var tow_cable_target: Node3D = null
var tow_cable_t: float = 0.0
var storm_node: Node3D = null
var storm_target: Node3D = null
var storm_t: float = 0.0
var horn_ring_node: Node3D = null
var horn_ring_t: float = 0.0

# Saved car stats so exiting Grand Prix restores normal Free Drive feel cleanly!
var _saved_max_speed: float = 10.5
var _saved_turn_speed: float = 8.5

# Scene Nodes (cleaned cleanly on deactivate)
var track_root: Node3D = null
var countdown_lamps: Array = []
var boost_pads: Array = []     # Array of {"pos": Vector3, "cd": float}
var track_stars: Array = []    # Array of {"node": Node3D, "pos": Vector3, "taken": bool}
var checkpoint_arches: Array = [] # Array of {"pos": Vector3, "cd": float}
var rivals: Array = []         # Array[Node3D] (RacerAI instances)
var podium_order: Array = []   # Array of {"name": String, "is_player": bool, "vehicle": String, "score": float}


func setup(g, c) -> void:
	game = g
	car = c
	if loaded:
		return
	loaded = true
	_load_data()


func _load_data() -> void:
	if FileAccess.file_exists("res://data/gp_vehicles.json"):
		var pv = JSON.parse_string(FileAccess.get_file_as_string("res://data/gp_vehicles.json"))
		if pv is Dictionary and pv.has("vehicles"):
			vehicle_profiles = pv["vehicles"]
	if FileAccess.file_exists("res://data/gp_tracks.json"):
		var pt = JSON.parse_string(FileAccess.get_file_as_string("res://data/gp_tracks.json"))
		if pt is Dictionary:
			if pt.has("tracks"):
				tracks = pt["tracks"]
			if pt.has("forecasts"):
				forecasts = pt["forecasts"]
	if FileAccess.file_exists("res://data/gp_items.json"):
		var pi = JSON.parse_string(FileAccess.get_file_as_string("res://data/gp_items.json"))
		if pi is Dictionary and pi.has("items"):
			items_catalog = pi["items"]
			items_by_id.clear()
			for it in items_catalog:
				items_by_id[str(it["id"])] = it
	if FileAccess.file_exists("res://data/gp_bosses.json"):
		var pb = JSON.parse_string(FileAccess.get_file_as_string("res://data/gp_bosses.json"))
		if pb is Dictionary and pb.has("bosses"):
			bosses_catalog = pb["bosses"]
			bosses_by_id.clear()
			for b in bosses_catalog:
				bosses_by_id[str(b["id"])] = b
	upg_engine.load_catalog()


func start_new_cup(v_type: String) -> void:
	cup_race_num = 1
	cup_start_race = 1
	cup_points = 0
	cup_trophy_tier = ""
	endless_mode = false
	picked_upgrades.clear()
	draft_choices.clear()
	rerolls_left = 1
	start_race(v_type, 0)


func continue_endless_gauntlet() -> void:
	endless_mode = true
	cup_race_num += 1
	GameManager.record_gauntlet_race(cup_race_num)
	var next_track: int = posmod(cup_race_num - 1, maxi(1, tracks.size()))
	start_race(player_vehicle, next_track)


func open_draft() -> Array:
	var aff: String = str(player_profile.get("affinity", "turbo"))
	var is_boss_draft: bool = (cup_race_num in [3, 6])
	draft_choices = upg_engine.roll_draft(picked_upgrades, aff, 3, is_boss_draft)
	return draft_choices


func reroll_draft() -> Array:
	if rerolls_left <= 0:
		return draft_choices
	rerolls_left -= 1
	return open_draft()


func pick_upgrade(uid: int, launch_race: bool = true) -> void:
	if not picked_upgrades.has(uid):
		picked_upgrades.append(uid)
	GameManager.record_gp_upgrade(uid)
	var u: Dictionary = upg_engine.get_upgrade(uid)
	var umods: Dictionary = u.get("mods", {})
	if umods.has("rerolls_bonus"):
		rerolls_left += int(umods["rerolls_bonus"])
	if endless_mode:
		cup_race_num += 1
		GameManager.record_gauntlet_race(cup_race_num)
	else:
		cup_race_num = mini(cup_total_races, cup_race_num + 1)
	if not launch_race:
		return
	var next_track: int = posmod(cup_race_num - 1, maxi(1, tracks.size()))
	start_race(player_vehicle, next_track)


func get_item_info(item_id: String) -> Dictionary:
	return items_by_id.get(item_id, {"id": "turbo_siren", "name": "Turbo Siren", "icon": "🚀", "color": "ff6b35"})


func get_profile(v_type: String) -> Dictionary:
	if v_type == "custom_truck":
		return GameManager.custom_builder.compute_gp_profile(GameManager.get_custom_truck())
	return vehicle_profiles.get(v_type, {
		"speed": 3, "accel": 3, "handling": 3, "weight": 3,
		"affinity": "turbo", "passive_id": "none",
		"passive_name": "Rescue Driver", "passive_desc": "Balanced all-around racer!"
	})


func deactivate() -> void:
	state = "inactive"
	rivals.clear()
	boost_pads.clear()
	track_stars.clear()
	checkpoint_arches.clear()
	countdown_lamps.clear()
	podium_order.clear()
	item_cubes.clear()
	projectiles.clear()
	traps.clear()
	player_items.clear()
	shield_aura = null
	tow_cable_mesh = null
	tow_cable_target = null
	tow_cable_t = 0.0
	storm_node = null
	storm_target = null
	storm_t = 0.0
	horn_ring_node = null
	horn_ring_t = 0.0
	active_boss = {}
	boss_racer = null
	boss_defeated_this_race = false
	boss_new_unlock = false
	drift_charge = 0.0
	air_trick_active = false
	flag_nodes.clear()
	_remove_boat_skids()
	if is_instance_valid(track_root):
		track_root.queue_free()
		track_root = null
	if is_instance_valid(car):
		car.max_speed = _saved_max_speed
		car.turn_speed = _saved_turn_speed
		car.low_gravity = false
		car.moon_bounds = false
		car.dino_bounds = false
	if game and game.moon_world:
		game.moon_world.deactivate()
	if game and game.dino_world:
		game.dino_world.deactivate()


func _remove_boat_skids() -> void:
	for sn in skid_nodes:
		if is_instance_valid(sn):
			sn.queue_free()
	skid_nodes.clear()


func _ground_y(x: float, z: float) -> float:
	if is_water_track:
		return 0.0
	if is_moon_track:
		if game and game.moon_world and game.moon_world.has_method("get_ground_height"):
			return float(game.moon_world.get_ground_height(x, z))
		return 0.0
	if is_dino_track:
		if game and game.dino_world and game.dino_world.has_method("get_ground_height"):
			return float(game.dino_world.get_ground_height(x, z))
		return 0.0
	if game and game.zones and game.zones.has_method("get_ground_height"):
		return float(game.zones.get_ground_height(x, z))
	return 0.0


func roll_forecast(force_id: String = "") -> Dictionary:
	if forecasts.is_empty():
		active_forecast = {"id": "sunny_turbo", "name": "Sunny Turbo", "icon": "🌞", "weather_idx": 0, "color": "ffcf44", "desc": "Boost pads last +35% longer!"}
		return active_forecast
	if force_id != "":
		for f in forecasts:
			if str(f["id"]) == force_id:
				active_forecast = f
				return active_forecast
	if not chaos_weather_enabled:
		active_forecast = forecasts[0]
		return active_forecast
	active_forecast = forecasts[randi() % forecasts.size()]
	return active_forecast


func pick_boss_for_race(race_num: int, force_boss_id: String = "") -> Dictionary:
	if bosses_catalog.is_empty():
		return {}
	if force_boss_id != "" and bosses_by_id.has(force_boss_id):
		return bosses_by_id[force_boss_id]
	var want_tier: String = ""
	if race_num in [3, 6] or (endless_mode and race_num % 3 == 0 and race_num % 8 != 0):
		want_tier = "mid"
	elif race_num == 8 or (endless_mode and race_num % 8 == 0):
		want_tier = "final"
	else:
		return {}
	var defeated: Array = GameManager.get_defeated_bosses()
	var fresh_pool: Array = []
	var all_pool: Array = []
	for b in bosses_catalog:
		if str(b.get("tier", "mid")) == want_tier:
			all_pool.append(b)
			if not defeated.has(str(b["id"])):
				fresh_pool.append(b)
	var use_pool: Array = fresh_pool if not fresh_pool.is_empty() else all_pool
	if use_pool.is_empty():
		return {}
	return use_pool[randi() % use_pool.size()]


func start_race(v_type: String, track_idx: int = 0, force_forecast_id: String = "", force_boss_id: String = "") -> void:
	deactivate()
	if tracks.is_empty():
		_load_data()
	active_track_idx = posmod(track_idx, maxi(1, tracks.size()))
	active_track = tracks[active_track_idx]
	is_water_track = (str(active_track.get("world", "town")) == "harbor")
	is_moon_track = (str(active_track.get("world", "town")) == "moon")
	is_dino_track = (str(active_track.get("world", "town")) == "dino")
	total_laps = int(active_track.get("laps", 2))
	road_half_width = float(active_track.get("road_half_width", 4.2))
	player_vehicle = v_type
	player_profile = get_profile(v_type)
	roll_forecast(force_forecast_id)

	waypoints.clear()
	var min_x: float = 1e9
	var max_x: float = -1e9
	var min_z: float = 1e9
	var max_z: float = -1e9
	for wp in active_track.get("waypoints", []):
		var wx: float = float(wp[0])
		var wz: float = float(wp[1])
		waypoints.append(Vector3(wx, 0.0, wz))
		min_x = minf(min_x, wx)
		max_x = maxf(max_x, wx)
		min_z = minf(min_z, wz)
		max_z = maxf(max_z, wz)
	var span: float = maxf(24.0, maxf(max_x - min_x, max_z - min_z)) * 0.5 + 10.0
	var cx_m: float = (min_x + max_x) * 0.5
	var cz_m: float = (min_z + max_z) * 0.5
	track_bounds_min = Vector2(cx_m - span, cz_m - span)
	track_bounds_max = Vector2(cx_m + span, cz_m + span)

	# Switch between 2x2 Super-City (town), Siren Bay (harbor), Siren Moon Base (moon) & Dinosaur Park (dino)!
	if game:
		if is_water_track:
			game.town.visible = false
			game.moon_world.deactivate()
			game.dino_world.deactivate()
			game.harbor_world.activate_scenery_only()
		elif is_moon_track:
			game.town.visible = false
			game.harbor_world.deactivate()
			game.dino_world.deactivate()
			game.moon_world.activate_scenery_only()
		elif is_dino_track:
			game.town.visible = false
			game.harbor_world.deactivate()
			game.moon_world.deactivate()
			game.dino_world.activate_scenery_only()
		else:
			game.harbor_world.deactivate()
			game.moon_world.deactivate()
			game.dino_world.deactivate()
			game.town.visible = true

	track_root = Node3D.new()
	track_root.name = "GrandPrixTrack"
	add_child(track_root)
	_build_track_dressing()

	# Position Player on Starting Grid (Back-Right pole so overtaking feels heroic!)
	var wp0: Vector3 = waypoints[0]
	var wp1: Vector3 = waypoints[1]
	var start_dir: Vector3 = (wp1 - wp0).normalized()
	var start_right := Vector3(-start_dir.z, 0.0, start_dir.x)
	var start_yaw: float = atan2(start_dir.x, start_dir.z)

	_saved_max_speed = car.max_speed
	_saved_turn_speed = car.turn_speed
	car.configure_vehicle(v_type)
	car.low_gravity = is_moon_track
	car.moon_bounds = is_moon_track
	car.dino_bounds = is_dino_track
	if is_moon_track and game and game.moon_world:
		car.terrain_provider = game.moon_world
		game.moon_world._attach_space_helmet()
	elif is_dino_track and game and game.dino_world:
		car.terrain_provider = game.dino_world
	elif game and game.zones:
		car.terrain_provider = game.zones
	# Boats race on land/moon with glowing aqua hover-skids; land trucks race Siren Bay on cyan inflatable pontoons!
	if is_water_track:
		if not car.is_boat:
			if not car.flight:
				for side in [-1, 1]:
					var pn: MeshInstance3D = toys.part(car.model, Vector3(float(side) * 1.18, 0.24, 0.0), Vector3(0.55, 0.42, 4.1), "22d3ee", 2)
					pn.rotation.x = PI * 0.5
					pn.set_meta("finish", "emissive_lamp")
					skid_nodes.append(pn)
			car.is_boat = true
			car.boat_drag = 5.4
			car.boat_turn_speed = 6.2
			car.collision_mask = car.LAYER_BOUNDS if car.flight else (car.LAYER_SOLIDS | car.LAYER_BOUNDS)
			if is_instance_valid(car.ground_shadow):
				car.ground_shadow.visible = false
	elif car.is_boat:
		car.is_boat = false
		car.collision_mask = car.LAYER_SOLIDS | car.LAYER_WATER | car.LAYER_BOUNDS
		for side in [-1, 1]:
			var sk: MeshInstance3D = toys.part(car.model, Vector3(float(side) * 0.92, 0.14, 0.0), Vector3(0.24, 0.18, 3.6), "6df3c8")
			sk.set_meta("finish", "emissive_lamp")
			skid_nodes.append(sk)
	# Helicopters skim at low-hover height so they race cleanly through checkpoint arches!
	if car.flight:
		car.hover_alt = 1.9
		car.model.position.y = 1.9
	_apply_player_vehicle_stats()

	car.position = wp0 - start_dir * 3.8 + start_right * 1.45
	car.rotation.y = start_yaw
	car.velocity = Vector3.ZERO
	car.enabled = false
	car.steering = false
	car.show()
	car.reset_physics_interpolation()

	# Spawn 5 Distinct AI Rivals on the Starting Grid! (Race 3 = Mid-Boss Duel, Race 6 = Final Boss Showdown!)
	active_boss = pick_boss_for_race(cup_race_num, force_boss_id)
	boss_racer = null
	boss_defeated_this_race = false
	boss_new_unlock = false
	boss_hazard_cd = float(active_boss.get("hazard_cd", 4.5)) if not active_boss.is_empty() else 999.0
	var rival_pool: Array = ["safari_jeep", "fire_truck", "bulldozer", "police_car", "mail_truck", "dump_truck"] if is_dino_track else (["moon_rover", "space_shuttle", "police_car", "fire_truck", "mail_truck", "hovercraft"] if is_moon_track else (["police_boat", "fire_boat", "coast_guard_boat", "tug_boat", "hovercraft", "mail_ferry", "police_car", "fire_truck"] if is_water_track else ["police_car", "mail_truck", "ambulance", "fire_truck", "tow_truck", "bulldozer", "dump_truck", "police_boat", "hovercraft", "moon_rover", "safari_jeep"]))
	rival_pool.erase(v_type)
	rival_pool.shuffle()
	var grid_slots: Array = [
		[-1.5, -1.5], [-1.5, 1.5], [-4.4, -1.5], [-7.2, -1.5], [-7.2, 1.5]
	]
	for i in 5:
		var is_b: bool = (i == 0 and not active_boss.is_empty())
		var rv_type: String = str(active_boss["vehicle"]) if is_b else str(rival_pool[i % rival_pool.size()])
		var ai = RacerAIScript.new()
		track_root.add_child(ai)
		var g_back: float = float(grid_slots[i][0])
		var g_side: float = float(grid_slots[i][1])
		var g_pos: Vector3 = wp0 + start_dir * g_back + start_right * g_side
		var skill: float = float(active_boss.get("skill", 1.08)) if is_b else (0.90 + float(i) * 0.045)
		ai.setup(rv_type, waypoints, total_laps, g_pos, start_yaw, g_side * 0.8, get_profile(rv_type), skill, is_b, is_water_track, active_boss if is_b else {})
		if is_b:
			boss_racer = ai
		rivals.append(ai)

	# Reset Race Counters & Begin 3-2-1-GO Countdown!
	player_lap = 1
	player_seg_idx = 0
	player_seg_t = 0.0
	player_prog = 0.0
	player_airborne = false
	player_rank = 3
	player_finished = false
	player_finish_time = 0.0
	player_stars = 0
	player_boost_t = 0.0
	player_shield_t = 0.0
	player_magnet_t = 0.0
	player_spin_t = 0.0
	player_items.clear()
	mods = upg_engine.compile(picked_upgrades, player_profile)
	if v_type == "custom_truck":
		var crec: Dictionary = GameManager.get_custom_truck()
		if str(crec.get("wheels", "")) in ["tank_treads", "monster_tires"] or str(crec.get("bumper", "")) == "dozer_blade":
			mods["cone_smash"] = true
		if str(crec.get("wheels", "")) == "spring_wheels":
			mods["jump_boost"] = float(mods.get("jump_boost", 0.0)) + 0.55
		if str(crec.get("roof", "")) == "jet_booster":
			mods["pad_dur_pct"] = float(mods.get("pad_dur_pct", 0.0)) + 0.25
	max_item_slots = clampi(1 + int(mods.get("extra_slots", 0)), 1, 3)
	items_used_count = 0
	jumps_count = 0
	star_shield_used = false
	comeback_shield_used = false
	auto_cone_t = float(mods.get("auto_cone_s", 0.0))
	auto_star_t = float(mods.get("auto_star_s", 0.0))
	auto_item_t = float(mods.get("auto_item_s", 0.0))
	horn_perk_cd = 0.0
	roulette_t = 0.0
	roulette_pending_id = ""
	slipstream_t = 0.0
	passive_flash_t = 0.0
	passive_banner = ""
	bump_cd = 0.0
	ai_item_cd = 5.0
	race_time = 0.0
	countdown_t = 3.1
	last_countdown_int = 4
	state = "countdown"
	# Build Player Rainbow Shield Aura + Tow Cable + Horn Shockwave Ring inside track_root
	shield_aura = Node3D.new()
	shield_aura.visible = false
	track_root.add_child(shield_aura)
	var r_cols: Array = ["ff424b", "ffcf44", "6df3c8", "27b3ff", "a855f7", "ff66b2"]
	for ri in 6:
		var ra: float = float(ri) * TAU / 6.0
		var orb: MeshInstance3D = toys.part(shield_aura, Vector3(cos(ra) * 2.2, 1.15, sin(ra) * 2.2), Vector3(0.55, 0.55, 0.55), r_cols[ri], 1)
		orb.set_meta("finish", "emissive_lamp")
	tow_cable_mesh = toys.part(track_root, Vector3.ZERO, Vector3(0.18, 1.0, 0.18), "ffcf44", 2)
	tow_cable_mesh.visible = false
	horn_ring_node = Node3D.new()
	horn_ring_node.visible = false
	track_root.add_child(horn_ring_node)
	var hring: MeshInstance3D = toys.part(horn_ring_node, Vector3(0, 0.5, 0), Vector3(2.2, 0.25, 2.2), "ffcf44", 2)
	hring.set_meta("finish", "emissive_lamp")


func _apply_player_vehicle_stats() -> void:
	var spd_stat: float = float(player_profile.get("speed", 3))
	var hnd_stat: float = float(player_profile.get("handling", 3))
	var base: float = 11.4 if GameManager.slot == "Liam" else 10.6
	var per_star: float = 0.02 + float(mods.get("star_speed_pct", 0.0))
	var star_bonus: float = 1.0 + minf(15.0, float(player_stars)) * per_star
	var upg_spd: float = 1.0 + float(mods.get("speed_pct", 0.0)) + float(mods.get("all_stats_pct", 0.0))
	if is_instance_valid(car) and car.siren_active:
		upg_spd += float(mods.get("siren_speed_pct", 0.0))
	var sh_spd: float = 1.25 + float(mods.get("shield_speed_bonus", 0.0))
	var boost_mult: float = 1.38 if player_boost_t > 0.0 else (sh_spd if player_shield_t > 0.0 else 1.0)
	if player_spin_t > 0.0:
		boost_mult *= 0.42
	var f_id: String = str(active_forecast.get("id", "sunny_turbo"))
	var wx_spd: float = 1.08 if f_id == "snowball_road" else 1.0
	var wx_hnd: float = 1.15 if f_id == "rainy_drift" else 1.0
	var final_lap_m: float = 1.06 if (player_lap >= total_laps and total_laps > 1) else 1.0
	car.max_speed = (base + (spd_stat - 3.0) * 0.72) * upg_spd * star_bonus * boost_mult * wx_spd * final_lap_m
	var hnd_mult: float = (1.0 + float(mods.get("handling_pct", 0.0)) + float(mods.get("all_stats_pct", 0.0))) * wx_hnd
	car.turn_speed = (7.4 + hnd_stat * 0.78) * hnd_mult
	if is_water_track:
		car.boat_turn_speed = (5.8 + hnd_stat * 0.55) * hnd_mult
	# Apply Monster Truck / Titan Chassis 3D vehicle scale live!
	var sc_add: float = minf(0.55, float(mods.get("scale_mult", 0.0)))
	if sc_add > 0.01 and is_instance_valid(car) and is_instance_valid(car.model):
		car.model.scale = Vector3(1.0 + car.squash * 0.16, 1.0 - car.squash * 0.24, 1.0 + car.squash * 0.16) * (1.0 + sc_add)
	car.accel_mult = (1.0 + (float(player_profile.get("accel", 3)) - 3.0) * 0.14) * (1.0 + float(mods.get("accel_pct", 0.0)) + float(mods.get("all_stats_pct", 0.0)))
	var pid: String = str(player_profile.get("passive_id", ""))
	car.jump_power = 1.3 if pid == "sky_hook" else 1.0
	car.wall_guard = 0.9 if pid == "life_ring_bounce" else (0.5 if bool(mods.get("wall_guard", false)) else 0.0)


func _build_track_dressing() -> void:
	if waypoints.size() < 2:
		return
	var wp0: Vector3 = waypoints[0]
	var wp1: Vector3 = waypoints[1]
	var sdir: Vector3 = (wp1 - wp0).normalized()
	var syaw: float = atan2(sdir.x, sdir.z)

	# 1. Festive Checkered Start/Finish Arch + 3 Traffic Countdown Lights!
	var arch := Node3D.new()
	arch.position = Vector3(wp0.x, _ground_y(wp0.x, wp0.z), wp0.z)
	arch.rotation.y = syaw
	track_root.add_child(arch)
	for side in [-1, 1]:
		toys.part(arch, Vector3(float(side) * 4.5, 3.2, 0.0), Vector3(0.85, 6.4, 0.85), "ff424b", 2)
		toys.part(arch, Vector3(float(side) * 4.5, 0.5, 0.0), Vector3(1.25, 1.0, 1.25), "fff7db", 2)
	toys.part(arch, Vector3(0.0, 6.1, 0.0), Vector3(10.2, 1.35, 0.95), "123557")
	for ci in 8:
		var cx: float = -3.85 + float(ci) * 1.1
		toys.part(arch, Vector3(cx, 6.1, 0.52), Vector3(0.95, 0.55, 0.10), "ffffff" if ci % 2 == 0 else "1e293b")
		toys.part(arch, Vector3(cx, 5.55, 0.52), Vector3(0.95, 0.55, 0.10), "1e293b" if ci % 2 == 0 else "ffffff")
	var banner := Label3D.new()
	banner.text = "GRAND PRIX"
	banner.font_size = 76
	banner.outline_size = 16
	banner.outline_modulate = Color("123557")
	banner.modulate = Color("ffcf44")
	banner.pixel_size = 0.025
	banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	banner.position = Vector3(0.0, 7.6, 0.0)
	arch.add_child(banner)
	# 3 Countdown Signal Lights
	countdown_lamps.clear()
	for li in 3:
		var lamp: MeshInstance3D = toys.part(arch, Vector3((float(li) - 1.0) * 1.35, 4.95, 0.55), Vector3(0.82, 0.82, 0.45), "334155", 1)
		countdown_lamps.append(lamp)
	# Checkered Asphalt Start Line Strip + Waving 3D Victory Flags atop Arch Pillars!
	flag_nodes.clear()
	for side in [-1, 1]:
		var flg := Node3D.new()
		flg.position = Vector3(float(side) * 4.5, 6.95, 0.0)
		arch.add_child(flg)
		toys.part(flg, Vector3(0.0, 0.75, 0.0), Vector3(0.14, 1.8, 0.14), "fff7db", 2)
		toys.part(flg, Vector3(0.65, 1.25, 0.0), Vector3(1.25, 0.85, 0.08), "ffcf44" if side < 0 else "ff424b")
		flag_nodes.append(flg)
	for si in 8:
		toys.part(arch, Vector3(-3.5 + float(si) * 1.0, 0.07, 0.0), Vector3(0.95, 0.03, 1.2), "ffffff" if si % 2 == 0 else "1e293b")

	# 2. Glowing Yellow Turbo Boost Chevron Pads!
	boost_pads.clear()
	for bp in active_track.get("boost_pads", []):
		var bx: float = float(bp["pos"][0])
		var bz: float = float(bp["pos"][1])
		var bpos := Vector3(bx, _ground_y(bx, bz) + 0.08, bz)
		var byaw: float = float(bp.get("yaw", 0.0))
		var bnode := Node3D.new()
		bnode.position = bpos
		bnode.rotation.y = byaw
		track_root.add_child(bnode)
		toys.part(bnode, Vector3(0, 0.0, 0), Vector3(3.4, 0.05, 4.2), "0c6b9c" if is_water_track else "123557")
		for k in 3:
			var chv: MeshInstance3D = toys.part(bnode, Vector3(0, 0.04, -1.2 + float(k) * 1.2), Vector3(2.5, 0.05, 0.55), "ffcf44" if k != 2 else "6df3c8")
			chv.set_meta("finish", "emissive_lamp")
		boost_pads.append({"pos": bpos, "cd": 0.0, "node": bnode})

	# 3. Festive Mid-Track Checkpoint Arches!
	checkpoint_arches.clear()
	for ca in active_track.get("arches", []):
		var ax: float = float(ca["pos"][0])
		var az: float = float(ca["pos"][1])
		var apos := Vector3(ax, _ground_y(ax, az), az)
		var ayaw: float = float(ca.get("yaw", 0.0))
		var anode := Node3D.new()
		anode.position = apos
		anode.rotation.y = ayaw
		track_root.add_child(anode)
		var col_pillar: String = str(active_track.get("theme_col", "27b3ff"))
		for side in [-1, 1]:
			toys.part(anode, Vector3(float(side) * 4.4, 2.7, 0.0), Vector3(0.58, 5.4, 0.58), col_pillar, 2)
		toys.part(anode, Vector3(0.0, 5.3, 0.0), Vector3(9.4, 0.72, 0.55), "ffcf44")
		if str(ca.get("label", "")) != "":
			var albl := Label3D.new()
			albl.text = str(ca["label"])
			albl.font_size = 56
			albl.outline_size = 14
			albl.outline_modulate = Color("123557")
			albl.modulate = Color("fff7db")
			albl.pixel_size = 0.022
			albl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			albl.position = Vector3(0.0, 6.25, 0.0)
			anode.add_child(albl)
		checkpoint_arches.append({"pos": apos, "cd": 0.0})

	# 4. Spinning Collectible Golden Track Stars along the circuit!
	track_stars.clear()
	var n_wp: int = waypoints.size()
	for i in range(1, n_wp, 2):
		var p_a: Vector3 = waypoints[i]
		var p_b: Vector3 = waypoints[(i + 1) % n_wp]
		var sp: Vector3 = p_a.lerp(p_b, 0.5)
		var sy: float = _ground_y(sp.x, sp.z)
		var snode := Node3D.new()
		snode.position = Vector3(sp.x, sy + 1.05, sp.z)
		track_root.add_child(snode)
		var st_m: MeshInstance3D = toys.part(snode, Vector3.ZERO, Vector3(1.15, 1.15, 0.45), "ffd440", 1)
		st_m.set_meta("finish", "emissive_lamp")
		track_stars.append({"node": snode, "pos": Vector3(sp.x, sy, sp.z), "taken": false})

	# 5. Spinning Rainbow "?" Item Cubes in 3-Cube Rows across 3 Straightaways!
	item_cubes.clear()
	var cube_indices: Array = active_track.get("cube_rows", [1, 5, 11])
	var cube_cols: Array = ["ff66b2", "ffcf44", "6df3c8"]
	for row_i in cube_indices.size():
		var wi: int = int(cube_indices[row_i]) % n_wp
		var pa: Vector3 = waypoints[wi]
		var pb: Vector3 = waypoints[(wi + 1) % n_wp]
		var sdir2: Vector3 = (pb - pa).normalized()
		var sright2 := Vector3(-sdir2.z, 0.0, sdir2.x)
		var mid: Vector3 = pa.lerp(pb, 0.5)
		for ci in 3:
			var lat: float = (float(ci) - 1.0) * 2.2
			var cpos: Vector3 = mid + sright2 * lat
			var cy: float = _ground_y(cpos.x, cpos.z)
			var cnode := Node3D.new()
			cnode.position = Vector3(cpos.x, cy + 1.35, cpos.z)
			track_root.add_child(cnode)
			var box_m: MeshInstance3D = toys.part(cnode, Vector3.ZERO, Vector3(1.45, 1.45, 1.45), cube_cols[ci])
			box_m.set_meta("finish", "emissive_lamp")
			var qlbl := Label3D.new()
			qlbl.text = "?"
			qlbl.font_size = 96
			qlbl.outline_size = 18
			qlbl.outline_modulate = Color("123557")
			qlbl.modulate = Color("ffffff")
			qlbl.pixel_size = 0.022
			qlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			qlbl.position = Vector3(0.0, 0.05, 0.0)
			cnode.add_child(qlbl)
			item_cubes.append({"node": cnode, "pos": Vector3(cpos.x, cy, cpos.z), "cd": 0.0})


func roll_item_for_rank(rank: int) -> String:
	if items_catalog.is_empty():
		return "turbo_siren"
	var wkey: String = "w_front" if rank <= 2 else ("w_mid" if rank <= 4 else "w_back")
	var no_cones: bool = bool(mods.get("no_cones", false))
	var lucky_b: int = int(mods.get("lucky_weight", 0))
	var total_w: int = 0
	var weights: Array = []
	for it in items_catalog:
		var iid: String = str(it["id"])
		var w: int = int(it.get(wkey, 2))
		if no_cones and iid == "bouncy_cone":
			w = 0
		if lucky_b > 0 and iid in ["turbo_siren", "homing_ducky", "rainbow_shield", "tow_hook"]:
			w += lucky_b
		weights.append(w)
		total_w += w
	if total_w <= 0:
		return str(items_catalog[randi() % items_catalog.size()]["id"])
	var pick_r: int = randi() % total_w
	var acc: int = 0
	for idx in items_catalog.size():
		acc += int(weights[idx])
		if pick_r < acc:
			return str(items_catalog[idx]["id"])
	return str(items_catalog[0]["id"])


func give_player_item(force_id: String = "") -> void:
	if player_items.size() >= max_item_slots:
		return
	var chosen: String = force_id if force_id != "" else roll_item_for_rank(player_rank)
	if force_id != "" or bool(mods.get("fast_roulette", false)):
		player_items.append(chosen)
	else:
		roulette_t = 0.55
		roulette_pending_id = chosen
	if is_instance_valid(car):
		car.sound("18_magic_sparkle.wav")
	GameManager.haptic(18)


func _grant_stars(amount: int) -> void:
	if amount <= 0:
		return
	var mult: int = 2 if bool(mods.get("star_double", false)) else 1
	var neon_b: int = 1 if str(active_forecast.get("id", "")) == "starry_neon" else 0
	var prev: int = player_stars
	player_stars += (amount + neon_b) * mult
	var every_n: int = int(mods.get("star_turbo_every", 0))
	if every_n > 0 and int(player_stars / every_n) > int(prev / every_n):
		trigger_player_boost(1.4, "⭐ STAR TURBO!")
	var sh_at: int = int(mods.get("star_shield_at", 0))
	if sh_at > 0 and not star_shield_used and player_stars >= sh_at:
		star_shield_used = true
		player_shield_t = maxf(player_shield_t, 3.5 + float(mods.get("shield_dur_bonus", 0.0)))
		passive_banner = "🌈 STAR SHIELD!"
		passive_flash_t = 1.6


func on_player_horn() -> void:
	if state != "racing" or not is_instance_valid(car) or horn_perk_cd > 0.0:
		return
	var hb: float = float(mods.get("horn_boost", 0.0))
	var hs: int = int(mods.get("horn_stars", 0))
	var h_clr: bool = bool(mods.get("horn_clear", false))
	var h_spn: bool = bool(mods.get("horn_spin", false))
	var h_cn: bool = bool(mods.get("horn_drop_cone", false))
	if hb <= 0.0 and hs <= 0 and not h_clr and not h_spn and not h_cn:
		return
	horn_perk_cd = 4.0
	if hb > 0.0:
		trigger_player_boost(hb, "📣 NITRO HORN!")
	if hs > 0:
		_grant_stars(hs)
	if h_clr:
		for i in range(traps.size() - 1, -1, -1):
			if str(traps[i]["owner"]) != "player" and car.position.distance_to(traps[i]["pos"]) < 10.0:
				if is_instance_valid(traps[i]["node"]):
					traps[i]["node"].queue_free()
				traps.remove_at(i)
	if h_spn:
		for ai in rivals:
			if car.position.distance_to(ai.position) < 9.5:
				ai.apply_spin(1.0)
	if h_cn:
		var fwd_h: Vector3 = car.transform.basis.z
		fwd_h.y = 0.0
		_spawn_trap("bouncy_cone", car.position - fwd_h.normalized() * 3.0, "player")


func _find_rival_ahead(max_dist: float = 35.0) -> Node3D:
	if not is_instance_valid(car):
		return null
	var p_sc: float = get_player_progress_score()
	var best: Node3D = null
	var best_d: float = max_dist
	for ai in rivals:
		var d: float = car.position.distance_to(ai.position)
		if d < best_d and ai.get_progress_score() >= p_sc - 0.5:
			best_d = d
			best = ai
	if best == null and not rivals.is_empty():
		for ai in rivals:
			var d: float = car.position.distance_to(ai.position)
			if d < best_d:
				best_d = d
				best = ai
	return best


func _spawn_projectile(kind: String, origin: Vector3, dir: Vector3, owner_tag: String, spd: float, tgt: Node3D = null) -> void:
	var pn := Node3D.new()
	pn.position = origin
	track_root.add_child(pn)
	if kind == "splash_bubble":
		var bsc: float = 1.45 * (1.0 + float(mods.get("bubble_scale", 0.0)))
		var bm: MeshInstance3D = toys.part(pn, Vector3.ZERO, Vector3(bsc, bsc, bsc), "38bdf8", 1)
		bm.set_meta("finish", "emissive_lamp")
	elif kind == "homing_ducky":
		toys.part(pn, Vector3(0, 0.1, 0), Vector3(1.15, 0.85, 1.45), "ffd440", 1)
		toys.part(pn, Vector3(0, 0.72, 0.45), Vector3(0.75, 0.72, 0.75), "ffd440", 1)
		toys.part(pn, Vector3(0, 0.68, 0.85), Vector3(0.38, 0.20, 0.42), "ff6b2b", 1)
	else: # mystery_parcel
		toys.part(pn, Vector3.ZERO, Vector3(1.1, 0.95, 1.1), "d4a373")
		toys.part(pn, Vector3.ZERO, Vector3(1.14, 0.20, 1.14), "e63946")
	projectiles.append({
		"node": pn, "kind": kind, "pos": origin, "vel": dir.normalized() * spd,
		"owner": owner_tag, "ttl": 4.2 if kind != "mystery_parcel" else 1.25,
		"bounces": 2 if kind == "splash_bubble" else 0, "target": tgt, "age": 0.0
	})


func _spawn_trap(kind: String, pos: Vector3, owner_tag: String) -> void:
	var tn := Node3D.new()
	var ty_tr: float = _ground_y(pos.x, pos.z)
	tn.position = Vector3(pos.x, ty_tr, pos.z)
	track_root.add_child(tn)
	var rad: float = 2.0
	var ttl: float = 14.0
	if kind == "bouncy_cone":
		toys.part(tn, Vector3(0, 0.12, 0), Vector3(1.3, 0.24, 1.3), "ff6b2b")
		toys.part(tn, Vector3(0, 0.82, 0), Vector3(0.95, 1.25, 0.95), "ff832a", 4)
		toys.part(tn, Vector3(0, 0.78, 0), Vector3(0.72, 0.22, 0.72), "ffffff", 2)
	elif kind == "boss_boulder":
		rad = 2.35
		toys.part(tn, Vector3(0, 1.05, 0), Vector3(2.2, 1.95, 2.2), "c98a55", 1)
		toys.part(tn, Vector3(0.45, 1.4, 0.35), Vector3(1.1, 0.95, 1.1), "d9a16c", 1)
	elif kind == "boss_ball":
		rad = 2.35
		toys.part(tn, Vector3(0, 1.25, 0), Vector3(2.4, 2.4, 2.4), "ff66b2", 1)
		var stripe: MeshInstance3D = toys.part(tn, Vector3(0, 1.25, 0), Vector3(2.48, 0.55, 2.48), "ffcf44", 2)
		stripe.set_meta("finish", "emissive_lamp")
	elif kind == "boss_parcel":
		rad = 2.15
		toys.part(tn, Vector3(0, 0.85, 0), Vector3(1.75, 1.55, 1.75), "d4a373")
		var rib: MeshInstance3D = toys.part(tn, Vector3(0, 0.85, 0), Vector3(1.82, 0.32, 1.82), "ffd440")
		rib.set_meta("finish", "emissive_lamp")
	elif kind == "boss_crate":
		rad = 2.2
		toys.part(tn, Vector3(0, 0.8, 0), Vector3(1.65, 1.55, 1.65), "38bdf8")
		toys.part(tn, Vector3(0, 2.8, 0), Vector3(2.8, 0.95, 2.8), "fff7db", 1)
	elif kind == "boss_wave":
		rad = 3.2
		ttl = 5.5
		var wv: MeshInstance3D = toys.part(tn, Vector3(0, 0.45, 0), Vector3(4.6, 0.55, 4.6), "22d3ee", 2)
		wv.set_meta("finish", "emissive_lamp")
	elif kind == "boss_steam":
		rad = 3.4
		ttl = 5.5
		for si in 4:
			var sa: float = float(si) * TAU / 4.0
			toys.part(tn, Vector3(cos(sa) * 1.2, 0.95 + float(si % 2) * 0.4, sin(sa) * 1.2), Vector3(2.2, 1.8, 2.2), "f1f5f9", 1)
	else: # soap_suds / foam_puddle
		var ssc: float = 1.0 + float(mods.get("suds_scale", 0.0))
		rad = 3.6 * ssc
		ttl = 6.5
		for si in 5:
			var sa: float = float(si) * TAU / 5.0
			var puff: MeshInstance3D = toys.part(tn, Vector3(cos(sa) * 1.35 * ssc, 0.55 + float(si % 2) * 0.25, sin(sa) * 1.35 * ssc), Vector3(1.9 * ssc, 1.2, 1.9 * ssc), "d8f6ff" if si % 2 == 0 else "6df3c8", 1)
			puff.set_meta("finish", "emissive_lamp")
	traps.append({"node": tn, "kind": kind, "pos": Vector3(pos.x, ty_tr, pos.z), "owner": owner_tag, "ttl": ttl, "r": rad})


func _trigger_boss_hazard() -> void:
	if active_boss.is_empty() or not is_instance_valid(boss_racer) or boss_racer.finished:
		return
	var hz: String = str(active_boss.get("hazard", "foam_puddle"))
	var b_fwd := Vector3(sin(boss_racer.rotation.y), 0.0, cos(boss_racer.rotation.y))
	var b_right := Vector3(-b_fwd.z, 0.0, b_fwd.x)
	var drop_pos: Vector3 = boss_racer.position - b_fwd * 4.2
	var b_icon: String = str(active_boss.get("icon", "👑"))
	var b_name: String = str(active_boss.get("name", "Boss")).to_upper()
	match hz:
		"foam_puddle":
			_spawn_trap("soap_suds", drop_pos, "boss")
		"turbo_cone":
			boss_racer.apply_boost(1.3)
			_spawn_trap("bouncy_cone", drop_pos + b_right * 1.4, "boss")
			_spawn_trap("bouncy_cone", drop_pos - b_right * 1.4, "boss")
		"parcel_drop":
			_spawn_trap("boss_parcel", drop_pos, "boss")
		"rubber_boulder":
			_spawn_trap("boss_boulder", drop_pos, "boss")
		"beach_ball":
			_spawn_trap("boss_ball", drop_pos, "boss")
		"air_crate":
			_spawn_trap("boss_crate", drop_pos, "boss")
		"wave_ripple":
			_spawn_trap("boss_wave", drop_pos, "boss")
		"soap_trail":
			boss_racer.apply_boost(1.15)
			_spawn_trap("soap_suds", drop_pos + b_right * 1.8, "boss")
			_spawn_trap("soap_suds", drop_pos - b_right * 1.8, "boss")
		"steam_cloud":
			boss_racer.apply_boost(1.25)
			_spawn_trap("boss_steam", drop_pos, "boss")
		"rainbow_fireworks":
			# Emperor Siren's 3-Phase Grand Finale!
			var prog: float = float(boss_racer.lap - 1) + float(boss_racer.seg_idx) / float(maxi(1, waypoints.size()))
			boss_racer.boss_phase = 3 if prog >= 1.45 else (2 if prog >= 0.75 else 1)
			if boss_racer.boss_phase == 1:
				_spawn_trap("soap_suds", drop_pos, "boss")
				_spawn_trap("bouncy_cone", drop_pos + b_right * 1.8, "boss")
			elif boss_racer.boss_phase == 2:
				boss_racer.apply_boost(1.35)
				_spawn_trap("boss_ball", drop_pos, "boss")
			else:
				boss_racer.apply_boost(1.5)
				_spawn_trap("bouncy_cone", drop_pos + b_right * 1.6, "boss")
				_spawn_trap("bouncy_cone", drop_pos - b_right * 1.6, "boss")
				if game and game.toybox:
					game.toybox.spawn_confetti_3d(boss_racer.position + Vector3(0, 2.8, 0))
	if car.position.distance_to(boss_racer.position) < 36.0:
		var ph_tag: String = (" PHASE %d!" % [boss_racer.boss_phase]) if hz == "rainbow_fireworks" else ""
		passive_banner = "%s %s: %s%s" % [b_icon, b_name, str(active_boss.get("hazard_name", "HAZARD")).to_upper(), ph_tag]
		passive_flash_t = 1.5
		if game and game.toybox:
			game.toybox.spawn_splash(drop_pos + Vector3(0, 1.0, 0), str(active_boss.get("accent", "ffcf44")), 6)


func use_player_item() -> String:
	if state != "racing" or not is_instance_valid(car):
		return ""
	if roulette_t > 0.0 and roulette_pending_id != "":
		roulette_t = 0.0
		player_items.append(roulette_pending_id)
		roulette_pending_id = ""
	if player_items.is_empty():
		return ""
	var item_id: String = str(player_items.pop_front())
	items_used_count += 1
	# Echo Item upgrade: chance to keep item for an instant bonus shot!
	var echo_c: float = float(mods.get("echo_chance", 0.0))
	if echo_c > 0.0 and randf() < echo_c and player_items.size() < max_item_slots:
		player_items.push_front(item_id)
	var info: Dictionary = get_item_info(item_id)
	passive_banner = str(info["icon"]) + " " + str(info["name"]).to_upper() + "!"
	passive_flash_t = 1.6
	GameManager.haptic(26)
	car.pulse_squash(-3.8)

	# Vehicle Passives triggered on Item Use!
	var pid: String = str(player_profile.get("passive_id", ""))
	if pid == "special_delivery":
		_grant_stars(1)
	elif pid == "cargo_ramp_dump":
		_grant_stars(2)

	var fwd: Vector3 = car.transform.basis.z
	if car.twin_stick and car.right_stick.length() > 0.35:
		fwd = Vector3(car.right_stick.x, 0.0, car.right_stick.y)
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var right_v := Vector3(-fwd.z, 0.0, fwd.x)
	var f_id_u: String = str(active_forecast.get("id", "sunny_turbo"))
	var boost_m: float = (1.0 + float(mods.get("boost_dur_pct", 0.0))) * (1.25 if f_id_u == "rainbow_shower" else 1.0)
	var fire_times: int = 2 if (int(mods.get("frenzy_every", 0)) > 0 and items_used_count % int(mods.get("frenzy_every", 3)) == 0) else 1

	for _ft in fire_times:
		match item_id:
			"turbo_siren":
				var td: float = (2.2 + (0.9 if bool(mods.get("double_turbo", false)) else 0.0)) * boost_m
				trigger_player_boost(td, "🚀 TURBO SIREN!")
			"splash_bubble":
				var b_spd: float = (31.0 if pid == "hose_boost" else 24.0) * (1.0 + float(mods.get("bubble_speed_pct", 0.0))) * (1.25 if f_id_u == "rainy_drift" else 1.0)
				var b_cnt: int = 1 + int(mods.get("bubble_count", 0))
				for bi in b_cnt:
					var spread: float = (float(bi) - float(b_cnt - 1) * 0.5) * 0.22
					var bdir: Vector3 = fwd.rotated(Vector3.UP, spread)
					_spawn_projectile("splash_bubble", car.position + bdir * 2.4 + Vector3(0, 1.0, 0), bdir, "player", b_spd)
				if float(mods.get("shot_boost", 0.0)) > 0.0:
					trigger_player_boost(float(mods.get("shot_boost", 0.0)))
				car.sound("15_slide_whistle_up.wav")
			"homing_ducky":
				var d_cnt: int = 1 + int(mods.get("ducky_count", 0))
				var d_spd: float = 22.0 * (1.0 + float(mods.get("ducky_speed_pct", 0.0)))
				var tgt: Node3D = _find_rival_ahead(45.0)
				for di in d_cnt:
					_spawn_projectile("homing_ducky", car.position + fwd * (2.5 + float(di) * 1.4) + Vector3(0, 0.8, 0), fwd, "player", d_spd, tgt)
				car.sound("08_boing_spring.wav")
			"bouncy_cone":
				var c_cnt: int = 1 + int(mods.get("cone_count", 0))
				for ci in c_cnt:
					var lat: float = (float(ci) - float(c_cnt - 1) * 0.5) * 1.8
					_spawn_trap("bouncy_cone", car.position - fwd * 3.0 + right_v * lat, "player")
				car.sound("08_boing_spring.wav")
			"soap_suds":
				_spawn_trap("soap_suds", car.position - fwd * 3.5, "player")
				if bool(mods.get("suds_bubble", false)):
					_spawn_projectile("splash_bubble", car.position + fwd * 2.4 + Vector3(0, 1.0, 0), fwd, "player", 24.0)
				car.sound("18_magic_sparkle.wav")
			"star_magnet":
				player_magnet_t = maxf(player_magnet_t, 6.0 + float(mods.get("magnet_dur_bonus", 0.0)))
				car.sound("18_magic_sparkle.wav")
			"rainbow_shield":
				player_shield_t = maxf(player_shield_t, 5.5 + float(mods.get("shield_dur_bonus", 0.0)))
				car.sound("20_trumpet_charge.wav")
				if game and game.toybox:
					game.toybox.spawn_confetti_3d(car.position + Vector3(0, 2.0, 0))
			"tow_hook":
				var rng_d: float = (36.0 if pid == "winch_slingshot" else 24.0) * (1.0 + float(mods.get("tow_range_pct", 0.0)))
				var hook_tgt: Node3D = _find_rival_ahead(rng_d)
				if float(mods.get("tow_shield", 0.0)) > 0.0:
					player_shield_t = maxf(player_shield_t, float(mods.get("tow_shield", 0.0)))
				if hook_tgt != null:
					tow_cable_target = hook_tgt
					tow_cable_t = 0.85
					trigger_player_boost(1.6 * boost_m, "🪝 TOW SLINGSHOT!")
				else:
					trigger_player_boost(1.3 * boost_m, "🪝 HOOK BOOST!")
			"mystery_parcel":
				_spawn_projectile("mystery_parcel", car.position + fwd * 2.2 + Vector3(0, 1.8, 0), fwd, "player", 18.0)
				if int(mods.get("parcel_stars", 0)) > 0:
					_grant_stars(int(mods.get("parcel_stars", 0)))
				if float(mods.get("parcel_boost", 0.0)) > 0.0:
					trigger_player_boost(float(mods.get("parcel_boost", 0.0)))
				car.sound("08_boing_spring.wav")
			"storm_cloud":
				var leader = null
				var best_sc: float = -1.0
				for ai in rivals:
					var sc_a: float = ai.get_progress_score()
					if sc_a > best_sc:
						best_sc = sc_a
						leader = ai
				if leader != null:
					if is_instance_valid(storm_node):
						storm_node.queue_free()
					storm_node = Node3D.new()
					track_root.add_child(storm_node)
					toys.part(storm_node, Vector3(0, 0, 0), Vector3(2.4, 1.1, 1.8), "475569", 1)
					toys.part(storm_node, Vector3(-0.7, 0.2, 0.2), Vector3(1.6, 0.9, 1.4), "334155", 1)
					var bolt: MeshInstance3D = toys.part(storm_node, Vector3(0, -1.1, 0), Vector3(0.35, 1.5, 0.35), "ffcf44")
					bolt.set_meta("finish", "emissive_lamp")
					storm_target = leader
					storm_t = 2.8
					leader.shrink_t = maxf(leader.shrink_t, 2.8)
					car.sound("19_robot_beep.wav")
			"mega_spring":
				car.jumping = 1.0
				_on_player_takeoff()
				var jb: float = (1.4 + float(mods.get("jump_boost", 0.0))) * boost_m
				trigger_player_boost(jb, "🦘 MEGA SPRING HOP!")
				car.sound("15_slide_whistle_up.wav")
			"convoy_horn":
				horn_ring_t = 0.65
				if is_instance_valid(horn_ring_node):
					horn_ring_node.position = car.position
					horn_ring_node.scale = Vector3.ONE
					horn_ring_node.visible = true
				car.sound("02_big_air_horn.wav")
				var h_rad: float = 11.0 * (1.0 + float(mods.get("horn_radius_pct", 0.0)))
				if float(mods.get("horn_item_boost", 0.0)) > 0.0:
					trigger_player_boost(float(mods.get("horn_item_boost", 0.0)))
				for ai in rivals:
					if car.position.distance_to(ai.position) < h_rad:
						ai.apply_spin(1.2)
						if bool(mods.get("horn_shrink", false)):
							ai.shrink_t = maxf(ai.shrink_t, 2.2)
				for i in range(projectiles.size() - 1, -1, -1):
					if str(projectiles[i]["owner"]) != "player" and car.position.distance_to(projectiles[i]["pos"]) < h_rad + 1.0:
						if is_instance_valid(projectiles[i]["node"]):
							projectiles[i]["node"].queue_free()
						projectiles.remove_at(i)
	return item_id


# Every jump counts: Mega Spring, stunt ramps, moon & log ramps and auto-hops.
func _on_player_takeoff() -> void:
	player_airborne = true
	jumps_count += 1
	var fwd: Vector3 = car.transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if float(mods.get("jump_boost", 0.0)) > 0.0:
		trigger_player_boost(float(mods["jump_boost"]))
	if int(mods.get("jump_stars", 0)) > 0:
		_grant_stars(int(mods["jump_stars"]))
	if bool(mods.get("jump_spin", false)):
		for ai in rivals:
			if car.position.distance_to(ai.position) < 9.0:
				ai.apply_spin(1.0)
	if bool(mods.get("jump_suds", false)):
		_spawn_trap("soap_suds", car.position - fwd * 2.5, "player")
	if bool(mods.get("jump_ducky", false)):
		_spawn_projectile("homing_ducky", car.position + fwd * 2.4 + Vector3(0, 1.0, 0), fwd, "player", 22.0, _find_rival_ahead(40.0))
	var jsh: int = int(mods.get("jump_shield_every", 0))
	if jsh > 0 and jumps_count % jsh == 0:
		player_shield_t = maxf(player_shield_t, 3.0)


func trigger_player_boost(dur: float, label_txt: String = "") -> void:
	player_boost_t = maxf(player_boost_t, dur)
	if label_txt != "":
		passive_banner = label_txt
		passive_flash_t = 1.6
	if is_instance_valid(car):
		car.pulse_squash(-4.2)
		car.sound("18_magic_sparkle.wav")
	GameManager.haptic(24)
	if game and game.toybox and is_instance_valid(car):
		game.toybox.spawn_splash(car.position + Vector3(0, 0.9, 0), "ffcf44", 6)


func get_player_progress_score() -> float:
	return 1000000.0 - player_finish_time if player_finished else player_prog


func tick(dt: float, clock: float) -> void:
	if state == "inactive" or not is_instance_valid(car):
		return
	passive_flash_t = maxf(0.0, passive_flash_t - dt)
	bump_cd = maxf(0.0, bump_cd - dt)
	splash_cd = maxf(0.0, splash_cd - dt)

	# Spin collectible Track Stars & Wave 3D Victory Flags!
	for fi in flag_nodes.size():
		var fn: Node3D = flag_nodes[fi]
		if is_instance_valid(fn):
			fn.rotation.y = sin(clock * 4.8 + float(fi) * 1.7) * 0.35
	for ts in track_stars:
		if not bool(ts["taken"]) and is_instance_valid(ts["node"]):
			ts["node"].rotation.y += dt * 3.2
			ts["node"].position.y = float(ts["pos"].y) + 1.05 + sin(clock * 4.0 + float(ts["pos"].x)) * 0.25

	# Celebratory 3D Finish-Line Sky Fireworks!
	if state == "finished":
		firework_cd -= dt
		if firework_cd <= 0.0:
			firework_cd = 0.65
			if game and game.toybox and is_instance_valid(car):
				var fw_off := Vector3(randf_range(-6.0, 6.0), randf_range(3.5, 6.5), randf_range(-6.0, 6.0))
				game.toybox.spawn_confetti_3d(car.position + fw_off)
		return

	# COUNTDOWN PHASE (3... 2... 1... GO!)
	if state == "countdown":
		countdown_t -= dt
		var cur_i: int = ceili(countdown_t)
		if cur_i < last_countdown_int and cur_i >= 1 and cur_i <= 3:
			last_countdown_int = cur_i
			car.sound("19_robot_beep.wav")
			GameManager.haptic(18)
			for li in countdown_lamps.size():
				var lm: MeshInstance3D = countdown_lamps[li]
				if is_instance_valid(lm):
					var lit: bool = li < (4 - cur_i)
					lm.material_override = toys.get_mat("ff424b" if lit else "334155")
		if countdown_t <= 0.0:
			state = "racing"
			car.enabled = true
			for lm in countdown_lamps:
				if is_instance_valid(lm):
					lm.material_override = toys.get_mat("22c55e")
			car.sound("20_trumpet_charge.wav")
			GameManager.haptic(35)
			car.pulse_squash(-4.5)
			# Start-of-race Roguelite Upgrade Triggers!
			if float(mods.get("start_boost", 0.0)) > 0.0:
				trigger_player_boost(float(mods.get("start_boost", 0.0)), "🚀 ROCKET START!")
			if float(mods.get("start_shield", 0.0)) > 0.0:
				player_shield_t = maxf(player_shield_t, float(mods.get("start_shield", 0.0)))
			last_car_yaw = car.rotation.y
			if not active_boss.is_empty():
				VoiceManager.named("Watch out, {kid}! A Boss Car is on the track!")
			else:
				VoiceManager.named("Three, two, one, GO, {kid}!")
		return

	race_time += dt
	horn_perk_cd = maxf(0.0, horn_perk_cd - dt)
	# Periodic Roguelite Timers (Auto-Cone, Golden Trail Stars, Baron's Magic Mailbag!)
	if state == "racing":
		if float(mods.get("auto_cone_s", 0.0)) > 0.0:
			auto_cone_t -= dt
			if auto_cone_t <= 0.0:
				auto_cone_t = float(mods.get("auto_cone_s", 10.0))
				var f_ac: Vector3 = car.transform.basis.z
				f_ac.y = 0.0
				_spawn_trap("bouncy_cone", car.position - f_ac.normalized() * 3.0, "player")
		if float(mods.get("auto_star_s", 0.0)) > 0.0:
			auto_star_t -= dt
			if auto_star_t <= 0.0:
				auto_star_t = float(mods.get("auto_star_s", 6.0))
				_grant_stars(1)
		if float(mods.get("auto_item_s", 0.0)) > 0.0:
			auto_item_t -= dt
			if auto_item_t <= 0.0:
				auto_item_t = float(mods.get("auto_item_s", 8.0))
				give_player_item()
		if bool(mods.get("comeback_shield", false)) and not comeback_shield_used and player_rank >= 5 and player_lap >= 2:
			comeback_shield_used = true
			player_shield_t = maxf(player_shield_t, 4.5 + float(mods.get("shield_dur_bonus", 0.0)))
			passive_banner = "🌈 GUARDIAN ANGEL!"
			passive_flash_t = 1.6
	player_boost_t = maxf(0.0, player_boost_t - dt)
	player_shield_t = maxf(0.0, player_shield_t - dt)
	player_magnet_t = maxf(0.0, player_magnet_t - dt)
	player_spin_t = maxf(0.0, player_spin_t - dt)
	if roulette_t > 0.0:
		roulette_t = maxf(0.0, roulette_t - dt)
		if roulette_t <= 0.0 and roulette_pending_id != "":
			if player_items.size() < max_item_slots:
				player_items.append(roulette_pending_id)
			roulette_pending_id = ""
			car.sound("18_magic_sparkle.wav")
	_apply_player_vehicle_stats()
	if player_spin_t > 0.0 and is_instance_valid(car.model):
		car.model.rotation.y += dt * 12.0
	elif is_instance_valid(car.model):
		car.model.rotation.y = lerp_angle(car.model.rotation.y, 0.0, minf(1.0, dt * 10.0))

	# Milestone 7: Turbo Drift Sparks (Blue -> Gold -> Rainbow) & Air-Time Trick Boosts!
	if state == "racing":
		var yaw_rate: float = absf(angle_difference(last_car_yaw, car.rotation.y)) / maxf(0.01, dt)
		last_car_yaw = car.rotation.y
		var spd_now: float = car.velocity.length()
		drift_spark_cd = maxf(0.0, drift_spark_cd - dt)
		var twin_drift: bool = car.twin_stick and car.right_drift_active and spd_now > 5.0
		if (yaw_rate > 1.35 or twin_drift) and spd_now > 5.5 and not car.flight and car.jumping <= 0.0:
			drift_charge = minf(2.4, drift_charge + dt * (1.35 if twin_drift else 1.0) * (1.4 if str(player_profile.get("passive_id", "")) == "hydro_interceptor" else 1.0))
			if drift_charge >= 0.55 and drift_spark_cd <= 0.0:
				drift_spark_cd = 0.14
				var sp_col: String = "ff66b2" if drift_charge >= 2.0 else ("ffcf44" if drift_charge >= 1.25 else "38bdf8")
				if game and game.toybox:
					game.toybox.spawn_splash(car.position - car.transform.basis.z * 1.9 + Vector3(0, 0.35, 0), sp_col, 3)
		else:
			if drift_charge >= 0.55:
				var d_dur: float = 1.95 if drift_charge >= 2.0 else (1.35 if drift_charge >= 1.25 else 0.85)
				var d_lbl: String = "🌈 RAINBOW DRIFT!" if drift_charge >= 2.0 else ("⚡ GOLD DRIFT!" if drift_charge >= 1.25 else "💧 DRIFT TURBO!")
				trigger_player_boost(d_dur, d_lbl)
				if bool(mods.get("drift_spark", false)):
					_grant_stars(1)
			drift_charge = maxf(0.0, drift_charge - dt * 3.0)
		if car.jumping > 0.0 and not player_airborne and not car.flight:
			_on_player_takeoff()
		elif car.jumping <= 0.0:
			player_airborne = false
		# Air-Time Trick Detection (Stunt Ramps & Mega Spring!)
		if car.jumping > 0.15 and not car.flight:
			air_trick_active = true
			if is_instance_valid(car.model):
				car.model.rotation.z = sin(clock * 14.0) * 0.28
		elif air_trick_active and car.jumping <= 0.05:
			air_trick_active = false
			_grant_stars(2)
			trigger_player_boost(1.15, "✨ AIR TRICK! +2 STARS!")
			if game and game.toybox:
				game.toybox.spawn_confetti_3d(car.position + Vector3(0, 1.8, 0))

	# Update Player Track Spline Progress & Lap Counter
	var cp: Vector3 = car.position
	var n_wp: int = waypoints.size()
	var best_seg: int = player_seg_idx
	var best_d2: float = 1e12
	var best_proj: Vector3 = cp
	var best_t: float = 0.0
	for k in range(-2, 5):
		var si: int = posmod(player_seg_idx + k, n_wp)
		var pa: Vector3 = waypoints[si]
		var pb: Vector3 = waypoints[(si + 1) % n_wp]
		var sv: Vector3 = pb - pa
		sv.y = 0.0
		var sl2: float = maxf(0.01, sv.length_squared())
		var t: float = clampf(((cp - pa).dot(sv)) / sl2, 0.0, 1.0)
		var proj: Vector3 = pa + sv * t
		var d2: float = Vector2(cp.x - proj.x, cp.z - proj.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_seg = si
			best_proj = proj
			best_t = t

	# Signed progress: the grid sits behind the line, so rolling over it at GO must not count as a lap,
	# and neither must reversing over the line and back.
	player_prog += wrapf((float(best_seg) + best_t) - (float(player_seg_idx) + player_seg_t), -float(n_wp) * 0.5, float(n_wp) * 0.5)
	player_seg_idx = best_seg
	player_seg_t = best_t
	if player_prog >= float(player_lap * n_wp) and not player_finished:
		if player_lap >= total_laps:
			_finish_player_race()
		else:
			player_lap += 1
			# Respawn track stars for Lap 2 + Lap Roguelite Bonuses!
			for ts in track_stars:
				ts["taken"] = false
				if is_instance_valid(ts["node"]):
					ts["node"].visible = true
			if int(mods.get("lap_bonus_stars", 0)) > 0:
				_grant_stars(int(mods.get("lap_bonus_stars", 0)))
			if float(mods.get("lap_shield", 0.0)) > 0.0:
				player_shield_t = maxf(player_shield_t, float(mods.get("lap_shield", 0.0)))
			if bool(mods.get("lap_item_refill", false)):
				give_player_item()
			if player_lap >= total_laps:
				trigger_player_boost(1.5, "🏁 FINAL LAP!")
				VoiceManager.named("Final lap, {kid}! Go, go, go!")
			else:
				trigger_player_boost(1.4, "LAP %d / %d!" % [player_lap, total_laps])
			car.sound("20_trumpet_charge.wav")

	# Little Driver Assist: soft invisible road guide rails so toddlers never get stuck!
	if assist_mode and state == "racing":
		var off_vec: Vector3 = best_proj - cp
		off_vec.y = 0.0
		var off_dist: float = off_vec.length()
		if off_dist > road_half_width:
			var pull: float = clampf((off_dist - road_half_width) * 7.5, 0.0, 14.0)
			car.velocity += off_vec.normalized() * pull * dt

	# Check Boost Pads!
	var f_id_t: String = str(active_forecast.get("id", "sunny_turbo"))
	var pad_wx: float = 1.35 if f_id_t == "sunny_turbo" else (1.25 if f_id_t == "rainbow_shower" else 1.0)
	for bp in boost_pads:
		bp["cd"] = maxf(0.0, float(bp["cd"]) - dt)
		if float(bp["cd"]) <= 0.0 and Vector2(cp.x - bp["pos"].x, cp.z - bp["pos"].z).length() < 3.4:
			bp["cd"] = 1.6
			var pd: float = 1.45 * (1.0 + float(mods.get("pad_dur_pct", 0.0))) * pad_wx
			trigger_player_boost(pd, "TURBO BOOST!")
			if str(player_profile.get("passive_id", "")) == "rubble_drop":
				_spawn_trap("bouncy_cone", cp - car.transform.basis.z * 3.4, "player")

	# Check Checkpoint Arches (Airlift Tailwind Glide + Carnival Fanfare upgrades!)
	for ca in checkpoint_arches:
		ca["cd"] = maxf(0.0, float(ca["cd"]) - dt)
		if float(ca["cd"]) <= 0.0 and Vector2(cp.x - ca["pos"].x, cp.z - ca["pos"].z).length() < 4.5:
			ca["cd"] = 3.0
			var ab: float = float(mods.get("arch_boost", 0.0))
			if str(player_profile.get("passive_id", "")) == "tailwind_glide":
				ab = maxf(ab, 1.8)
			if ab > 0.0:
				trigger_player_boost(ab, "ARCH FANFARE!")
			if int(mods.get("arch_stars", 0)) > 0:
				_grant_stars(int(mods.get("arch_stars", 0)))

	# Collect Golden Track Stars (expanded by Pocket/Supernova Magnet & Star Magnet item!)
	var star_rad: float = 3.2 + float(mods.get("star_magnet_r", 0.0))
	if player_magnet_t > 0.0:
		star_rad = maxf(star_rad, 16.0)
	if car.jumping > 0.0 and str(player_profile.get("passive_id", "")) == "sky_hook":
		star_rad = maxf(star_rad, 10.0)
	for ts in track_stars:
		if not bool(ts["taken"]):
			var s_dist: float = Vector2(cp.x - ts["pos"].x, cp.z - ts["pos"].z).length()
			if s_dist < star_rad and s_dist > 2.2 and is_instance_valid(ts["node"]):
				ts["pos"] = Vector3(ts["pos"]).lerp(cp, minf(1.0, dt * 7.5))
				ts["node"].position = Vector3(ts["pos"].x, _ground_y(ts["pos"].x, ts["pos"].z) + 1.05, ts["pos"].z)
			if s_dist < 3.4:
				ts["taken"] = true
				if is_instance_valid(ts["node"]):
					ts["node"].visible = false
				_grant_stars(1)
				car.sound("18_magic_sparkle.wav")
				GameManager.haptic(14)

	# Tick Spinning Rainbow "?" Item Cubes!
	var cube_cd_time: float = 2.6 if f_id_t == "rainbow_shower" else 5.0
	for ic in item_cubes:
		ic["cd"] = maxf(0.0, float(ic["cd"]) - dt)
		var cnode: Node3D = ic["node"]
		if is_instance_valid(cnode):
			cnode.visible = float(ic["cd"]) <= 0.0
			if cnode.visible:
				cnode.rotation.y += dt * 2.4
				cnode.position.y = float(ic["pos"].y) + 1.35 + sin(clock * 3.6 + float(ic["pos"].x)) * 0.22
				if state == "racing" and Vector2(cp.x - ic["pos"].x, cp.z - ic["pos"].z).length() < 3.0:
					ic["cd"] = cube_cd_time
					if int(mods.get("cube_stars", 0)) > 0:
						_grant_stars(int(mods.get("cube_stars", 0)))
					if player_items.size() < max_item_slots and roulette_t <= 0.0:
						give_player_item()
					else:
						_grant_stars(1)
						car.sound("18_magic_sparkle.wav")

	# Tick Rainbow Shield Aura, Tow Hook Cable, Storm Cloud, & Horn Shockwave Ring!
	if is_instance_valid(shield_aura):
		shield_aura.visible = player_shield_t > 0.0
		if shield_aura.visible:
			shield_aura.position = cp
			shield_aura.rotation.y += dt * 5.2
	if tow_cable_t > 0.0 and is_instance_valid(tow_cable_target) and is_instance_valid(tow_cable_mesh):
		tow_cable_t = maxf(0.0, tow_cable_t - dt)
		var a_p: Vector3 = cp + Vector3(0, 1.1, 0)
		var b_p: Vector3 = tow_cable_target.position + Vector3(0, 1.0, 0)
		var tv: Vector3 = b_p - a_p
		tow_cable_mesh.visible = tow_cable_t > 0.0
		tow_cable_mesh.position = (a_p + b_p) * 0.5
		tow_cable_mesh.scale = Vector3(0.18, maxf(0.2, tv.length()), 0.18)
		if tv.length() > 0.1:
			tow_cable_mesh.quaternion = Quaternion(Vector3.UP, tv.normalized())
			car.velocity = car.velocity.lerp(tv.normalized() * (car.max_speed * 1.45), minf(1.0, dt * 8.0))
	elif is_instance_valid(tow_cable_mesh):
		tow_cable_mesh.visible = false
	if storm_t > 0.0 and is_instance_valid(storm_node) and is_instance_valid(storm_target):
		storm_t = maxf(0.0, storm_t - dt)
		storm_node.position = storm_target.position + Vector3(0, 4.4 + sin(clock * 8.0) * 0.2, 0)
		if storm_t <= 0.0:
			storm_node.queue_free()
			storm_node = null
			storm_target = null
	if horn_ring_t > 0.0 and is_instance_valid(horn_ring_node):
		horn_ring_t = maxf(0.0, horn_ring_t - dt)
		var p_hr: float = 1.0 - (horn_ring_t / 0.65)
		horn_ring_node.position = cp
		horn_ring_node.scale = Vector3(1.0 + p_hr * 8.5, 1.0, 1.0 + p_hr * 8.5)
		horn_ring_node.visible = horn_ring_t > 0.0

	# Tick Projectiles (Splash Bubbles, Homing Rubber Duckies, Mystery Parcels)!
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		pr["ttl"] = float(pr["ttl"]) - dt
		pr["age"] = float(pr["age"]) + dt
		var pn: Node3D = pr["node"]
		var p_vel: Vector3 = pr["vel"]
		var p_pos: Vector3 = pr["pos"]
		if str(pr["kind"]) == "homing_ducky" and is_instance_valid(pr["target"]):
			var aim_v: Vector3 = (pr["target"].position - p_pos)
			aim_v.y = 0.0
			if aim_v.length() > 0.2:
				var turn_r: float = 10.0 if str(player_profile.get("passive_id", "")) == "spotlight_lock" else 5.5
				p_vel = p_vel.lerp(aim_v.normalized() * p_vel.length(), minf(1.0, dt * turn_r))
				pr["vel"] = p_vel
		p_pos += p_vel * dt
		if str(pr["kind"]) == "mystery_parcel":
			p_pos.y = 0.7 + sin(clampf(float(pr["age"]) / 1.25, 0.0, 1.0) * PI) * 4.2
		pr["pos"] = p_pos
		if is_instance_valid(pn):
			pn.position = p_pos
			pn.rotation.y += dt * 7.5
		var hit_any: bool = false
		if str(pr["owner"]) == "player":
			for ai in rivals:
				if Vector2(p_pos.x - ai.position.x, p_pos.z - ai.position.z).length() < 2.4:
					ai.apply_spin(1.25)
					hit_any = true
					if float(mods.get("splash_to_turbo", 0.0)) > 0.0:
						trigger_player_boost(float(mods.get("splash_to_turbo", 0.0)), "💧 SPLASH TURBO!")
					if int(mods.get("hit_bonus_stars", 0)) > 0:
						_grant_stars(int(mods.get("hit_bonus_stars", 0)))
					car.sound("08_boing_spring.wav")
					if game and game.toybox:
						game.toybox.spawn_splash(ai.position + Vector3(0, 1.2, 0), "38bdf8", 7)
					break
		if hit_any or float(pr["ttl"]) <= 0.0:
			if str(pr["kind"]) == "mystery_parcel":
				_spawn_trap("bouncy_cone", p_pos + Vector3(1.5, 0, 0), "player")
				_spawn_trap("bouncy_cone", p_pos + Vector3(-1.5, 0, 0), "player")
				if game and game.toybox:
					game.toybox.spawn_confetti_3d(p_pos + Vector3(0, 1.0, 0))
			if is_instance_valid(pn):
				pn.queue_free()
			projectiles.remove_at(i)

	# Tick Traps (Bouncy Cones & Soap Suds Clouds)!
	for i in range(traps.size() - 1, -1, -1):
		var tr: Dictionary = traps[i]
		tr["ttl"] = float(tr["ttl"]) - dt
		var tr_pos: Vector3 = tr["pos"]
		var tr_rad: float = float(tr["r"])
		var consumed: bool = false
		for ai in rivals:
			if Vector2(tr_pos.x - ai.position.x, tr_pos.z - ai.position.z).length() < tr_rad:
				var mine: bool = str(tr["owner"]) == "player"
				if mine and not bool(tr.get("paid", false)) and int(mods.get("trap_bonus_stars", 0)) > 0:
					tr["paid"] = true
					_grant_stars(int(mods["trap_bonus_stars"]))
				if str(tr["kind"]) == "bouncy_cone":
					ai.apply_spin(1.1 * (1.0 + (float(mods.get("trap_spin_pct", 0.0)) if mine else 0.0)))
					consumed = true
					break
				else:
					ai.shrink_t = maxf(ai.shrink_t, 0.6)
		if not consumed and str(tr["kind"]) == "soap_suds" and bool(mods.get("suds_speed_self", false)) and player_boost_t <= 0.0:
			if Vector2(tr_pos.x - cp.x, tr_pos.z - cp.z).length() < tr_rad:
				trigger_player_boost(1.2, "🧼 SUDSY SLIPSTREAM!")
		# Check Player vs AI-dropped Cones (respects Bulldozer smash, Excavator scoop, Hovering helicopters, Jump & Rainbow Shield!)
		if not consumed and str(tr["owner"]) != "player" and not car.flight and car.jumping <= 0.0:
			if Vector2(tr_pos.x - cp.x, tr_pos.z - cp.z).length() < tr_rad:
				var pid_t: String = str(player_profile.get("passive_id", ""))
				if player_shield_t > 0.0 or bool(mods.get("cone_smash", false)):
					consumed = true
					if game and game.toybox:
						game.toybox.spawn_splash(tr_pos + Vector3(0, 0.8, 0), "ffcf44", 5)
				elif bool(mods.get("cone_to_star", false)):
					consumed = true
					_grant_stars(2)
					car.sound("18_magic_sparkle.wav")
				elif bool(mods.get("cone_auto_hop", false)):
					car.jumping = 0.75
					car.sound("15_slide_whistle_up.wav")
				elif pid_t == "scoop_and_toss":
					consumed = true
					give_player_item()
					passive_banner = "SCOOP & TOSS!"
					passive_flash_t = 1.4
				elif str(tr["kind"]) in ["bouncy_cone", "boss_boulder", "boss_ball", "boss_parcel", "boss_crate", "boss_wave", "boss_steam"]:
					consumed = true
					if str(tr["kind"]) == "boss_parcel":
						_grant_stars(2)
					var rec_m: float = maxf(0.25, 1.0 - float(mods.get("recovery_pct", 0.0)))
					var spin_d: float = (0.45 if pid_t == "rapid_recovery" else 0.88) * rec_m
					player_spin_t = maxf(player_spin_t, spin_d)
					if float(mods.get("comeback_boost", 0.0)) > 0.0:
						trigger_player_boost(float(mods.get("comeback_boost", 0.0)), "🔥 PHOENIX BOOST!")
					car.sound("08_boing_spring.wav")
					GameManager.haptic(24)
		if consumed or float(tr["ttl"]) <= 0.0:
			if is_instance_valid(tr["node"]):
				tr["node"].queue_free()
			traps.remove_at(i)

	# Telegraphed Boss Car Signature Hazards! (Gentle spacing in Assist Mode!)
	if state == "racing" and not active_boss.is_empty() and is_instance_valid(boss_racer) and not boss_racer.finished:
		boss_hazard_cd -= dt
		if boss_hazard_cd <= 0.0:
			boss_hazard_cd = float(active_boss.get("hazard_cd", 4.5)) + (1.8 if assist_mode else 0.0)
			_trigger_boss_hazard()

	# Playful AI Item Drops (gentle in Little Driver Assist!)
	ai_item_cd -= dt
	if state == "racing" and ai_item_cd <= 0.0 and not rivals.is_empty():
		ai_item_cd = 7.5 if assist_mode else 4.2
		var rv_ai = rivals[randi() % rivals.size()]
		if randf() < 0.55:
			rv_ai.apply_boost(1.2)
		else:
			_spawn_trap("bouncy_cone", rv_ai.position - Vector3(sin(rv_ai.rotation.y), 0, cos(rv_ai.rotation.y)) * 3.0, "ai")

	# Tick All 5 AI Rivals + Bumper & Slipstream Passives!
	var p_score: float = get_player_progress_score()
	var drafting: bool = false
	var tp_ai = (game.dino_world if is_dino_track else (game.moon_world if is_moon_track else game.zones)) if game else null
	for ai in rivals:
		ai.tick(dt, clock, race_time, p_score, assist_mode, tp_ai)
		# AI hits Boost Pads too!
		for bp in boost_pads:
			if Vector2(ai.position.x - bp["pos"].x, ai.position.z - bp["pos"].z).length() < 2.8:
				ai.apply_boost(1.1)
		# Police Car Pursuit Slipstream check
		var to_ai: Vector3 = ai.position - cp
		to_ai.y = 0.0
		var d_ai: float = to_ai.length()
		if state == "racing" and d_ai > 2.5 and d_ai < 11.0 and to_ai.normalized().dot(car.transform.basis.z) > 0.78:
			drafting = true
		# Helicopter passives: Bucket Splash soaks rivals below, Heavy Downwash blows them aside
		var pid_h: String = str(player_profile.get("passive_id", ""))
		if pid_h == "bucket_splash" and d_ai < 3.4 and ai.spin_t <= 0.0 and splash_cd <= 0.0:
			splash_cd = 3.0
			ai.apply_spin(0.9)
			if game and game.toybox:
				game.toybox.spawn_splash(ai.position + Vector3(0, 1.4, 0), "38bdf8", 7)
		elif pid_h == "heavy_downwash" and d_ai < 5.0 and d_ai > 0.05:
			ai.position += to_ai / d_ai * dt * 3.0
		# Friendly weighted bumper push between Player & Rivals!
		if state == "racing" and d_ai < 2.35 and d_ai > 0.05 and bump_cd <= 0.0:
			bump_cd = 0.45
			var push_dir: Vector3 = to_ai / d_ai
			var p_w: float = float(player_profile.get("weight", 3)) + float(mods.get("bump_power", 0.0)) * 4.0
			var heavy: bool = p_w >= ai.weight
			ai.position += push_dir * (1.35 if heavy else 0.65)
			if int(mods.get("bump_stars", 0)) > 0:
				_grant_stars(int(mods.get("bump_stars", 0)))
			if float(mods.get("bump_boost", 0.0)) > 0.0:
				trigger_player_boost(float(mods.get("bump_boost", 0.0)))
			if player_shield_t > 0.0 or bool(mods.get("bump_spin", false)) or (bool(mods.get("boost_bash", false)) and player_boost_t > 0.0):
				ai.apply_spin(1.1)
				if game and game.toybox and player_shield_t > 0.0:
					game.toybox.spawn_confetti_3d(ai.position + Vector3(0, 1.5, 0))
				passive_banner = "🌈 RAINBOW BASH!" if player_shield_t > 0.0 else str(player_profile.get("passive_name", "BUMPER BASH!"))
				passive_flash_t = 1.2
			else:
				car.kick = -push_dir * (1.2 if heavy else 2.2)
			car.pulse_squash(3.0)
			GameManager.haptic(20)
			if is_instance_valid(car.bump_sfx) and not car.bump_sfx.playing:
				car.bump_sfx.play()

	if drafting and (str(player_profile.get("passive_id", "")) == "pursuit_slipstream" or bool(mods.get("slipstream_all", false))):
		slipstream_t += dt
		if slipstream_t >= 1.1:
			slipstream_t = 0.0
			trigger_player_boost(1.5, "PURSUIT SLIPSTREAM!")
	else:
		slipstream_t = maxf(0.0, slipstream_t - dt * 0.8)

	# Compute Live 1st–6th Standings!
	var board: Array = [{"name": GameManager.kid, "is_player": true, "vehicle": player_vehicle, "score": p_score}]
	for ai in rivals:
		board.append({"name": ai.display_name, "is_player": false, "vehicle": ai.vehicle_type, "score": ai.get_progress_score()})
	board.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	podium_order = board
	for idx in board.size():
		if bool(board[idx]["is_player"]):
			player_rank = idx + 1
			break


func _finish_player_race() -> void:
	player_finished = true
	player_finish_time = race_time
	player_rank = 1
	for ai in rivals:
		if ai.finished:
			player_rank += 1
	state = "finished"
	car.enabled = false
	car.steering = false
	car.velocity = Vector3.ZERO
	var reward_stars: int = maxi(1, 4 - player_rank)
	var rank_pts: Array = [10, 7, 5, 3, 2, 1]
	cup_points += int(rank_pts[clampi(player_rank - 1, 0, 5)])
	firework_cd = 0.2
	# Check Boss Car Defeat! (Player finished ahead of Boss Car or placed 1st!)
	if not active_boss.is_empty() and is_instance_valid(boss_racer):
		var beat_boss: bool = (player_rank == 1) or (not boss_racer.finished) or (player_finish_time <= boss_racer.finish_time)
		if beat_boss:
			boss_defeated_this_race = true
			boss_new_unlock = GameManager.record_boss_defeated(str(active_boss["id"]))
			reward_stars += 3
	# Cup Trophy Award on completing Race 8 (Full World Tour Cup)!
	cup_trophy_tier = ""
	if cup_race_num == cup_total_races and cup_start_race == 1 and not endless_mode:
		if cup_points >= 64 or (cup_points >= 56 and boss_defeated_this_race):
			cup_trophy_tier = "platinum"
		elif cup_points >= 48:
			cup_trophy_tier = "gold"
		elif cup_points >= 32:
			cup_trophy_tier = "silver"
		else:
			cup_trophy_tier = "bronze"
		GameManager.record_gp_trophy(cup_trophy_tier)
		reward_stars += 5
	elif endless_mode:
		GameManager.record_gauntlet_race(cup_race_num)
	GameManager.total_stars += reward_stars
	if GameManager.turn_taking:
		GameManager.team_rescues += 1
	GameManager.save_profile()
	GameManager.haptic(45)
	if game and game.toybox:
		game.toybox.spawn_confetti_3d(car.position + Vector3(0, 2.4, 0))
	car.sound("07_party_kazoo.wav" if player_rank == 1 else "20_trumpet_charge.wav")
	if cup_trophy_tier != "":
		VoiceManager.named("You won the Siren Grand Prix Cup, {kid}! What a champion!")
	else:
		VoiceManager.named("Great work, {kid}!")
	if game and game.has_method("on_gp_race_finished"):
		game.on_gp_race_finished()


func get_next_waypoint() -> Vector3:
	if waypoints.is_empty():
		return Vector3.ZERO
	return waypoints[(player_seg_idx + 1) % waypoints.size()]
