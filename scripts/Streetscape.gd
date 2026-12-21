extends Node3D

## Siren City — Milestone 4: Living Streetscape & 16 Detailed Roadside/Biome Props
## All static geometry is MultiMesh-batched for ultra-fast mobile rendering,
## paired with working 3D intersection traffic lights (obeyed by AI traffic),
## dusk-glowing cast-iron streetlamps with night light pools, and animated water/balloons.

var toys = preload("res://scripts/Toys.gd").new()
var game = null
var district = null
var zones = null

var _batches: Dictionary = {}
var _night_lamp_bulbs: Array = []   # Array[Transform3D]
var _night_lamp_pools: Array = []   # Array[Transform3D]
var night_lamps_node: MultiMeshInstance3D = null
var night_pools_node: MultiMeshInstance3D = null

# Working 3D Traffic Lights (cycle: 0..6.5s EW Green, 6.5..8.0s EW Yellow, 8.0..14.5s NS Green, 14.5..16.0s NS Yellow)
const LIGHT_CYCLE: float = 16.0
var light_timer: float = 0.0
var ew_phase: int = 0   # 0 = Green, 1 = Yellow, 2 = Red
var ns_phase: int = 2   # 0 = Green, 1 = Yellow, 2 = Red
var traffic_lights: Array = []      # {"ew": [r, y, g], "ns": [r, y, g]}
var _mat_red_on: StandardMaterial3D
var _mat_yel_on: StandardMaterial3D
var _mat_grn_on: StandardMaterial3D
var _mat_lens_off: StandardMaterial3D

# Gently animated streetscape details
var fountain_jets: Array = []
var balloon_clusters: Array = []
var prop_catalog_counts: Dictionary = {}


func _st_part(pos: Vector3, size: Vector3, c: String, kind: int = 0, rot: Vector3 = Vector3.ZERO) -> void:
	if not _batches.has(kind):
		_batches[kind] = []
	var basis: Basis = Basis.from_euler(rot) * Basis.from_scale(size)
	_batches[kind].append([Transform3D(basis, pos), Color(c)])


func _count_prop(kind_name: String) -> void:
	prop_catalog_counts[kind_name] = int(prop_catalog_counts.get(kind_name, 0)) + 1


func _gy(x: float, z: float) -> float:
	if zones != null and zones.has_method("get_ground_height"):
		return float(zones.get_ground_height(x, z))
	return 0.0


func _init_signal_mats() -> void:
	_mat_red_on = StandardMaterial3D.new()
	_mat_red_on.albedo_color = Color("ff3b3b")
	_mat_red_on.emission_enabled = true
	_mat_red_on.emission = Color("ff2a2a")
	_mat_red_on.emission_energy_multiplier = 2.4

	_mat_yel_on = StandardMaterial3D.new()
	_mat_yel_on.albedo_color = Color("ffd440")
	_mat_yel_on.emission_enabled = true
	_mat_yel_on.emission = Color("ffbe1a")
	_mat_yel_on.emission_energy_multiplier = 2.2

	_mat_grn_on = StandardMaterial3D.new()
	_mat_grn_on.albedo_color = Color("34eb86")
	_mat_grn_on.emission_enabled = true
	_mat_grn_on.emission = Color("22e078")
	_mat_grn_on.emission_energy_multiplier = 2.4

	_mat_lens_off = StandardMaterial3D.new()
	_mat_lens_off.albedo_color = Color("1f2a38")
	_mat_lens_off.roughness = 0.6


func setup(g, d, z) -> void:
	game = g
	district = d
	zones = z
	_init_signal_mats()
	_build_downtown_streetscape()
	_build_neighborhood_props()
	_st_flush_batches()
	_update_signal_meshes()


