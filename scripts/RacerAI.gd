extends Node3D

## Siren City 4.0 — Siren Grand Prix AI Racer
## Follows closed track waypoints with smooth lane offsets, dynamic kid-friendly
## rubber-banding, banking turns, wheel/rotor animation, and full item/boss status hooks!

var toys = preload("res://scripts/Toys.gd").new()

var vehicle_type: String = "police_car"
var display_name: String = "Police Car"
var is_boss: bool = false
var boss_data: Dictionary = {}
var boss_phase: int = 1
var is_heli: bool = false
var is_boat_v: bool = false
var is_water_track: bool = false

var model: Node3D = null
var crown_node: Node3D = null
var boss_halo: Node3D = null
var shadow: MeshInstance3D = null
var wheel_nodes: Array = []

# Track progress state
var waypoints: Array = [] # Array of Vector3
var seg_idx: int = 0
var seg_t: float = 0.0
var lap: int = 1
var total_laps: int = 2
var passed_halfway: bool = false
var finished: bool = false
var finish_time: float = 0.0

# Driving stats & dynamic status effects (ready for Milestones 2, 3, & 5!)
var base_speed: float = 10.5
var cur_speed: float = 0.0
var lane_offset: float = 0.0
var target_lane: float = 0.0
var lane_timer: float = 0.0
var weight: float = 3.0
var scale_mult: float = 1.0
var boost_t: float = 0.0
var spin_t: float = 0.0
var shrink_t: float = 0.0
var shield_t: float = 0.0
var dist_travel: float = 0.0
var skill_bias: float = 1.0


func setup(v_type: String, track_wps: Array, laps_count: int, grid_pos: Vector3, start_yaw: float, lane: float, profile: Dictionary, skill: float = 1.0, boss_mode: bool = false, water_track: bool = false, b_info: Dictionary = {}) -> void:
	vehicle_type = v_type
	boss_data = b_info
	boss_phase = 1
	display_name = str(b_info.get("name", GameManager.get_vehicle_info(v_type).get("name", v_type))) if boss_mode else str(GameManager.get_vehicle_info(v_type).get("name", v_type))
	is_boss = boss_mode
	is_heli = v_type.ends_with("helicopter") or v_type == "space_shuttle"
	is_boat_v = GameManager.is_boat(v_type)
	is_water_track = water_track
	waypoints = track_wps
	total_laps = laps_count
	lane_offset = lane
	target_lane = lane
	lane_timer = randf_range(2.5, 5.5)
	skill_bias = skill
	weight = float(profile.get("weight", 3)) + (2.0 if is_boss else 0.0)
	scale_mult = 1.45 if is_boss else 1.0

	var spd_stat: float = float(profile.get("speed", 3))
	base_speed = (9.6 + spd_stat * 0.62) * skill_bias

	position = grid_pos
	rotation.y = start_yaw
	seg_idx = 0
	seg_t = 0.0
	lap = 1
	passed_halfway = false
	finished = false
	finish_time = 0.0

	if is_instance_valid(model):
		model.queue_free()
	if is_instance_valid(crown_node):
		crown_node.queue_free()
		crown_node = null
	if is_instance_valid(boss_halo):
		boss_halo.queue_free()
		boss_halo = null
	model = Node3D.new()
	add_child(model)
	var style_dict: Dictionary = {}
	if is_boss and str(boss_data.get("color", "")) != "":
		style_dict["color"] = str(boss_data["color"])
	toys.truck(model, v_type, style_dict)
	if is_boat_v and not is_water_track:
		# Playful glowing aqua hover-skids for boats racing on land circuits!
		for side in [-1, 1]:
			var sk: MeshInstance3D = toys.part(model, Vector3(float(side) * 0.92, 0.14, 0.0), Vector3(0.24, 0.18, 3.6), "6df3c8")
			sk.set_meta("finish", "emissive_lamp")
	elif is_water_track and not is_boat_v and not is_heli:
		# Glowing cyan inflatable pontoon floats for land vehicles racing Siren Bay!
		for side in [-1, 1]:
			var pn: MeshInstance3D = toys.part(model, Vector3(float(side) * 1.18, 0.24, 0.0), Vector3(0.55, 0.42, 4.1), "22d3ee", 2)
			pn.rotation.x = PI * 0.5
			pn.set_meta("finish", "emissive_lamp")
	model.scale = Vector3.ONE * scale_mult
	model.position.y = 1.85 if is_heli else 0.0
	if is_boss:
		# Sculpted Floating Golden Royal Crown + Overhead Boss Nameplate!
		var acc_c: String = str(boss_data.get("accent", "ffcf44"))
		crown_node = Node3D.new()
		crown_node.position = Vector3(0.0, 5.2 if is_heli else 3.55, 0.0)
		add_child(crown_node)
		var c_band: MeshInstance3D = toys.part(crown_node, Vector3.ZERO, Vector3(1.55, 0.45, 1.55), "ffd440", 2)
		c_band.set_meta("finish", "emissive_lamp")
		for ci in 5:
			var ca: float = float(ci) * TAU / 5.0
			var spk: MeshInstance3D = toys.part(crown_node, Vector3(cos(ca) * 0.62, 0.52, sin(ca) * 0.62), Vector3(0.32, 0.72, 0.32), "ffd440", 4)
			spk.set_meta("finish", "emissive_lamp")
			var gem: MeshInstance3D = toys.part(crown_node, Vector3(cos(ca) * 0.78, 0.05, sin(ca) * 0.78), Vector3(0.24, 0.24, 0.24), acc_c if ci % 2 == 0 else "ff424b", 1)
			gem.set_meta("finish", "emissive_lamp")
		var blbl := Label3D.new()
		blbl.text = "BOSS: " + display_name.to_upper()
		blbl.font_size = 64
		blbl.outline_size = 16
		blbl.outline_modulate = Color("123557")
		blbl.modulate = Color("ffd440")
		blbl.pixel_size = 0.024
		blbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		blbl.position = Vector3(0.0, 1.35, 0.0)
		crown_node.add_child(blbl)
		# Neon Royal Halo Ring orbiting the Boss Car!
		boss_halo = Node3D.new()
		add_child(boss_halo)
		for hi in 8:
			var ha: float = float(hi) * TAU / 8.0
			var hdot: MeshInstance3D = toys.part(boss_halo, Vector3(cos(ha) * 2.55, 0.45, sin(ha) * 2.55), Vector3(0.38, 0.22, 0.38), acc_c if hi % 2 == 0 else "ffd440", 1)
			hdot.set_meta("finish", "emissive_lamp")
	wheel_nodes.clear()
	_collect_wheels(model)
	shadow = toys.add_shadow(self, 2.7 * scale_mult, 4.4 * scale_mult, 0.05)
	if is_instance_valid(shadow):
		shadow.visible = not is_water_track