func _build_downtown_streetscape() -> void:
	# 1. Working 3D Intersection Traffic Lights (at 5 key Downtown intersections!)
	var tl_spots := [
		Vector3(4.3, 0, 4.3), Vector3(-17.7, 0, 4.3), Vector3(17.7, 0, -4.3),
		Vector3(4.3, 0, -17.7), Vector3(-4.3, 0, 17.7)
	]
	for p in tl_spots:
		_add_traffic_light(p)

	# 2. Classic Cast-Iron Streetlamps + Night Glow Pools (16 lamps lining Downtown avenues)
	var lamp_spots := [
		Vector3(-4.3, 0, -11), Vector3(4.3, 0, -11), Vector3(-4.3, 0, 11), Vector3(4.3, 0, 11),
		Vector3(-11, 0, -4.3), Vector3(11, 0, -4.3), Vector3(-11, 0, 4.3), Vector3(11, 0, 4.3),
		Vector3(-26.3, 0, -11), Vector3(26.3, 0, -11), Vector3(-26.3, 0, 11), Vector3(26.3, 0, 11),
		Vector3(-11, 0, -26.3), Vector3(11, 0, -26.3), Vector3(-11, 0, 26.3), Vector3(11, 0, 26.3),
	]
	for lp in lamp_spots:
		var yaw: float = 0.0 if absf(lp.z) < 6.0 or absf(lp.z) > 24.0 else PI * 0.5
		_add_streetlamp(lp, yaw)

	# 3. Covered Glass Bus Stop Shelters (4 Downtown transit stops)
	_add_bus_shelter(Vector3(-4.8, 0, -15.5), PI * 0.5)
	_add_bus_shelter(Vector3(4.8, 0, 15.5), -PI * 0.5)
	_add_bus_shelter(Vector3(-15.5, 0, 4.8), 0.0)
	_add_bus_shelter(Vector3(15.5, 0, -4.8), PI)

	# 4. Slatted Cast-Iron & Oak Park Benches (8 benches)
	var bench_spots := [
		[Vector3(-6.2, 0, -6.2), PI * 0.25], [Vector3(6.2, 0, -6.2), -PI * 0.25],
		[Vector3(-6.2, 0, 6.2), PI * 0.75],  [Vector3(6.2, 0, 6.2), -PI * 0.75],
		[Vector3(26.5, 0, 6.5), PI * 0.5],   [Vector3(26.5, 0, 14.0), PI * 0.5],
		[Vector3(-26.5, 0, 18.0), -PI * 0.5],[Vector3(16.5, 0, 26.5), PI],
	]
	for bs in bench_spots:
		_add_park_bench(bs[0], float(bs[1]))

	# 5. Classic Blue Roadside Mailboxes (6 corner drop boxes)
	var mb_spots := [
		Vector3(-4.6, 0, -6.8), Vector3(4.6, 0, 6.8), Vector3(-17.4, 0, -6.8),
		Vector3(17.4, 0, 6.8), Vector3(-4.6, 0, 26.5), Vector3(26.4, 0, -6.5)
	]
	for mp in mb_spots:
		_add_mailbox(mp)

	# 6. Raised Stone Flower Planters & Blooming Boxes (12 colorful planters)
	var pl_spots := [
		Vector3(-6.4, 0, -15.2), Vector3(6.4, 0, -15.2), Vector3(-6.4, 0, 15.2), Vector3(6.4, 0, 15.2),
		Vector3(-15.2, 0, -6.4), Vector3(15.2, 0, -6.4), Vector3(-15.2, 0, 6.4), Vector3(15.2, 0, 6.4),
		Vector3(26.2, 0, 4.8), Vector3(26.2, 0, 17.5), Vector3(-26.2, 0, -4.8), Vector3(-26.2, 0, -17.5)
	]
	for i in pl_spots.size():
		_add_flower_planter(pl_spots[i], i)

	# 7. Dual Trash/Recycling Bins & Red Corner Newspaper Dispensers (6 stations)
	var bin_spots := [
		Vector3(-4.7, 0, -13.2), Vector3(4.7, 0, 13.2), Vector3(-13.2, 0, 4.7),
		Vector3(13.2, 0, -4.7), Vector3(26.4, 0, -14.5), Vector3(-26.4, 0, 14.5)
	]
	for bp in bin_spots:
		_add_bin_and_newsstand(bp)

	# 8. Detailed Roadside Stop Signs & Pedestrian Crosswalk Signs (8 corners)
	var sign_spots := [
		[Vector3(-4.4, 0, -4.4), true], [Vector3(4.4, 0, -4.4), false],
		[Vector3(-4.4, 0, 4.4), false], [Vector3(17.6, 0, 4.4), true],
		[Vector3(-17.6, 0, -4.4), true],[Vector3(-17.6, 0, 17.6), false],
		[Vector3(17.6, 0, -17.6), false],[Vector3(4.4, 0, 17.6), true]
	]
	for ss in sign_spots:
		_add_road_sign(ss[0], bool(ss[1]))

	# 9. Downtown Bistro Café Tables & Striped Parasols (4 sidewalk tables near Café/Shop)
	var cafe_spots := [
		Vector3(6.8, 0, -7.8), Vector3(15.2, 0, -7.8),
		Vector3(6.8, 0, 15.8), Vector3(-15.2, 0, 15.8)
	]
	for i in cafe_spots.size():
		_add_bistro_table(cafe_spots[i], i)

	# 10. Decorative Tiered Stone Park Fountain (Downtown East Park)
	_add_park_fountain(Vector3(28.5, 0, 14.5))


func _build_neighborhood_props() -> void:
	# 11. Wooden Park Picnic Tables with Checkered Tablecloths (Valley Pinewood & Skyport Suburbs)
	_add_picnic_table(Vector3(-12.0, 0, 68.0), 0.1)
	_add_picnic_table(Vector3(-24.0, 0, 74.0), -0.15)
	_add_picnic_table(Vector3(64.0, 0, 108.0), PI * 0.5)
	_add_picnic_table(Vector3(78.0, 0, 122.0), 0.0)

	# 12. Turquoise Harbor Striped Loungers, Lifeguard Tower Chair & Surfboard Rack (NE Square 90, 0)
	for i in 4:
		_add_beach_lounger(Vector3(82.0, 0, -24.0 + i * 15.0), i)
	_add_lifeguard_chair(Vector3(96.0, 0, -14.0))
	_add_surfboard_rack(Vector3(84.0, 0, 16.0))

	# 13. Meadow Farm Golden Hay Bales, Split-Rail Pasture Fences & Water Trough (SW Valley East Half)
	for i in 5:
		_add_hay_bale(Vector3(12.0 + i * 5.2, 0, 76.0 + (i % 2) * 3.5), i * 0.4)
	for i in 4:
		_add_farm_fence(Vector3(12.0 + i * 5.6, 0, 96.0), 0.0)
	_add_water_trough(Vector3(14.0, 0, 108.0))

	# 14. Pinewood Forest Trailhead Map Kiosk & Chopped Firewood Log Stacks (SW Valley NW)
	_add_trailhead_kiosk(Vector3(-8.5, 0, 78.0))
	_add_log_stack(Vector3(-18.0, 0, 64.0))
	_add_log_stack(Vector3(-28.0, 0, 82.0))

	# 15. Sunstone Quarry Hazard Saw-Horses, Orange Traffic Drums & Steel Crates (SE Skyport Quarry)
	for i in 4:
		_add_quarry_barricade(Vector3(102.0 + i * 6.0, 0, 98.0), i % 2 == 0)
	_add_quarry_barricade(Vector3(100.0, 0, 122.0), true)

	# 16. Alpine Mountains Snowmen + Ski Rack (SW Valley SW) & Funfair Balloon Cart + Popcorn Stand (NE Harbor Boardwalk)
	_add_snowman(Vector3(-10.0, 0, 102.0))
	_add_snowman(Vector3(-34.0, 0, 110.0))
	_add_ski_rack(Vector3(-12.0, 0, 114.0))
	_add_balloon_cart(Vector3(64.0, 0, -12.0))
	_add_popcorn_stand(Vector3(64.0, 0, 12.0))


# --- Individual Detailed Sculpted Prop Builders ---

func _add_traffic_light(p: Vector3) -> void:
	_count_prop("traffic_light")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	# Stepped concrete plinth, fluted pole & cantilevered cross-arm
	_st_part(base + Vector3(0, 0.22, 0), Vector3(0.68, 0.44, 0.68), "94a3b8", 2)
	_st_part(base + Vector3(0, 2.55, 0), Vector3(0.24, 4.7, 0.24), "2c3e50", 2)
	_st_part(base + Vector3(0, 4.92, 0), Vector3(0.32, 0.22, 0.32), "ffcf44", 1)
	_st_part(base + Vector3(0, 4.65, 0), Vector3(2.2, 0.16, 0.16), "2c3e50")
	_st_part(base + Vector3(0, 4.65, 0), Vector3(0.16, 0.16, 2.2), "2c3e50")

	var root := Node3D.new()
	root.position = base
	add_child(root)
	var ew_bulbs: Array = []
	var ns_bulbs: Array = []
	# East-West Signal Housing (facing ±X)
	_st_part(base + Vector3(0, 4.18, 0.95), Vector3(0.46, 1.18, 0.36), "1e293b")
	_st_part(base + Vector3(0, 4.79, 0.95), Vector3(0.52, 0.08, 0.42), "ffcf44")
	for li in 3:
		var ly: float = 4.52 - float(li) * 0.34
		var b_l := MeshInstance3D.new()
		b_l.mesh = toys._get_shared_mesh(1)
		b_l.scale = Vector3(0.50, 0.24, 0.24)
		b_l.position = Vector3(0, ly, 0.95)
		root.add_child(b_l)
		ew_bulbs.append(b_l)
	# North-South Signal Housing (facing ±Z)
	_st_part(base + Vector3(0.95, 4.18, 0), Vector3(0.36, 1.18, 0.46), "1e293b")
	_st_part(base + Vector3(0.95, 4.79, 0), Vector3(0.42, 0.08, 0.52), "ffcf44")
	for li in 3:
		var ly: float = 4.52 - float(li) * 0.34
		var b_n := MeshInstance3D.new()
		b_n.mesh = toys._get_shared_mesh(1)
		b_n.scale = Vector3(0.24, 0.24, 0.50)
		b_n.position = Vector3(0.95, ly, 0)
		root.add_child(b_n)
		ns_bulbs.append(b_n)
	traffic_lights.append({"ew": ew_bulbs, "ns": ns_bulbs})