func _collect_wheels(node: Node) -> void:
	for ch in node.get_children():
		if ch.has_meta("hub"):
			wheel_nodes.append(ch)
		_collect_wheels(ch)


func get_progress_score() -> float:
	# Counted in track segments. Finished racers keep their finishing order ahead of everyone still driving.
	if finished:
		return 1000000.0 - finish_time
	return float((lap - 1) * waypoints.size()) + float(seg_idx) + seg_t


func apply_boost(dur: float) -> void:
	boost_t = maxf(boost_t, dur)


func apply_spin(dur: float) -> void:
	if shield_t > 0.0:
		return
	spin_t = maxf(spin_t, dur)


func tick(dt: float, clock: float, race_time: float, player_score: float, assist_mode: bool, terrain_provider = null) -> void:
	if waypoints.size() < 3 or not is_instance_valid(model):
		return
	boost_t = maxf(0.0, boost_t - dt)
	spin_t = maxf(0.0, spin_t - dt)
	shrink_t = maxf(0.0, shrink_t - dt)
	shield_t = maxf(0.0, shield_t - dt)

	# Smoothly drift lane targets so the 5 rivals weave and overtake naturally!
	lane_timer -= dt
	if lane_timer <= 0.0:
		lane_timer = randf_range(2.8, 5.8)
		target_lane = randf_range(-2.2, 2.2)
	lane_offset = lerpf(lane_offset, target_lane, minf(1.0, dt * 1.4))

	var n_wp: int = waypoints.size()
	var wp_a: Vector3 = waypoints[seg_idx]
	var next_i: int = (seg_idx + 1) % n_wp
	var wp_b: Vector3 = waypoints[next_i]
	var seg_vec: Vector3 = wp_b - wp_a
	seg_vec.y = 0.0
	var seg_len: float = maxf(0.5, seg_vec.length())
	var seg_dir: Vector3 = seg_vec / seg_len
	var seg_right := Vector3(-seg_dir.z, 0.0, seg_dir.x)

	# Look ahead along the track spline for silky cornering
	var look_i: int = (seg_idx + 1) % n_wp
	var look_next: int = (seg_idx + 2) % n_wp
	var wp_target: Vector3 = waypoints[look_i].lerp(waypoints[look_next], 0.28) + seg_right * lane_offset
	var to_tgt: Vector3 = wp_target - position
	to_tgt.y = 0.0

	# Kid-friendly dynamic rubber-banding!
	var my_score: float = get_progress_score()
	var gap: float = my_score - player_score
	var rb: float = 1.0
	if not finished:
		if assist_mode:
			if gap > 1.8:
				rb = clampf(1.0 - (gap - 1.8) * 0.06, 0.72, 1.0)
			elif gap < -2.5:
				rb = clampf(1.0 + (-gap - 2.5) * 0.04, 1.0, 1.16)
		else:
			if gap > 3.5:
				rb = 0.92
			elif gap < -3.5:
				rb = 1.12

	var desired_spd: float = base_speed * rb
	if finished:
		desired_spd *= 0.55
	if boost_t > 0.0:
		desired_spd *= 1.38
	if shrink_t > 0.0:
		desired_spd *= 0.78
	if spin_t > 0.0:
		desired_spd *= 0.32

	cur_speed = lerpf(cur_speed, desired_spd, minf(1.0, dt * 4.5))
	if to_tgt.length() > 0.15:
		var want_yaw: float = atan2(to_tgt.x, to_tgt.z)
		var yaw_diff: float = angle_difference(rotation.y, want_yaw)
		rotation.y = lerp_angle(rotation.y, want_yaw, minf(1.0, dt * 6.5))
		model.rotation.z = lerpf(model.rotation.z, clampf(-yaw_diff * 0.35, -0.22, 0.22), minf(1.0, dt * 8.0))
	var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	position += fwd * cur_speed * dt
	dist_travel += cur_speed * dt

	# Advance segment & lap progress cleanly
	var rel: Vector3 = position - wp_a
	rel.y = 0.0
	seg_t = clampf(rel.dot(seg_dir) / seg_len, 0.0, 1.0)
	if position.distance_to(wp_b) < 5.6 or rel.dot(seg_dir) >= seg_len - 1.2:
		var prev_seg: int = seg_idx
		seg_idx = next_i
		seg_t = 0.0
		if seg_idx >= int(n_wp / 2):
			passed_halfway = true
		if prev_seg > seg_idx and passed_halfway:
			passed_halfway = false
			if not finished:
				if lap >= total_laps:
					finished = true
					finish_time = race_time
				else:
					lap += 1

	# Terrain height, water bobbing, hover, spin-out & wheel/rotor animations!
	var gy: float = 0.0
	if not is_water_track and terrain_provider != null and terrain_provider.has_method("get_ground_height"):
		gy = float(terrain_provider.get_ground_height(position.x, position.z))
	var s_eff: float = scale_mult * (0.68 if shrink_t > 0.0 else 1.0)
	model.scale = Vector3.ONE * s_eff
	if is_heli:
		model.position.y = gy + 1.85 + sin(clock * 4.2 + lane_offset) * 0.18
	elif is_water_track:
		model.position.y = 0.08 + sin(clock * 3.1 + lane_offset * 1.4) * 0.12
	else:
		model.position.y = gy + sin(dist_travel * 1.6) * 0.03
	if spin_t > 0.0:
		model.rotation.y += dt * 13.0
	else:
		model.rotation.y = lerp_angle(model.rotation.y, 0.0, minf(1.0, dt * 10.0))
	for w in wheel_nodes:
		if is_instance_valid(w):
			w.rotation.x = dist_travel / 0.48
	toys.animate(model, dt, {"idle": false, "speed": cur_speed, "siren": boost_t > 0.0 or is_boss, "landed": false})
	if is_instance_valid(crown_node):
		crown_node.rotation.y += dt * 2.6
		crown_node.position.y = gy + (5.2 if is_heli else 3.55) + sin(clock * 4.4) * 0.24
	if is_instance_valid(boss_halo):
		boss_halo.rotation.y -= dt * 3.2
		boss_halo.position.y = gy
	if is_instance_valid(shadow):
		shadow.position.y = gy + 0.05