func _add_streetlamp(p: Vector3, yaw: float) -> void:
	_count_prop("streetlamp")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var arm_dir := Vector3(cos(yaw), 0.0, sin(yaw))
	_st_part(base + Vector3(0, 0.22, 0), Vector3(0.52, 0.44, 0.52), "334155", 2)
	_st_part(base + Vector3(0, 2.30, 0), Vector3(0.18, 4.1, 0.18), "1e293b", 2)
	_st_part(base + Vector3(0, 1.15, 0), Vector3(0.28, 0.14, 0.28), "475569", 2)
	var head: Vector3 = base + Vector3(0, 4.28, 0) + arm_dir * 0.65
	_st_part(base + Vector3(0, 4.35, 0) + arm_dir * 0.34, Vector3(0.75, 0.12, 0.12), "1e293b", 0, Vector3(0, -yaw, 0))
	_st_part(head + Vector3(0, 0.18, 0), Vector3(0.56, 0.18, 0.56), "1e293b", 4)
	_st_part(head + Vector3(0, 0.34, 0), Vector3(0.14, 0.16, 0.14), "ffd440", 1)
	_st_part(head + Vector3(0, -0.05, 0), Vector3(0.36, 0.34, 0.36), "e2f1ff", 1)
	# Emissive night lantern bulb + warm golden ground pool (toggled in set_night!)
	_night_lamp_bulbs.append(Transform3D(Basis.from_scale(Vector3(0.42, 0.40, 0.42)), head + Vector3(0, -0.06, 0)))
	_night_lamp_pools.append(Transform3D(Basis.from_scale(Vector3(4.2, 1.0, 4.2)), Vector3(head.x, base.y + 0.07, head.z)))


func _add_bus_shelter(p: Vector3, yaw: float) -> void:
	_count_prop("bus_shelter")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var b := Basis(Vector3.UP, yaw)
	var r := Vector3(0, yaw, 0)
	for sx in [-1.25, 1.25]:
		_st_part(base + b * Vector3(sx, 1.25, -0.42), Vector3(0.14, 2.5, 0.14), "1e3a5f", 2)
		_st_part(base + b * Vector3(sx, 1.25, 0.42), Vector3(0.12, 2.5, 0.12), "1e3a5f", 2)
	# Glass back panel & colorful transit map poster
	_st_part(base + b * Vector3(0, 1.32, -0.42), Vector3(2.42, 1.85, 0.08), "9be8ff", 0, r)
	_st_part(base + b * Vector3(0.58, 1.45, -0.36), Vector3(0.75, 0.95, 0.06), "ffcf44", 0, r)
	# Curved turquoise shelter canopy
	_st_part(base + b * Vector3(0, 2.56, 0.0), Vector3(2.85, 0.18, 1.25), "0ea5e9", 0, r)
	_st_part(base + b * Vector3(0, 2.66, 0.0), Vector3(2.65, 0.12, 1.05), "fff7db", 0, r)
	# Slatted oak bench inside shelter
	_st_part(base + b * Vector3(-0.2, 0.56, -0.14), Vector3(1.65, 0.12, 0.46), "b5723c", 0, r)
	for lx in [-0.82, 0.42]:
		_st_part(base + b * Vector3(lx, 0.28, -0.14), Vector3(0.12, 0.56, 0.40), "334155", 0, r)
	# Tall blue BUS STOP pole + badge
	_st_part(base + b * Vector3(1.58, 1.45, 0.32), Vector3(0.10, 2.9, 0.10), "cbd5e1", 2)
	_st_part(base + b * Vector3(1.58, 2.68, 0.32), Vector3(0.56, 0.66, 0.10), "2563eb", 0, r)
	_st_part(base + b * Vector3(1.58, 2.74, 0.38), Vector3(0.36, 0.26, 0.04), "fff7db", 0, r)


func _add_park_bench(p: Vector3, yaw: float) -> void:
	_count_prop("park_bench")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var b := Basis(Vector3.UP, yaw)
	var r := Vector3(0, yaw, 0)
	for sx in [-0.72, 0.72]:
		_st_part(base + b * Vector3(sx, 0.30, 0.0), Vector3(0.12, 0.60, 0.58), "1e293b", 0, r)
		_st_part(base + b * Vector3(sx, 0.64, -0.22), Vector3(0.12, 0.54, 0.10), "1e293b", 0, r)
	for si in 2:
		_st_part(base + b * Vector3(0, 0.52, -0.10 + float(si) * 0.22), Vector3(1.74, 0.09, 0.18), "b5723c", 0, r)
		_st_part(base + b * Vector3(0, 0.74 + float(si) * 0.20, -0.24), Vector3(1.74, 0.14, 0.08), "c98549", 0, r)


func _add_mailbox(p: Vector3) -> void:
	_count_prop("mailbox")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	for sx in [-0.24, 0.24]:
		for sz in [-0.24, 0.24]:
			_st_part(base + Vector3(sx, 0.16, sz), Vector3(0.10, 0.32, 0.10), "1e3a8a")
	_st_part(base + Vector3(0, 0.72, 0), Vector3(0.66, 0.84, 0.66), "1d4ed8")
	_st_part(base + Vector3(0, 1.14, 0), Vector3(0.66, 0.34, 0.66), "1d4ed8", 2, Vector3(0, 0, PI * 0.5))
	_st_part(base + Vector3(0, 0.92, 0.35), Vector3(0.46, 0.12, 0.08), "e2e8f0") # Mail chute handle
	_st_part(base + Vector3(0, 0.62, 0.34), Vector3(0.56, 0.10, 0.04), "e63946") # Red accent stripe


func _add_flower_planter(p: Vector3, idx: int) -> void:
	_count_prop("flower_planter")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.26, 0), Vector3(1.38, 0.52, 0.92), "d6c7b2")
	_st_part(base + Vector3(0, 0.54, 0), Vector3(1.48, 0.10, 1.02), "ece3d5")
	_st_part(base + Vector3(0, 0.52, 0), Vector3(1.18, 0.10, 0.72), "5c3d2e")
	_st_part(base + Vector3(0, 0.74, 0), Vector3(1.12, 0.44, 0.68), "3ca363", 1)
	var fcols := ["ff5978", "ffd440", "ff8c42", "c77dff"]
	var fc: String = fcols[idx % fcols.size()]
	for fi in 4:
		_st_part(base + Vector3(-0.36 + float(fi) * 0.24, 0.96 + float(fi % 2) * 0.08, -0.12 + float(fi % 2) * 0.24), Vector3(0.24, 0.24, 0.24), fc, 1)


func _add_bin_and_newsstand(p: Vector3) -> void:
	_count_prop("bin_newsstand")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	# Hooded green recycling bin + blue litter bin
	_st_part(base + Vector3(-0.42, 0.46, 0), Vector3(0.52, 0.92, 0.52), "22a667", 2)
	_st_part(base + Vector3(-0.42, 0.96, 0), Vector3(0.56, 0.24, 0.56), "177a4b", 1)
	_st_part(base + Vector3(0.22, 0.46, 0), Vector3(0.52, 0.92, 0.52), "2563eb", 2)
	_st_part(base + Vector3(0.22, 0.96, 0), Vector3(0.56, 0.24, 0.56), "1e40af", 1)
	# Bright red corner newspaper dispenser box
	_st_part(base + Vector3(0.86, 0.55, 0), Vector3(0.52, 1.10, 0.48), "ef4444")
	_st_part(base + Vector3(0.86, 0.76, 0.25), Vector3(0.38, 0.34, 0.05), "e0f7ff")


func _add_road_sign(p: Vector3, is_stop: bool) -> void:
	_count_prop("road_sign")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 1.35, 0), Vector3(0.11, 2.7, 0.11), "cbd5e1", 2)
	if is_stop:
		_st_part(base + Vector3(0, 2.48, 0), Vector3(0.76, 0.76, 0.08), "ffffff", 0, Vector3(0, 0, PI * 0.25))
		_st_part(base + Vector3(0, 2.48, 0.02), Vector3(0.66, 0.66, 0.08), "e63946", 0, Vector3(0, 0, PI * 0.25))
	else:
		_st_part(base + Vector3(0, 2.48, 0), Vector3(0.68, 0.68, 0.08), "ffcf44", 0, Vector3(0, 0, PI * 0.25))
		_st_part(base + Vector3(0, 2.48, 0.03), Vector3(0.22, 0.32, 0.04), "1e293b")


func _add_bistro_table(p: Vector3, idx: int) -> void:
	_count_prop("bistro_table")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	# Round marble bistro table + 2 chairs + striped café parasol!
	_st_part(base + Vector3(0, 0.42, 0), Vector3(0.16, 0.84, 0.16), "334155", 2)
	_st_part(base + Vector3(0, 0.86, 0), Vector3(1.12, 0.10, 1.12), "f8fafc", 2)
	_st_part(base + Vector3(0, 1.65, 0), Vector3(0.09, 2.4, 0.09), "fff7db", 2)
	_st_part(base + Vector3(0, 2.72, 0), Vector3(2.35, 0.56, 2.35), "ff595e" if idx % 2 == 0 else "0ea5e9", 4)
	for s in [-1, 1]:
		_st_part(base + Vector3(s * 0.82, 0.44, 0), Vector3(0.46, 0.08, 0.46), "d97706")
		_st_part(base + Vector3(s * 0.82, 0.22, 0), Vector3(0.10, 0.44, 0.10), "334155", 2)
		_st_part(base + Vector3(s * 1.02, 0.72, 0), Vector3(0.08, 0.56, 0.44), "d97706")


func _add_park_fountain(p: Vector3) -> void:
	_count_prop("park_fountain")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.38, 0), Vector3(4.2, 0.76, 4.2), "cbd5e1", 2)
	_st_part(base + Vector3(0, 0.64, 0), Vector3(3.6, 0.34, 3.6), "38bdf8", 2)
	_st_part(base + Vector3(0, 1.35, 0), Vector3(0.75, 1.5, 0.75), "e2e8f0", 2)
	_st_part(base + Vector3(0, 1.98, 0), Vector3(1.85, 0.28, 1.85), "f8fafc", 2)
	_st_part(base + Vector3(0, 2.15, 0), Vector3(1.52, 0.14, 1.52), "72e1ff", 2)
	var jet := Node3D.new()
	jet.position = base + Vector3(0, 2.35, 0)
	add_child(jet)
	toys.part(jet, Vector3(0, 0.38, 0), Vector3(0.32, 0.92, 0.32), "72e1ff", 2)
	toys.part(jet, Vector3(0, 0.88, 0), Vector3(0.78, 0.42, 0.78), "e0f7ff", 1)
	fountain_jets.append(jet)


func _add_picnic_table(p: Vector3, yaw: float) -> void:
	_count_prop("picnic_table")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var b := Basis(Vector3.UP, yaw)
	var r := Vector3(0, yaw, 0)
	_st_part(base + b * Vector3(0, 0.82, 0), Vector3(2.2, 0.14, 1.05), "a47148", 0, r)
	_st_part(base + b * Vector3(0, 0.91, 0), Vector3(1.45, 0.05, 1.08), "ff424b", 0, r) # Picnic cloth
	_st_part(base + b * Vector3(0, 0.93, 0), Vector3(0.45, 0.05, 1.10), "ffffff", 0, r)
	for s in [-1, 1]:
		_st_part(base + b * Vector3(0, 0.46, s * 0.86), Vector3(2.2, 0.12, 0.38), "8c5a35", 0, r)
		_st_part(base + b * Vector3(s * 0.78, 0.42, 0), Vector3(0.16, 0.84, 1.58), "7a4829", 0, r)


func _add_beach_lounger(p: Vector3, idx: int) -> void:
	_count_prop("beach_lounger")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var col: String = ["ff595e", "27b3ff", "ffcf44", "6df3c8"][idx % 4]
	_st_part(base + Vector3(0, 0.34, 0), Vector3(1.95, 0.16, 0.86), "d4a373")
	_st_part(base + Vector3(-0.18, 0.46, 0), Vector3(1.48, 0.12, 0.78), col)
	_st_part(base + Vector3(0.74, 0.68, 0), Vector3(0.68, 0.14, 0.78), col, 0, Vector3(0, 0, 0.58))
	for sx in [-0.78, 0.78]:
		for sz in [-0.34, 0.34]:
			_st_part(base + Vector3(sx, 0.17, sz), Vector3(0.10, 0.34, 0.10), "a47148")


func _add_lifeguard_chair(p: Vector3) -> void:
	_count_prop("lifeguard_chair")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	for sx in [-0.65, 0.65]:
		for sz in [-0.65, 0.65]:
			_st_part(base + Vector3(sx, 1.35, sz), Vector3(0.14, 2.7, 0.14), "f8fafc")
	_st_part(base + Vector3(0, 2.25, 0), Vector3(1.55, 0.16, 1.55), "f8fafc")
	_st_part(base + Vector3(0, 2.68, -0.58), Vector3(1.42, 0.78, 0.14), "ff424b")
	_st_part(base + Vector3(0, 3.65, 0), Vector3(2.2, 0.52, 2.2), "ff424b", 4)
	_st_part(base + Vector3(0.84, 2.38, 0.35), Vector3(0.24, 0.82, 0.24), "ff595e", 1) # Red rescue buoy!


func _add_surfboard_rack(p: Vector3) -> void:
	_count_prop("surfboard_rack")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.12, 0), Vector3(2.4, 0.22, 0.85), "a47148")
	_st_part(base + Vector3(0, 1.25, -0.25), Vector3(2.4, 0.14, 0.14), "a47148")
	var bcols := ["ffcf44", "27b3ff", "ff66b2"]
	for i in 3:
		_st_part(base + Vector3(-0.72 + float(i) * 0.72, 1.38, 0.0), Vector3(0.46, 2.45, 0.12), bcols[i], 1, Vector3(0.18, 0, 0))


func _add_hay_bale(p: Vector3, yaw: float) -> void:
	_count_prop("hay_bale")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.78, 0), Vector3(1.55, 1.68, 1.55), "e9c46a", 2, Vector3(0, yaw, PI * 0.5))
	_st_part(base + Vector3(0, 0.78, 0), Vector3(1.60, 0.14, 1.60), "b5832d", 2, Vector3(0, yaw, PI * 0.5))


func _add_farm_fence(p: Vector3, yaw: float) -> void:
	_count_prop("farm_fence")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	var b := Basis(Vector3.UP, yaw)
	var r := Vector3(0, yaw, 0)
	for sx in [-2.4, 0.0, 2.4]:
		_st_part(base + b * Vector3(sx, 0.68, 0), Vector3(0.24, 1.36, 0.24), "8f5633", 0, r)
	_st_part(base + b * Vector3(0, 0.98, 0), Vector3(5.0, 0.16, 0.12), "a47148", 0, r)
	_st_part(base + b * Vector3(0, 0.48, 0), Vector3(5.0, 0.16, 0.12), "a47148", 0, r)


func _add_water_trough(p: Vector3) -> void:
	_count_prop("water_trough")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.42, 0), Vector3(2.8, 0.84, 1.25), "8f5633")
	_st_part(base + Vector3(0, 0.74, 0), Vector3(2.45, 0.26, 0.94), "38bdf8")


func _add_trailhead_kiosk(p: Vector3) -> void:
	_count_prop("trailhead_kiosk")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	for sx in [-1.1, 1.1]:
		_st_part(base + Vector3(sx, 1.35, 0), Vector3(0.22, 2.7, 0.22), "7a4829", 2)
	_st_part(base + Vector3(0, 1.65, 0), Vector3(2.05, 1.25, 0.16), "a47148")
	_st_part(base + Vector3(0, 1.68, 0.10), Vector3(1.72, 0.96, 0.05), "fef3c7")
	_st_part(base + Vector3(0, 2.76, 0), Vector3(2.75, 0.78, 1.25), "5c3d2e", 3)


func _add_log_stack(p: Vector3) -> void:
	_count_prop("log_stack")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	for li in 3:
		_st_part(base + Vector3(-0.62 + float(li) * 0.62, 0.30, 0), Vector3(0.56, 2.1, 0.56), "7a4829", 2, Vector3(PI * 0.5, 0, 0))
		_st_part(base + Vector3(-0.62 + float(li) * 0.62, 0.30, 1.07), Vector3(0.46, 0.04, 0.46), "e6c39c", 2, Vector3(PI * 0.5, 0, 0))
	for li in 2:
		_st_part(base + Vector3(-0.31 + float(li) * 0.62, 0.78, 0), Vector3(0.56, 2.1, 0.56), "8f5633", 2, Vector3(PI * 0.5, 0, 0))


func _add_quarry_barricade(p: Vector3, with_crate: bool) -> void:
	_count_prop("quarry_barricade")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	# Striped A-frame hazard saw-horse + orange reflective traffic drum
	_st_part(base + Vector3(0, 0.92, 0), Vector3(2.4, 0.44, 0.18), "ffb421")
	for si in 3:
		_st_part(base + Vector3(-0.72 + float(si) * 0.72, 0.92, 0.02), Vector3(0.28, 0.46, 0.19), "1e293b")
	for sx in [-0.95, 0.95]:
		_st_part(base + Vector3(sx, 0.48, 0), Vector3(0.14, 0.96, 0.55), "e2e8f0")
	# Orange reflective barrel beside it
	_st_part(base + Vector3(1.65, 0.56, 0.25), Vector3(0.74, 1.12, 0.74), "ff6b2b", 2)
	_st_part(base + Vector3(1.65, 0.78, 0.25), Vector3(0.77, 0.18, 0.77), "ffffff", 2)
	_st_part(base + Vector3(1.65, 0.42, 0.25), Vector3(0.77, 0.18, 0.77), "ffffff", 2)
	if with_crate:
		_st_part(base + Vector3(-1.85, 0.62, 0.25), Vector3(1.25, 1.24, 1.25), "64748b")
		_st_part(base + Vector3(-1.85, 0.62, 0.25), Vector3(1.30, 0.22, 1.30), "ffcf44")


func _add_snowman(p: Vector3) -> void:
	_count_prop("snowman")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.65, 0), Vector3(1.45, 1.32, 1.45), "ffffff", 1)
	_st_part(base + Vector3(0, 1.62, 0), Vector3(1.08, 1.02, 1.08), "ffffff", 1)
	_st_part(base + Vector3(0, 2.38, 0), Vector3(0.78, 0.76, 0.78), "ffffff", 1)
	_st_part(base + Vector3(0, 2.02, 0), Vector3(0.86, 0.20, 0.86), "e63946", 2) # Red scarf!
	_st_part(base + Vector3(0, 2.38, 0.44), Vector3(0.14, 0.14, 0.42), "ff7925", 1) # Carrot nose!
	_st_part(base + Vector3(0, 2.82, 0), Vector3(0.82, 0.12, 0.82), "1e293b", 2) # Top hat brim
	_st_part(base + Vector3(0, 3.12, 0), Vector3(0.54, 0.56, 0.54), "1e293b", 2) # Top hat crown


func _add_ski_rack(p: Vector3) -> void:
	_count_prop("ski_rack")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.12, 0), Vector3(2.2, 0.22, 0.75), "7a4829")
	_st_part(base + Vector3(0, 1.15, 0), Vector3(2.2, 0.14, 0.14), "7a4829")
	var scols := ["ef4444", "38bdf8", "ffcf44", "a855f7"]
	for i in 4:
		_st_part(base + Vector3(-0.78 + float(i) * 0.52, 1.15, 0.06), Vector3(0.16, 2.15, 0.08), scols[i], 0, Vector3(0.12, 0, 0))


func _add_balloon_cart(p: Vector3) -> void:
	_count_prop("balloon_cart")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.78, 0), Vector3(1.85, 0.92, 1.15), "ff66b2")
	_st_part(base + Vector3(0, 1.28, 0), Vector3(1.96, 0.12, 1.24), "fff7db")
	for sx in [-0.72, 0.72]:
		_st_part(base + Vector3(sx, 0.34, 0.62), Vector3(0.62, 0.16, 0.62), "1e293b", 2, Vector3(PI * 0.5, 0, 0))
	var cluster := Node3D.new()
	cluster.position = base + Vector3(0, 2.55, 0)
	add_child(cluster)
	var bcols := ["ff424b", "ffcf44", "27b3ff", "6df3c8", "a65cef"]
	for bi in 5:
		var ang: float = float(bi) * TAU / 5.0
		var bp := Vector3(cos(ang) * 0.52, 0.45 + float(bi % 2) * 0.32, sin(ang) * 0.52)
		toys.rod(cluster, Vector3(0, -1.25, 0), bp, 0.04, "fff7db")
		toys.part(cluster, bp, Vector3(0.68, 0.82, 0.68), bcols[bi], 1)
	balloon_clusters.append(cluster)


func _add_popcorn_stand(p: Vector3) -> void:
	_count_prop("popcorn_stand")
	var base := Vector3(p.x, _gy(p.x, p.z), p.z)
	_st_part(base + Vector3(0, 0.68, 0), Vector3(1.65, 1.36, 1.25), "e63946")
	_st_part(base + Vector3(0, 0.68, 0.64), Vector3(0.45, 1.36, 0.05), "ffffff")
	_st_part(base + Vector3(0, 1.82, 0), Vector3(1.48, 0.96, 1.08), "bae6fd") # Glass popcorn kettle case
	_st_part(base + Vector3(0, 1.56, 0), Vector3(1.22, 0.42, 0.86), "fef08a", 1) # Fluffy popcorn pile!
	_st_part(base + Vector3(0, 2.52, 0), Vector3(1.96, 0.58, 1.54), "ffcf44", 4)


func _st_flush_batches() -> void:
	for kind in _batches:
		var list: Array = _batches[kind]
		var node := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var mesh: Mesh = district.make_batch_mesh(int(kind))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.72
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

	# Emissive Streetlamp Bulbs (toggled ON at Night!)
	if not _night_lamp_bulbs.is_empty():
		night_lamps_node = MultiMeshInstance3D.new()
		var lm := MultiMesh.new()
		lm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := SphereMesh.new()
		bm.radial_segments = 10
		bm.rings = 5
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color("fff3c4")
		lmat.emission_enabled = true
		lmat.emission = Color("ffd866")
		lmat.emission_energy_multiplier = 2.2
		bm.material = lmat
		lm.mesh = bm
		lm.instance_count = _night_lamp_bulbs.size()
		for j in lm.instance_count:
			lm.set_instance_transform(j, _night_lamp_bulbs[j])
		night_lamps_node.multimesh = lm
		night_lamps_node.visible = false
		add_child(night_lamps_node)

	# Warm Soft Golden Light Pools on Sidewalks at Night!
	if not _night_lamp_pools.is_empty():
		night_pools_node = MultiMeshInstance3D.new()
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		var qm := PlaneMesh.new()
		qm.size = Vector2(1.0, 1.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(1.0, 0.88, 0.52, 0.28)
		pmat.albedo_texture = toys.get_soft_circle_tex()
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qm.material = pmat
		pm.mesh = qm
		pm.instance_count = _night_lamp_pools.size()
		for j in pm.instance_count:
			pm.set_instance_transform(j, _night_lamp_pools[j])
		night_pools_node.multimesh = pm
		night_pools_node.visible = false
		add_child(night_pools_node)


func set_night(on: bool) -> void:
	if is_instance_valid(night_lamps_node):
		night_lamps_node.visible = on
	if is_instance_valid(night_pools_node):
		night_pools_node.visible = on


func is_ew_red() -> bool:
	return ew_phase == 2


func _update_signal_meshes() -> void:
	for tl in traffic_lights:
		var ew: Array = tl["ew"]
		var ns: Array = tl["ns"]
		ew[0].material_override = _mat_red_on if ew_phase == 2 else _mat_lens_off
		ew[1].material_override = _mat_yel_on if ew_phase == 1 else _mat_lens_off
		ew[2].material_override = _mat_grn_on if ew_phase == 0 else _mat_lens_off
		ns[0].material_override = _mat_red_on if ns_phase == 2 else _mat_lens_off
		ns[1].material_override = _mat_yel_on if ns_phase == 1 else _mat_lens_off
		ns[2].material_override = _mat_grn_on if ns_phase == 0 else _mat_lens_off


func tick(dt: float, clock: float) -> void:
	light_timer = fposmod(light_timer + dt, LIGHT_CYCLE)
	var new_ew: int = 0 if light_timer < 6.5 else (1 if light_timer < 8.0 else 2)
	var new_ns: int = 2 if light_timer < 8.0 else (0 if light_timer < 14.5 else 1)
	if new_ew != ew_phase or new_ns != ns_phase:
		ew_phase = new_ew
		ns_phase = new_ns
		_update_signal_meshes()
	for jet in fountain_jets:
		if is_instance_valid(jet):
			jet.scale.y = 0.85 + sin(clock * 6.5) * 0.22
			jet.rotation.y += dt * 2.2
	for bc in balloon_clusters:
		if is_instance_valid(bc):
			bc.position.y = 2.55 + sin(clock * 2.4) * 0.16
			bc.rotation.z = sin(clock * 1.8) * 0.08
