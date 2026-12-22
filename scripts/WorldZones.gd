extends Node3D

## Siren City — Milestone 8: Compact 4-Square Super-City (2x2) + Dynamic City Events
## 4 unmistakably distinct 90x90 super-districts covering [-45..+135] x [-45..+135]:
##   NW (0,  0): Rescue Downtown
##   NE (90, 0): Harbor & Funfair Pier
##   SW (0, 90): Pinewood, Alpine & Meadow Valley
##   SE (90,90): Skyport, Suburbs & Quarry
## Includes sculpted elevation (hills, 2 arch overpasses, Golden-Gate Bay bridge, 4 stunt ramps),
## animated ocean wave shader, drifting 3D sky clouds, rigged wildlife, 4 Golden Super-Stars,
## emergent rescue chains, and rotating Dynamic City-Wide Events!

const ModelKit = preload("res://scripts/ModelKit.gd")
var toys = preload("res://scripts/Toys.gd").new()
const SUB_MODELS: Array = ["sub_a.glb", "sub_b.glb", "sub_c.glb", "sub_d.glb", "sub_e.glb", "sub_f.glb"]
var game = null
var car = null
var _batches: Dictionary = {}

# 4 Compact Super-Districts (2x2 Grid, each cell 90x90)
const ZONES := [
	{"id": "downtown", "name": "RESCUE DOWNTOWN",    "cx":  0, "cz":  0, "ground": "79cf82", "map_col": "5ea870", "icon": "🚨"},
	{"id": "harbor",   "name": "HARBOR & FUNFAIR",   "cx": 90, "cz":  0, "ground": "f5d782", "map_col": "45c4e0", "icon": "🏖"},
	{"id": "valley",   "name": "PINEWOOD & FARM",    "cx":  0, "cz": 90, "ground": "58b85c", "map_col": "4ea854", "icon": "🌲"},
	{"id": "skyport",  "name": "SKYPORT & SUBURBS",  "cx": 90, "cz": 90, "ground": "86d978", "map_col": "ff9ebb", "icon": "✈"},
]

# Animated landmarks & wildlife
var airplane: Node3D = null
var radar_dish: Node3D = null
var lighthouse_beam: Node3D = null
var ferris_wheel: Node3D = null
var ferris_gondolas: Array = []
var ferris_notes: Array = []
var carnival_strength: float = 0.0
var carousel: Node3D = null
var carousel_horses: Array = []
var cable_car: Node3D = null
var farm_windmill: Node3D = null
var campfire_smoke: CPUParticles3D = null
var boats: Array = []
var dolphins: Array = []
var animals: Array = []

# 4 Golden Super-Star Collectibles (1 in each of the 4 super-districts!)
var collectibles: Array = []
var secrets_found: int = 0

# Emergent Multi-Step Rescue Chains
var fallen_tree_node: Node3D = null
var fallen_tree_pos: Vector3 = Vector3(0, 0, 56)
var chain_stage: int = 0
var chain_car_node: Node3D = null
var chain_cooldown: float = 0.0
var extra_chains: Array = []

# Dynamic City-Wide Events (rotating Free Drive spectacles across all 4 squares!)
var city_events: Array = []
var active_event_idx: int = 0
var event_timer: float = 0.0
var parade_float: Node3D = null
var active_event_beacon: Node3D = null

# Zone Welcome Banners (2-minute per-zone cooldown!) & Gentle Ambience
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

# 3D Terrain Elevation & Shaders
var hills: Array = []
var bridges: Array = []
var stunt_ramps: Array = []
var ramp_launch_cd: float = 0.0
var ocean_mesh_node: MeshInstance3D = null
var sky_clouds: Array = []


func _wz_part(pos: Vector3, size: Vector3, c: String, kind: int = 0) -> void:
	if not _batches.has(kind):
		_batches[kind] = []
	_batches[kind].append([Transform3D(Basis.from_scale(size), pos), Color(c)])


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
		mat.roughness = 0.78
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
	_build_elevation_features()
	_build_sky_clouds()
	_wz_flush_batches()
	_build_collectibles()
	_build_emergent_chain()
	_build_city_events()
	_setup_ambience()


func get_zone_at(pos: Vector3) -> Dictionary:
	var gx := 90 if pos.x > 45.0 else 0
	var gz := 90 if pos.z > 45.0 else 0
	for z in ZONES:
		if z.cx == gx and z.cz == gz:
			return z
	return ZONES[0]


func get_ground_height(x: float, z: float) -> float:
	if x < 46.0 and z < 46.0:
		return 0.0
	var y: float = 0.0
	for hl in hills:
		var dx: float = x - float(hl.cx)
		var dz: float = z - float(hl.cz)
		var r: float = float(hl.r)
		var d2: float = dx * dx + dz * dz
		if d2 < r * r:
			var hy: float = float(hl.h) * 0.5 * (1.0 + cos(PI * sqrt(d2) / r))
			if hy > y:
				y = hy
	for br in bridges:
		var dx: float = absf(x - float(br.cx))
		var dz: float = absf(z - float(br.cz))
		var hx: float = float(br.hx)
		var hz: float = float(br.hz)
		if dx <= hx and dz <= hz:
			var u: float = (dx / hx) if str(br.axis) == "x" else (dz / hz)
			var by: float = float(br.h) * 0.5 * (1.0 + cos(PI * u))
			if by > y:
				y = by
	for rm in stunt_ramps:
		var p: Vector3 = rm.pos
		var d: Vector3 = rm.dir
		var rt: Vector3 = rm.right
		var rx: float = x - p.x
		var rz: float = z - p.z
		var along: float = rx * d.x + rz * d.z
		var side: float = absf(rx * rt.x + rz * rt.z)
		var rlen: float = float(rm.len)
		if along >= 0.0 and along <= rlen and side <= float(rm.w) * 0.52:
			var ry: float = float(rm.h) * (along / rlen)
			if ry > y:
				y = ry
	return y


func get_ground_normal(x: float, z: float) -> Vector3:
	if x < 45.0 and z < 45.0:
		return Vector3.UP
	var eps: float = 0.5
	var h_l: float = get_ground_height(x - eps, z)
	var h_r: float = get_ground_height(x + eps, z)
	var h_b: float = get_ground_height(x, z - eps)
	var h_f: float = get_ground_height(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_b - h_f).normalized()


func _build_hill_mesh(cx: float, cz: float, radius: float, peak_h: float, base_hex: String, top_hex: String) -> void:
	hills.append({"cx": cx, "cz": cz, "r": radius, "h": peak_h})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 20
	var rings: int = 7
	var c_base := Color(base_hex)
	var c_top := Color(top_hex)
	for ri in rings:
		var t0: float = float(ri) / float(rings)
		var t1: float = float(ri + 1) / float(rings)
		var r0: float = t0 * radius
		var r1: float = t1 * radius
		var y0: float = peak_h * 0.5 * (1.0 + cos(PI * t0)) - 0.05
		var y1: float = peak_h * 0.5 * (1.0 + cos(PI * t1)) - 0.05
		var col0: Color = c_top.lerp(c_base, t0)
		var col1: Color = c_top.lerp(c_base, t1)
		for si in segs:
			var a0: float = float(si) * TAU / float(segs)
			var a1: float = float(si + 1) * TAU / float(segs)
			var v00 := Vector3(cx + cos(a0) * r0, y0, cz + sin(a0) * r0)
			var v01 := Vector3(cx + cos(a1) * r0, y0, cz + sin(a1) * r0)
			var v10 := Vector3(cx + cos(a0) * r1, y1, cz + sin(a0) * r1)
			var v11 := Vector3(cx + cos(a1) * r1, y1, cz + sin(a1) * r1)
			if ri == 0:
				st.set_color(col0); st.add_vertex(v00)
				st.set_color(col1); st.add_vertex(v11)
				st.set_color(col1); st.add_vertex(v10)
			else:
				st.set_color(col0); st.add_vertex(v00)
				st.set_color(col0); st.add_vertex(v01)
				st.set_color(col1); st.add_vertex(v11)
				st.set_color(col0); st.add_vertex(v00)
				st.set_color(col1); st.add_vertex(v11)
				st.set_color(col1); st.add_vertex(v10)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.82
	mi.material_override = mat
	add_child(mi)


func _build_arch_overpass(cx: float, cz: float, hx: float, hz: float, peak_h: float, axis: String = "x") -> void:
	bridges.append({"cx": cx, "cz": cz, "hx": hx, "hz": hz, "h": peak_h, "axis": axis})
	var steps: int = 12
	var half_span: float = hx if axis == "x" else hz
	var half_w: float = hz if axis == "x" else hx
	var seg_len: float = (half_span * 2.0) / float(steps)
	for i in steps:
		var u0: float = -half_span + float(i) * seg_len
		var u1: float = u0 + seg_len
		var um: float = (u0 + u1) * 0.5
		var y0: float = peak_h * 0.5 * (1.0 + cos(PI * absf(u0) / half_span))
		var y1: float = peak_h * 0.5 * (1.0 + cos(PI * absf(u1) / half_span))
		var ym: float = (y0 + y1) * 0.5
		var slope: float = atan2(y1 - y0, seg_len)
		var seg_d: float = sqrt(seg_len * seg_len + (y1 - y0) * (y1 - y0)) + 0.12
		var seg_root := Node3D.new()
		if axis == "x":
			seg_root.position = Vector3(cx + um, ym, cz)
			seg_root.rotation.z = slope
		else:
			seg_root.position = Vector3(cx, ym, cz + um)
			seg_root.rotation.y = -PI * 0.5
			seg_root.rotation.z = slope
		add_child(seg_root)
		toys.part(seg_root, Vector3(0, -0.18, 0), Vector3(seg_d, 0.36, half_w * 2.0), "4c6078")
		if i % 2 == 0:
			toys.part(seg_root, Vector3(0, 0.03, 0), Vector3(seg_d * 0.65, 0.04, 0.30), "ffcf44")
		for side in [-1, 1]:
			toys.part(seg_root, Vector3(0, 0.34, side * (half_w - 0.16)), Vector3(seg_d, 0.48, 0.32), "e2e8f0")
			toys.part(seg_root, Vector3(0, 0.58, side * (half_w - 0.16)), Vector3(seg_d, 0.10, 0.36), "ffcf44")
	for pu in [-half_span * 0.42, half_span * 0.42]:
		var py: float = peak_h * 0.5 * (1.0 + cos(PI * absf(pu) / half_span))
		for side in [-1, 1]:
			var pp: Vector3 = Vector3(cx + pu, py * 0.5, cz + side * (half_w - 0.55)) if axis == "x" else Vector3(cx + side * (half_w - 0.55), py * 0.5, cz + pu)
			_wz_part(pp, Vector3(1.2, maxf(0.4, py), 1.2), "94a3b8")


func _build_stunt_ramp(pos: Vector3, yaw: float, rlen: float, rw: float, rh: float) -> void:
	var dir := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
	var right := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
	stunt_ramps.append({"pos": pos, "dir": dir, "right": right, "len": rlen, "w": rw, "h": rh})
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = rw * 0.5
	var fl := Vector3(-hw, 0.0, 0.0)
	var fr := Vector3(hw, 0.0, 0.0)
	var bl := Vector3(-hw, 0.0, rlen)
	var br := Vector3(hw, 0.0, rlen)
	var tl := Vector3(-hw, rh, rlen)
	var tr := Vector3(hw, rh, rlen)
	var c_deck := Color("ffb421")
	var c_side := Color("ff6b35")
	st.set_color(c_deck); st.add_vertex(fl); st.set_color(c_deck); st.add_vertex(fr); st.set_color(c_deck); st.add_vertex(tr)
	st.set_color(c_deck); st.add_vertex(fl); st.set_color(c_deck); st.add_vertex(tr); st.set_color(c_deck); st.add_vertex(tl)
	st.set_color(c_side); st.add_vertex(bl); st.set_color(c_side); st.add_vertex(tl); st.set_color(c_side); st.add_vertex(tr)
	st.set_color(c_side); st.add_vertex(bl); st.set_color(c_side); st.add_vertex(tr); st.set_color(c_side); st.add_vertex(br)
	st.set_color(c_side); st.add_vertex(fl); st.set_color(c_side); st.add_vertex(tl); st.set_color(c_side); st.add_vertex(bl)
	st.set_color(c_side); st.add_vertex(fr); st.set_color(c_side); st.add_vertex(br); st.set_color(c_side); st.add_vertex(tr)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.62
	mi.material_override = mat
	root.add_child(mi)
	var tilt: float = -atan2(rh, rlen)
	var diag: float = sqrt(rlen * rlen + rh * rh)
	for side in [-1, 1]:
		var rail: MeshInstance3D = toys.part(root, Vector3(side * (hw - 0.14), rh * 0.5 + 0.14, rlen * 0.5), Vector3(0.24, 0.24, diag), "fff7db")
		rail.rotation.x = tilt
	for k in 3:
		var t: float = 0.24 + float(k) * 0.26
		var stripe: MeshInstance3D = toys.part(root, Vector3(0, rh * t + 0.04, rlen * t), Vector3(rw * 0.72, 0.05, 0.52), "ff424b" if k == 2 else "fff7db")
		stripe.rotation.x = tilt


func _build_elevation_features() -> void:
	# 1. Rolling Sculpted Meadow & Alpine Hills inside SW Valley (0, 90)
	_build_hill_mesh(-28.0, 58.0, 10.5, 2.2, "3f9e59", "74c96b")    # Pinewood North Knoll
	_build_hill_mesh(-32.0, 102.0, 10.0, 2.5, "c4daeb", "ffffff")   # Alpine Snow Slope
	_build_hill_mesh(28.0, 58.0, 9.5, 2.0, "8ec957", "b9e275")      # Meadow Farm Knoll

	# 2. East & South Gateway Highway Arch Overpasses out of Downtown!
	_build_arch_overpass(58.0, 0.0, 10.0, 4.45, 2.25, "x")   # Downtown -> Harbor & Funfair
	_build_arch_overpass(0.0, 58.0, 4.45, 10.0, 2.25, "z")   # Downtown -> Pinewood & Farm

	# 3. 4 Interactive Stunt Jump Ramps across the 4 Super-Districts!
	_build_stunt_ramp(Vector3(72.0, 0.0, -10.0), PI * 0.5, 6.2, 5.0, 1.85)  # Harbor Boardwalk Ramp
	_build_stunt_ramp(Vector3(0.0, 0.0, 74.0), 0.0, 6.2, 5.0, 1.85)         # Valley Highway Ramp
	_build_stunt_ramp(Vector3(106.0, 0.0, 66.0), PI * 0.5, 6.2, 5.2, 1.85)  # Skyport Runway Ramp
	_build_stunt_ramp(Vector3(69.0, 0.0, 90.0), PI * 0.5, 6.2, 5.0, 1.85)   # Suburbs-to-Quarry Ramp


func _build_sky_clouds() -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.98, 0.99, 1.0, 0.84)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var c_sh_mat := StandardMaterial3D.new()
	c_sh_mat.albedo_color = Color(0.06, 0.14, 0.24, 0.12)
	c_sh_mat.albedo_texture = toys.get_soft_circle_tex()
	c_sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c_sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	c_sh_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var puff_mesh: Mesh = toys._get_shared_mesh(1)
	var quad_mesh := PlaneMesh.new()
	quad_mesh.size = Vector2(1.0, 1.0)
	for i in 12:
		var cx: float = -35.0 + float(i) * 15.0
		var cz: float = -30.0 + fposmod(float(i) * 43.0, 155.0)
		var cl := Node3D.new()
		cl.position = Vector3(cx, 25.0 + float(i % 3) * 2.2, cz)
		add_child(cl)
		for pi in 3:
			var pm := MeshInstance3D.new()
			pm.mesh = puff_mesh
			pm.material_override = cloud_mat
			pm.position = Vector3((float(pi) - 1.0) * 3.8, 0.6 if pi == 1 else 0.0, float(pi % 2) * 1.1)
			pm.scale = Vector3(6.8 if pi == 1 else 4.8, 2.8 if pi == 1 else 2.2, 5.2)
			pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cl.add_child(pm)
		var sh := MeshInstance3D.new()
		sh.mesh = quad_mesh
		sh.material_override = c_sh_mat
		sh.position = Vector3(cx, 0.08, cz)
		sh.scale = Vector3(16.0, 1.0, 11.0)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sh)
		sky_clouds.append({"cloud": cl, "shadow": sh, "speed": 1.4 + float(i % 4) * 0.45})


func _build_highways() -> void:
	# Clean 2x2 Highway Ring connecting all 4 Super-Districts: x=0, x=90, z=0, z=90!
	_wz_part(Vector3(0, 0.02, 88), Vector3(8.5, 0.05, 92), "4c6078")     # South highway Downtown -> Valley
	_wz_part(Vector3(90, 0.02, 45), Vector3(8.5, 0.05, 174), "4c6078")   # East N-S highway Harbor <-> Skyport
	_wz_part(Vector3(84, 0.025, 0), Vector3(84, 0.05, 8.5), "4c6078")    # East highway Downtown -> Harbor
	_wz_part(Vector3(45, 0.025, 90), Vector3(174, 0.05, 8.5), "4c6078")  # South E-W highway Valley <-> Skyport
	for z in range(44, 130, 8):
		_wz_part(Vector3(0, 0.055, z), Vector3(0.28, 0.02, 3.4), "ffcf44")
	for z in range(-36, 130, 8):
		_wz_part(Vector3(90, 0.055, z), Vector3(0.28, 0.02, 3.4), "ffcf44")
	for x in range(44, 120, 8):
		_wz_part(Vector3(x, 0.06, 0), Vector3(3.4, 0.02, 0.28), "ffcf44")
	for x in range(-36, 130, 8):
		_wz_part(Vector3(x, 0.06, 90), Vector3(3.4, 0.02, 0.28), "ffcf44")


func _build_all_neighborhoods() -> void:
	for z in ZONES:
		if z.id == "downtown":
			continue
		_wz_part(Vector3(z.cx, -0.22, z.cz), Vector3(90, 0.36, 90), z.ground)
	_build_harbor_funfair(Vector3(90, 0, 0))
	_build_pinewood_valley(Vector3(0, 0, 90))
	_build_skyport_suburbs(Vector3(90, 0, 90))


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


# SQUARE 2 (NE: 90, 0) — TURQUOISE HARBOR & FUNFAIR BOARDWALK!
func _build_harbor_funfair(c: Vector3) -> void:
	# Animated Shimmering Turquoise Ocean Water Shader on east coast
	ocean_mesh_node = MeshInstance3D.new()
	var om := PlaneMesh.new()
	om.size = Vector2(38.0, 90.0)
	om.subdivide_width = 20
	om.subdivide_depth = 40
	ocean_mesh_node.mesh = om
	if ResourceLoader.exists("res://shaders/ocean_water.gdshader"):
		var omat := ShaderMaterial.new()
		omat.shader = load("res://shaders/ocean_water.gdshader")
		ocean_mesh_node.material_override = omat
	else:
		ocean_mesh_node.material_override = toys.get_mat("20b8e6")
	ocean_mesh_node.position = c + Vector3(25.0, 0.02, 0.0)
	add_child(ocean_mesh_node)
	game.district.solid(c + Vector3(25, 1.5, -24.5), Vector3(38, 3.0, 41.0), game.district, 8, false)
	game.district.solid(c + Vector3(25, 1.5, 24.5), Vector3(38, 3.0, 41.0), game.district, 8, false)
	game.district.solid(c + Vector3(34.5, 1.5, 0), Vector3(19.0, 3.0, 8.0), game.district, 8, false)

	# Drivable Arched Golden-Gate Suspension Bridge over Turquoise Bay!
	var br_cx: float = c.x + 16.0
	var br_hx: float = 12.0
	var br_hz: float = 3.2
	var br_h: float = 2.35
	bridges.append({"cx": br_cx, "cz": c.z, "hx": br_hx, "hz": br_hz, "h": br_h, "axis": "x"})
	var b_steps: int = 12
	var b_seg: float = (br_hx * 2.0) / float(b_steps)
	for bi in b_steps:
		var u0: float = -br_hx + float(bi) * b_seg
		var u1: float = u0 + b_seg
		var um: float = (u0 + u1) * 0.5
		var y0: float = br_h * 0.5 * (1.0 + cos(PI * absf(u0) / br_hx))
		var y1: float = br_h * 0.5 * (1.0 + cos(PI * absf(u1) / br_hx))
		var ym: float = (y0 + y1) * 0.5
		var slope: float = atan2(y1 - y0, b_seg)
		var seg_d: float = sqrt(b_seg * b_seg + (y1 - y0) * (y1 - y0)) + 0.1
		var b_node := Node3D.new()
		b_node.position = Vector3(br_cx + um, ym, c.z)
		b_node.rotation.z = slope
		add_child(b_node)
		toys.part(b_node, Vector3(0, -0.16, 0), Vector3(seg_d, 0.34, br_hz * 2.0), "a47148")
		for side in [-1, 1]:
			toys.part(b_node, Vector3(0, 0.38, side * (br_hz - 0.14)), Vector3(seg_d, 0.18, 0.18), "ff595e")
			toys.part(b_node, Vector3(0, 0.18, side * (br_hz - 0.14)), Vector3(0.20, 0.42, 0.20), "e63946")
	for tx_off in [-6.0, 6.0]:
		var tx: float = br_cx + tx_off
		for side in [-1, 1]:
			_wz_part(Vector3(tx, 5.2, c.z + side * (br_hz + 0.18)), Vector3(0.75, 10.6, 0.75), "e63946")
		_wz_part(Vector3(tx, 9.8, c.z), Vector3(0.62, 0.65, br_hz * 2.0 + 0.6), "e63946")
		_wz_part(Vector3(tx, 6.8, c.z), Vector3(0.55, 0.55, br_hz * 2.0 + 0.5), "e63946")
	for side in [-1, 1]:
		var sz_c: float = c.z + side * (br_hz + 0.18)
		var t_l := Vector3(br_cx - 6.0, 10.0, sz_c)
		var t_r := Vector3(br_cx + 6.0, 10.0, sz_c)
		var mid := Vector3(br_cx, 6.6, sz_c)
		toys.rod(self, Vector3(br_cx - br_hx, 0.4, sz_c), t_l, 0.16, "ff7b54")
		toys.rod(self, t_l, mid, 0.16, "ff7b54")
		toys.rod(self, mid, t_r, 0.16, "ff7b54")
		toys.rod(self, t_r, Vector3(br_cx + br_hx, 0.4, sz_c), 0.16, "ff7b54")
		for sx in [-9.0, -3.0, 0.0, 3.0, 9.0]:
			var sy_deck: float = br_h * 0.5 * (1.0 + cos(PI * absf(sx) / br_hx))
			var sy_top: float = 6.6 + (absf(sx) / 6.0) * 3.4 if absf(sx) <= 6.0 else lerpf(10.0, 0.4, (absf(sx) - 6.0) / 6.0)
			toys.rod(self, Vector3(br_cx + sx, sy_deck + 0.3, sz_c), Vector3(br_cx + sx, sy_top, sz_c), 0.08, "fff7db")

	# Detailed Red & White Gallery Lighthouse + Translucent Rotating Light Cone
	var lh := c + Vector3(28, 0, -26)
	game.district.solid_cyl(lh + Vector3.UP * 3, 2.2, 6.0)
	_wz_part(lh + Vector3(0, 0.55, 0), Vector3(5.6, 1.1, 5.6), "7c8a99", 2) # Stone coastal plinth
	for i in 5:
		_wz_part(lh + Vector3(0, 1.5 + i * 2.1, 0), Vector3(4.3 - i * 0.36, 2.1, 4.3 - i * 0.36), "ff424b" if i % 2 == 0 else "ffffff", 2)
	# Observation gallery deck with perimeter railing posts!
	_wz_part(lh + Vector3(0, 11.4, 0), Vector3(3.9, 0.28, 3.9), "1e293b", 2)
	for ri in 8:
		var ra: float = float(ri) * TAU / 8.0
		_wz_part(lh + Vector3(cos(ra) * 1.75, 11.95, sin(ra) * 1.75), Vector3(0.14, 0.9, 0.14), "fff7db", 2)
	_wz_part(lh + Vector3(0, 12.2, 0), Vector3(2.8, 1.45, 2.8), "72e1ff", 2)
	_wz_part(lh + Vector3(0, 13.45, 0), Vector3(3.1, 1.35, 3.1), "e63946", 4)
	_wz_part(lh + Vector3(0, 14.3, 0), Vector3(0.28, 0.65, 0.28), "ffd440", 1)
	lighthouse_beam = Node3D.new()
	lighthouse_beam.position = lh + Vector3(0, 12.3, 0)
	add_child(lighthouse_beam)
	var cone_mi := MeshInstance3D.new()
	var cone_m := CylinderMesh.new()
	cone_m.top_radius = 0.45
	cone_m.bottom_radius = 2.6
	cone_m.height = 14.0
	cone_m.radial_segments = 16
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.96, 0.65, 0.28)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cone_m.material = cone_mat
	cone_mi.mesh = cone_m
	cone_mi.rotation.x = PI * 0.5
	cone_mi.position = Vector3(0, 0, 7.2)
	lighthouse_beam.add_child(cone_mi)

	# Sculpted Bobbing Sailboats (curved hull, cabin, billowing main + jib sails & mast pennant!)
	for i in 3:
		var bt := Node3D.new()
		var bp := c + Vector3(20 + (i % 2) * 12, 0.4, -14 + i * 16)
		bt.position = bp
		add_child(bt)
		var hull_c: String = ["ff424b", "2563eb", "9b5de5"][i]
		toys.part(bt, Vector3(0, 0.18, 0), Vector3(2.1, 0.72, 4.6), hull_c, 1)
		toys.part(bt, Vector3(0, 0.56, 0), Vector3(1.85, 0.16, 4.1), "d4a373") # Teak deck
		toys.part(bt, Vector3(0, 0.88, -0.55), Vector3(1.25, 0.56, 1.55), "ffffff") # Cabin
		toys.part(bt, Vector3(0, 0.94, 0.24), Vector3(0.95, 0.28, 0.08), "72e1ff") # Cabin glass
		toys.part(bt, Vector3(0, 2.7, 0.2), Vector3(0.16, 4.5, 0.16), "fff7db", 2) # Mast
		toys.part(bt, Vector3(0, 1.35, -0.85), Vector3(0.12, 0.12, 2.2), "a47148") # Boom
		# Billowing Main Sail & Forward Jib Sail!
		var msail: MeshInstance3D = toys.part(bt, Vector3(0.14, 2.75, -0.78), Vector3(0.12, 2.85, 1.95), "ffffff")
		msail.rotation.y = 0.16
		var jsail: MeshInstance3D = toys.part(bt, Vector3(-0.10, 2.35, 1.12), Vector3(0.10, 2.15, 1.25), "ffcf44")
		jsail.rotation.y = -0.18
		toys.part(bt, Vector3(0, 4.92, -0.18), Vector3(0.08, 0.28, 0.65), "ff424b") # Masthead pennant
		boats.append([bt, bp, i * 1.9])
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
			if sc_d != "": dap.play(sc_d)
		else:
			toys.part(dl, Vector3.ZERO, Vector3(0.9, 0.8, 2.6), "4cc9f0", 1)
		dolphins.append([dl, dp, i * 3.1, 0.0])

	# Beachfront Boardwalk Funfair (West side of Harbor square: Ferris Wheel, Carousel, Circus Big-Top, Umbrellas!)
	_wz_part(c + Vector3(-22, 0.03, -24), Vector3(34, 0.05, 32), "ffcf70") # North boardwalk plaza
	_wz_part(c + Vector3(-22, 0.03, 24), Vector3(34, 0.05, 32), "ffcf70")  # South boardwalk plaza
	var gcols := ["ff424b", "ffcf44", "27b3ff", "6df3c8", "a65cef", "ff66b2", "9bdd43", "ff832a"]
	# Detailed Dual-Rim Spoked Ferris Wheel with Self-Leveling Passenger Gondolas at (72, -26)!
	var fw_base := c + Vector3(-18, 0, -26)
	for fz in [-0.6, 0.6]:
		toys.rod(self, fw_base + Vector3(-4.2, 0, fz), fw_base + Vector3(0, 11, fz), 0.45, "fff7db")
		toys.rod(self, fw_base + Vector3(4.2, 0, fz), fw_base + Vector3(0, 11, fz), 0.45, "fff7db")
	toys.rod(self, fw_base + Vector3(-2.6, 4.5, 0), fw_base + Vector3(2.6, 4.5, 0), 0.32, "ff424b")
	game.district.solid(fw_base + Vector3(-3.5, 1.5, 0), Vector3(1.4, 3.0, 1.4))
	game.district.solid(fw_base + Vector3(3.5, 1.5, 0), Vector3(1.4, 3.0, 1.4))
	ferris_wheel = Node3D.new()
	ferris_wheel.position = fw_base + Vector3(0, 11, 0.8)
	add_child(ferris_wheel)
	toys.part(ferris_wheel, Vector3.ZERO, Vector3(1.8, 1.8, 1.3), "ff424b", 2).rotation.x = PI * 0.5
	for i in 8:
		var ang: float = float(i) * TAU / 8.0
		var next_a: float = float(i + 1) * TAU / 8.0
		var p0 := Vector3(cos(ang) * 7.5, sin(ang) * 7.5, 0)
		var p1 := Vector3(cos(next_a) * 7.5, sin(next_a) * 7.5, 0)
		toys.rod(ferris_wheel, Vector3.ZERO, p0, 0.22, "ffcf44")
		toys.rod(ferris_wheel, p0, p1, 0.24, "fff7db") # Outer structural wheel rim!
		var gond := Node3D.new()
		gond.position = p0 + Vector3(0, 0, 0.45)
		ferris_wheel.add_child(gond)
		toys.part(gond, Vector3(0, -0.55, 0), Vector3(1.65, 1.25, 1.35), gcols[i])
		toys.part(gond, Vector3(0, 0.25, 0), Vector3(1.75, 0.22, 1.45), "fff7db") # Gondola roof!
		toys.part(gond, Vector3(0, -0.15, 0), Vector3(1.45, 0.55, 1.20), "72e1ff") # Gondola windows
		ferris_gondolas.append(gond)
	# Floating 3D Carnival Musical Notes rising from the Ferris Wheel when music pops in!
	var note_glyphs: Array = ["♪", "♫", "♪", "♫", "♪"]
	var note_cols: Array = ["ffcf44", "ff66b2", "6df3c8", "27b3ff", "fff7db"]
	for ni in 5:
		var nl := Label3D.new()
		nl.text = note_glyphs[ni]
		nl.font_size = 92
		nl.outline_size = 18
		nl.outline_modulate = Color("123557")
		nl.modulate = Color(note_cols[ni])
		nl.pixel_size = 0.026
		nl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nl.visible = false
		nl.position = fw_base + Vector3(0, 12.0, 1.2)
		add_child(nl)
		ferris_notes.append({"node": nl, "base": fw_base + Vector3(0, 11.5, 1.4), "phase": float(ni) * 0.2})

	# Detailed Scalloped-Canopy Carousel with Bobbing Painted Horses at (72, +24)!
	var cp_c := c + Vector3(-18, 0, 24)
	_wz_part(cp_c + Vector3(0, 0.3, 0), Vector3(10.8, 0.6, 10.8), "ff66b2", 2)
	_wz_part(cp_c + Vector3(0, 0.62, 0), Vector3(10.2, 0.14, 10.2), "ffcf44", 2)
	game.district.solid_cyl(cp_c + Vector3(0, 2.5, 0), 5.2, 5.0)
	carousel = Node3D.new()
	carousel.position = cp_c
	add_child(carousel)
	toys.part(carousel, Vector3(0, 2.9, 0), Vector3(1.25, 5.0, 1.25), "ffcf44", 2)
	toys.part(carousel, Vector3(0, 5.4, 0), Vector3(11.2, 0.9, 11.2), "ff424b", 2)
	toys.part(carousel, Vector3(0, 6.8, 0), Vector3(11.0, 2.2, 11.0), "fff7db", 4) # Conical pavilion roof!
	toys.part(carousel, Vector3(0, 8.2, 0), Vector3(0.42, 0.95, 0.42), "ffd440", 1) # Golden finial
	for i in 6:
		var ang: float = float(i) * TAU / 6.0
		var hx: float = cos(ang) * 3.7
		var hz: float = sin(ang) * 3.7
		toys.part(carousel, Vector3(hx, 2.9, hz), Vector3(0.16, 4.9, 0.16), "ffd440", 2)
		var horse := Node3D.new()
		horse.position = Vector3(hx, 1.9, hz)
		horse.rotation.y = -ang
		carousel.add_child(horse)
		toys.part(horse, Vector3(0, 0, 0), Vector3(0.75, 0.72, 1.45), gcols[i], 1)
		toys.part(horse, Vector3(0, 0.48, 0.62), Vector3(0.45, 0.65, 0.52), gcols[i], 1)
		toys.part(horse, Vector3(0, 0.25, 0), Vector3(0.82, 0.22, 0.55), "ffd440") # Saddle!
		carousel_horses.append([horse, float(i) * 1.1])
	# Striped Circus Big-Top Tent at (58, -24)
	var tent := c + Vector3(-32, 0, -24)
	game.district.solid_cyl(tent + Vector3(0, 2.6, 0), 6.2, 5.2)
	_wz_part(tent + Vector3(0, 2.5, 0), Vector3(12.2, 5.0, 12.2), "ff424b", 2)
	_wz_part(tent + Vector3(0, 5.1, 0), Vector3(12.8, 0.45, 12.8), "ffcf44", 2)
	_wz_part(tent + Vector3(0, 7.2, 0), Vector3(12.6, 4.4, 12.6), "fff7db", 4)
	# Beach Umbrellas along sandy shoreline
	for i in 4:
		var up := c + Vector3(-4, 0, -28 + i * 18)
		if absf(up.z) < 7.0: continue
		_wz_part(up + Vector3(0, 1.6, 0), Vector3(0.22, 3.2, 0.22), "fff7db", 2)
		_wz_part(up + Vector3(0, 3.1, 0), Vector3(4.2, 0.7, 4.2), gcols[i], 4)
	_zone_sign(c + Vector3(0, 15.0, -26), "HARBOR & FUNFAIR", "72e1ff")


# SQUARE 3 (SW: 0, 90) — PINEWOOD FOREST, ALPINE SNOW RIDGE & MEADOW FARM!
func _build_pinewood_valley(c: Vector3) -> void:
	# Biome ground accents: Lush Pinewood NW, Snowy Alpine SW, Golden Meadow Farm East
	_wz_part(c + Vector3(-22, -0.02, -20), Vector3(38, 0.06, 38), "3f9e59") # Pinewood NW
	_wz_part(c + Vector3(-22, -0.01, 22), Vector3(38, 0.06, 38), "d6e6f2")  # Alpine Snow SW
	_wz_part(c + Vector3(22, -0.02, 20), Vector3(36, 0.06, 36), "f4c95d")   # Wheat Field SE
	_wz_part(c + Vector3(22, -0.02, -20), Vector3(36, 0.06, 36), "86cf58")  # Pasture NE

	# Pinewood Forest Trees, Campground Tents, Smoking Campfire & Cabin (NW of Valley)
	var pine_spots := [
		Vector3(-36, 0, -34), Vector3(-24, 0, -36), Vector3(-12, 0, -34),
		Vector3(-36, 0, -18), Vector3(-36, 0, -6), Vector3(-14, 0, -12),
	]
	for i in pine_spots.size():
		var tp: Vector3 = c + pine_spots[i]
		game.district.solid_cyl(tp + Vector3(0, 1.4, 0), 0.55, 2.8)
		var pf: String = "tree_pine_tall.glb" if i % 2 == 0 else "tree_pine_round.glb"
		if ModelKit.place(self, pf, tp, Vector3(4.4, 8.2, 4.4), float(i) * 0.9, true) == null:
			_wz_part(tp + Vector3(0, 1.4, 0), Vector3(0.8, 2.8, 0.8), "7a4829", 2)
	for i in 3:
		var tpos: Vector3 = c + Vector3(-30 + i * 9, 0, -26)
		game.district.solid_building(tpos + Vector3(0, 1.2, 0), Vector3(3.4, 2.4, 3.6), 0.55)
		ModelKit.place(self, "tent_open.glb", tpos, Vector3(3.5, 2.8, 3.5), 0.0, true)
	# Campfire + Rising Smoke Particles
	var cf: Vector3 = c + Vector3(-20, 0, -16)
	game.district.solid_cyl(cf + Vector3(0, 0.8, 0), 0.95, 1.6, game.district, 1, false)
	ModelKit.place(self, "campfire_stones.glb", cf, Vector3(2.4, 1.0, 2.4), 0.0, true)
	_wz_part(cf + Vector3(0, 0.9, 0), Vector3(0.95, 1.3, 0.95), "ff7925", 1)
	_wz_part(cf + Vector3(0, 1.4, 0), Vector3(0.55, 0.8, 0.55), "ffd440", 1)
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
	campfire_smoke.position = cf + Vector3(0, 1.7, 0)
	add_child(campfire_smoke)
	# Forest Cabin + Cozy Timber Porch & Chimney Dressing!
	var cab := c + Vector3(-30, 0, -12)
	game.district.solid_building(cab + Vector3(0, 2.2, 0), Vector3(8.5, 4.4, 7.0), 0.85)
	ModelKit.place(self, "sub_d.glb", cab, Vector3(8.4, 7.2, 6.8), PI, true)
	_dress_suburban_home(cab, -1.0, 0)

	# Alpine Snow Peaks, Drive-Through Mountain Tunnel & Moving Ski-Lift Cable Car (SW of Valley)
	for pk in [Vector3(-34, 0, 32), Vector3(-14, 0, 34)]:
		var mp: Vector3 = c + pk
		_wz_part(mp + Vector3(0, 4.8, 0), Vector3(14.5, 9.6, 14.5), "6b7c93", 4)
		game.district.solid_building(mp + Vector3(0, 4.0, 0), Vector3(14, 8, 14), 2.0)
		_wz_part(mp + Vector3(0, 7.6, 0), Vector3(9.2, 5.6, 9.2), "ffffff", 4)
	var tun := c + Vector3(-20, 0, 14)
	_wz_part(tun + Vector3(-5.8, 3.2, 0), Vector3(3.0, 6.4, 14), "5c6d82")
	game.district.solid(tun + Vector3(-5.8, 3.2, 0), Vector3(3.0, 6.4, 14))
	_wz_part(tun + Vector3(5.8, 3.2, 0), Vector3(3.0, 6.4, 14), "5c6d82")
	game.district.solid(tun + Vector3(5.8, 3.2, 0), Vector3(3.0, 6.4, 14))
	_wz_part(tun + Vector3(0, 6.6, 0), Vector3(14.8, 3.2, 14), "7a8ca3")
	_wz_part(tun + Vector3(0, 8.8, 0), Vector3(12.2, 2.4, 12.6), "ffffff", 3)
	toys.rod(self, c + Vector3(-34, 9.0, 32), c + Vector3(-14, 9.0, 34), 0.16, "203354")
	cable_car = Node3D.new()
	cable_car.position = c + Vector3(-24, 7.6, 33)
	add_child(cable_car)
	toys.part(cable_car, Vector3.ZERO, Vector3(2.8, 2.2, 2.2), "ff424b")
	toys.part(cable_car, Vector3(0, 0.2, 0), Vector3(2.9, 0.9, 1.6), "72e1ff")

	# Sunny Meadow Farm: Red Barn, Grain Silo & Spinning Windmill (East half of Valley)
	var bp := c + Vector3(24, 0, 22)
	game.district.solid_building(bp + Vector3(0, 3.0, 0), Vector3(12, 6.0, 10), 1.0)
	ModelKit.place(self, "ind_barn.glb", bp, Vector3(11.8, 8.8, 9.8), 0.0, true)
	var silo := bp + Vector3(8.5, 0, -1)
	game.district.solid_cyl(silo + Vector3(0, 5.0, 0), 2.1, 10.0)
	ModelKit.place(self, "ind_silo.glb", silo, Vector3(4.4, 9.6, 4.4), 0.0, false)
	# Detailed Tapered Timber Lattice Farm Windmill!
	for wx in [-0.75, 0.75]:
		for wz in [-0.75, 0.75]:
			toys.rod(self, c + Vector3(22 + wx, 0.0, -20 + wz), c + Vector3(22 + wx * 0.25, 8.2, -20 + wz * 0.25), 0.22, "8f5633")
	_wz_part(c + Vector3(22, 8.2, -20), Vector3(1.1, 1.0, 1.2), "b5723c")
	game.district.solid_cyl(c + Vector3(22, 2.0, -20), 0.85, 4.0)
	farm_windmill = Node3D.new()
	farm_windmill.position = c + Vector3(22, 8.2, -19.2)
	add_child(farm_windmill)
	toys.part(farm_windmill, Vector3.ZERO, Vector3(0.7, 0.7, 0.45), "ff424b", 2).rotation.x = PI * 0.5
	for i in 4:
		var b_arm := Node3D.new()
		b_arm.rotation.z = float(i) * PI * 0.5
		farm_windmill.add_child(b_arm)
		toys.part(b_arm, Vector3(1.65, 0, 0), Vector3(3.2, 0.16, 0.14), "7a4829")
		toys.part(b_arm, Vector3(1.95, 0.34, 0.04), Vector3(2.35, 0.58, 0.08), "fff7db") # Windmill cloth sail!

	# Rigged Forest Wildlife (Panda & Deer) + Rigged Farm Animals (Cows, Sheep & Pig!)
	var wild_specs := [
		{"file": "anim_panda.glb", "home": c + Vector3(-16, 0, -8),  "h": 2.1,  "sfx": "13_dino_roar.wav",    "sx": 1.9, "sz": 2.0, "kind": "bear"},
		{"file": "anim_deer.glb",  "home": c + Vector3(-28, 0, -20), "h": 2.25, "sfx": "08_boing_spring.wav", "sx": 1.7, "sz": 1.9, "kind": "bear"},
		{"file": "anim_cow.glb",   "home": c + Vector3(16, 0, -10),  "h": 1.85, "sfx": "12_cow_moo.wav",      "sx": 1.6, "sz": 2.2, "kind": "farm"},
		{"file": "anim_sheep.glb", "home": c + Vector3(28, 0, -10),  "h": 1.32, "sfx": "12_cow_moo.wav",      "sx": 1.3, "sz": 1.6, "kind": "farm"},
		{"file": "anim_pig.glb",   "home": c + Vector3(14, 0, 12),   "h": 1.22, "sfx": "08_boing_spring.wav", "sx": 1.3, "sz": 1.8, "kind": "farm"},
		{"file": "anim_cow.glb",   "home": c + Vector3(32, 0, 10),   "h": 1.78, "sfx": "12_cow_moo.wav",      "sx": 1.6, "sz": 2.1, "kind": "farm"},
		{"file": "anim_sheep.glb", "home": c + Vector3(22, 0, 8),    "h": 1.28, "sfx": "12_cow_moo.wav",      "sx": 1.3, "sz": 1.6, "kind": "farm"},
	]
	for i in wild_specs.size():
		var ws: Dictionary = wild_specs[i]
		_spawn_rigged_animal(ws.home, str(ws.file), float(ws.h), float(ws.sx), float(ws.sz), float(i) * 1.4, 0.95, 4.8, str(ws.kind), str(ws.sfx))
	_zone_sign(c + Vector3(0, 10.5, -18), "PINEWOOD & FARM", "9bdd43")


# SQUARE 4 (SE: 90, 90) — SKYPORT AIRPORT, SUNNY SUBURBS & SUNSTONE QUARRY!
func _build_skyport_suburbs(c: Vector3) -> void:
	# Biome pads: Airport Asphalt North, Suburbs Lawn SW, Quarry Terracotta SE
	_wz_part(c + Vector3(0, -0.02, -22), Vector3(84, 0.06, 36), "697a8c")
	_wz_part(c + Vector3(22, -0.02, 22), Vector3(40, 0.06, 38), "c98a55")

	# Skyport Airport Runway, Terminal, Control Tower & Circling Jet!
	_wz_part(c + Vector3(0, 0.04, -24), Vector3(72, 0.06, 12), "2c3847")
	for i in range(-30, 31, 8):
		_wz_part(c + Vector3(i, 0.08, -24), Vector3(4.2, 0.02, 0.6), "ffffff")
		_wz_part(c + Vector3(i, 0.3, -30.5), Vector3(0.4, 0.5, 0.4), "38bbec", 1)
		_wz_part(c + Vector3(i, 0.3, -17.5), Vector3(0.4, 0.5, 0.4), "ffcf44", 1)
	var term := c + Vector3(-18, 0, -10)
	game.district.solid_building(term + Vector3(0, 2.5, 0), Vector3(20, 5.0, 9.5), 1.0)
	ModelKit.place(self, "ind_terminal.glb", term, Vector3(19.6, 8.8, 9.2), PI, true)
	# Detailed Panoramic Control Tower & Sleek Twin-Engine Commercial Jetliner!
	var tw := c + Vector3(18, 0, -10)
	game.district.solid_building(tw + Vector3(0, 5.5, 0), Vector3(4.5, 11, 4.5), 0.75)
	_wz_part(tw + Vector3(0, 0.55, 0), Vector3(5.6, 1.1, 5.6), "64748b")
	_wz_part(tw + Vector3(0, 5.4, 0), Vector3(3.8, 8.8, 3.8), "f8fafc")
	_wz_part(tw + Vector3(0, 5.4, 1.95), Vector3(1.2, 8.2, 0.14), "72e1ff") # Glass elevator shaft!
	_wz_part(tw + Vector3(0, 10.0, 0), Vector3(6.2, 0.65, 6.2), "cbd5e1", 2)
	_wz_part(tw + Vector3(0, 11.4, 0), Vector3(7.0, 2.2, 7.0), "38bbec", 2)
	_wz_part(tw + Vector3(0, 12.7, 0), Vector3(8.2, 0.55, 8.2), "e2e8f0", 2) # Overhanging sun-shade roof
	_wz_part(tw + Vector3(1.8, 14.0, 0), Vector3(0.18, 2.4, 0.18), "ff424b", 2) # Radio antenna spire
	radar_dish = Node3D.new()
	radar_dish.position = tw + Vector3(0, 13.4, 0)
	add_child(radar_dish)
	toys.part(radar_dish, Vector3(0, 0.35, 0), Vector3(4.2, 0.32, 0.72), "ff424b")
	toys.part(radar_dish, Vector3(0, 0.12, 0), Vector3(0.65, 0.55, 0.65), "334155", 2)
	airplane = Node3D.new()
	airplane.position = c + Vector3(-20, 1.5, -24)
	add_child(airplane)
	toys.part(airplane, Vector3(0, 0, 0), Vector3(1.55, 1.48, 7.8), "ffffff", 2).rotation.x = PI * 0.5
	toys.part(airplane, Vector3(0, -0.05, 4.1), Vector3(1.45, 1.32, 2.1), "ffffff", 1) # Tapered nose cone
	toys.part(airplane, Vector3(0, 0.34, 3.8), Vector3(1.18, 0.42, 0.72), "1e293b", 1) # Cockpit visor
	toys.part(airplane, Vector3(0, 0.05, 0.2), Vector3(8.8, 0.18, 1.95), "27b3ff") # Main wings
	for es in [-1, 1]:
		toys.part(airplane, Vector3(es * 2.2, -0.35, 0.75), Vector3(0.62, 1.65, 0.62), "cbd5e1", 2).rotation.x = PI * 0.5 # Turbofan pod
		toys.part(airplane, Vector3(es * 4.4, 0.35, 0.0), Vector3(0.16, 0.68, 0.95), "ff424b") # Wingtip winglets!
	toys.part(airplane, Vector3(0, 1.35, -3.25), Vector3(0.24, 2.25, 1.65), "ff424b") # Tall tail fin
	toys.part(airplane, Vector3(0, 0.22, -3.35), Vector3(3.4, 0.16, 1.05), "27b3ff")

	# Sunny Suburbs Storybook Cottages with Picket Fences, Awnings, Flower Boxes, Pools & Dogs!
	var sub_spots := [
		Vector3(-30, 0, 14), Vector3(-14, 0, 14),
		Vector3(-30, 0, 30), Vector3(-14, 0, 30),
	]
	for i in sub_spots.size():
		var hp: Vector3 = c + sub_spots[i]
		game.district.solid_building(hp + Vector3(0, 2.0, 0), Vector3(8.0, 4.0, 6.8), 0.85)
		ModelKit.place(self, SUB_MODELS[i % SUB_MODELS.size()], hp, Vector3(7.9, 7.2, 6.7), PI, true)
		_dress_suburban_home(hp, -1.0, i)
		if i % 2 == 0:
			_wz_part(hp + Vector3(0, 0.08, 6.2), Vector3(5.5, 0.12, 3.4), "38bbec")
			_wz_part(hp + Vector3(0, 0.06, 6.2), Vector3(6.2, 0.08, 4.0), "fff7db")
			# Cute poolside umbrella beside backyard pool!
			_wz_part(hp + Vector3(3.5, 1.25, 6.2), Vector3(0.12, 2.5, 0.12), "fff7db", 2)
			_wz_part(hp + Vector3(3.5, 2.38, 6.2), Vector3(2.4, 0.55, 2.4), "ff66b2" if i == 0 else "ffcf44", 4)
	for i in 3:
		var dh: Vector3 = c + Vector3(-32 + i * 11, 0, 22)
		_spawn_rigged_animal(dh, "anim_dog.glb", [1.05, 1.15, 0.94][i], 1.15, 1.45, float(i) * 1.8, 1.35, 4.0, "dog", "08_boing_spring.wav")

	# Sunstone Quarry Canyon, Rock Crusher & Boulders (SE of Skyport)
	game.district.solid_building(c + Vector3(30, 1.5, 28), Vector3(14, 3, 18), 1.2)
	for i in 3:
		_wz_part(c + Vector3(30, 1.5 + i * 2.4, 28 + i * 1.6), Vector3(14 - i * 2.8, 2.5, 18 - i * 2.8), ["b8733f", "c98a55", "d9a16c"][i])
	var cr := c + Vector3(14, 0, 26)
	game.district.solid_building(cr + Vector3(0, 3.0, 0), Vector3(9, 6, 8), 0.85)
	ModelKit.place(self, "ind_crusher.glb", cr, Vector3(9.0, 8.2, 8.0), 0.0, true)
	for i in 4:
		var mp: Vector3 = c + Vector3(10 + i * 7.5, 0, 12 + (i % 2) * 4)
		game.district.solid_cyl(mp + Vector3(0, 1.1, 0), 2.0, 2.2)
		ModelKit.place(self, "rock_a.glb" if i % 2 == 0 else "rock_b.glb", mp, Vector3(4.2, 3.0, 4.2), float(i) * 1.1, true)
	_zone_sign(c + Vector3(0, 11.5, -10), "SKYPORT & SUBURBS", "ffcf44")


func _dress_suburban_home(p: Vector3, front_sgn: float, idx: int) -> void:
	# Storybook front yard dressing: stepping stones, striped porch awning, window flower boxes,
	# white picket front fence flanking the gate & cozy brick chimney!
	var fz: float = front_sgn * 3.45
	var ac: String = ["ff595e", "27b3ff", "ffcf44", "9b5de5"][idx % 4]
	_wz_part(p + Vector3(0, 0.10, fz + front_sgn * 0.35), Vector3(3.0, 0.20, 1.05), "e2d9c8")
	_wz_part(p + Vector3(0, 0.05, fz + front_sgn * 1.15), Vector3(1.5, 0.08, 0.55), "d6cfc2")
	for ai in 5:
		_wz_part(p + Vector3(-1.2 + float(ai) * 0.6, 2.35, fz + front_sgn * 0.40), Vector3(0.58, 0.14, 0.85), ac if ai % 2 == 0 else "fff8e7")
	for dx in [-2.25, 2.25]:
		_wz_part(p + Vector3(dx, 1.05, fz + front_sgn * 0.22), Vector3(1.3, 0.32, 0.42), "b86b43")
		_wz_part(p + Vector3(dx, 1.28, fz + front_sgn * 0.22), Vector3(1.18, 0.24, 0.34), "3ca363", 1)
		_wz_part(p + Vector3(dx, 1.42, fz + front_sgn * 0.24), Vector3(0.32, 0.22, 0.22), "ff5978" if idx % 2 == 0 else "ffd440", 1)
		# Decorative low white picket fence wings along the front edge
		for pk in 3:
			_wz_part(p + Vector3(dx + (float(pk) - 1.0) * 0.55, 0.45, fz + front_sgn * 1.45), Vector3(0.14, 0.90, 0.10), "fff7db")
		_wz_part(p + Vector3(dx, 0.62, fz + front_sgn * 1.45), Vector3(1.55, 0.12, 0.08), "fff7db")
	# Brick chimney rising from cottage roofline
	_wz_part(p + Vector3(2.15, 5.4, -front_sgn * 1.35), Vector3(0.88, 1.45, 0.88), "a64b3a")
	_wz_part(p + Vector3(2.15, 6.18, -front_sgn * 1.35), Vector3(1.06, 0.16, 1.06), "e2d9c8")


func _spawn_rigged_animal(home: Vector3, glb_file: String, target_h: float, sh_x: float, sh_z: float, ang: float, spd: float, rad: float, kind: String, sfx: String) -> void:
	var an := Node3D.new()
	an.position = home
	add_child(an)
	toys.add_shadow(an, sh_x, sh_z, 0.05)
	var placed: Dictionary = ModelKit.place_animated(an, glb_file, Vector3.ZERO, target_h, 0.0)
	var ap: AnimationPlayer = placed.get("anim", null)
	var walk_c: String = ""
	var exc_c: String = ""
	if ap != null:
		ModelKit.configure_loops(ap, ["walk", "run", "idle", "dance", "jump", "yes"])
		walk_c = ModelKit.pick_anim(ap, ["Walk", "WalkSlow", "Idle"])
		exc_c = ModelKit.pick_anim(ap, ["Dance", "Jump", "Run", "Yes", "Walk"])
		if walk_c != "":
			ap.play(walk_c)
			ap.seek(fposmod(ang * 0.25, 0.8), true)
	else:
		toys.part(an, Vector3(0, 0.72, 0), Vector3(1.1, 0.8, 1.4), "d99b52", 1)
	animals.append({"node": an, "home": home, "angle": ang, "speed": spd, "radius": rad, "kind": kind, "sfx": sfx, "excited": 0.0, "legs": [], "tail": null, "anim": ap, "walk_clip": walk_c, "exc_clip": exc_c, "cur_anim": walk_c})


# 4 SECRET GOLDEN SUPER-STARS (1 hidden in each of the 4 Super-Districts!)
func _build_collectibles() -> void:
	for z in ZONES:
		var sp := Vector3(z.cx + 16, 1.6, z.cz + 12)
		if z.id == "downtown": sp = Vector3(26, 1.6, 26)
		elif z.id == "harbor": sp = Vector3(76, 1.6, -14)
		elif z.id == "valley": sp = Vector3(-12, 1.6, 82)
		elif z.id == "skyport": sp = Vector3(76, 1.6, 102)
		sp = game.district.safe(sp, 2.6)
		sp.y = get_ground_height(sp.x, sp.z) + 1.6
		var star := Node3D.new()
		star.position = sp
		add_child(star)
		toys.part(star, Vector3.ZERO, Vector3(1.6, 1.6, 0.55), "ffd440")
		var s2: MeshInstance3D = toys.part(star, Vector3.ZERO, Vector3(1.6, 1.6, 0.55), "ffd440")
		s2.rotation.z = PI / 4.0
		collectibles.append({"node": star, "pos": sp, "found": false, "zone": z.name})


# OPTIONAL EMERGENT MULTI-STEP CHAINS (concentrated cleanly across all 4 squares!)
func _build_emergent_chain() -> void:
	fallen_tree_pos = Vector3(0, 0, 70)
	fallen_tree_node = Node3D.new()
	fallen_tree_node.position = fallen_tree_pos
	add_child(fallen_tree_node)
	toys.part(fallen_tree_node, Vector3(0, 0.65, 0), Vector3(7.5, 1.2, 1.2), "7a4829", 2).rotation.z = PI / 2.0
	toys.part(fallen_tree_node, Vector3(3.2, 1.2, 0), Vector3(3.2, 2.6, 3.2), "2c8c53", 1)

	chain_car_node = Node3D.new()
	chain_car_node.position = fallen_tree_pos + Vector3(0, 0, 8.0)
	chain_car_node.visible = false
	add_child(chain_car_node)
	toys.truck(chain_car_node, "police_car", {"body": "a65cef", "trim": "ffcf44"})
	chain_stage = 0

	var chain_defs := [
		{"pos": Vector3(84, 0, 74),  "col_a": "2375ee", "col_b": "ffcf44", "kind": "luggage",  "vehicles": ["tow_truck", "mail_truck", "crane"]},
		{"pos": Vector3(106, 0, 108),"col_a": "a87c52", "col_b": "72e1ff", "kind": "crystal",  "vehicles": ["bulldozer", "excavator", "dump_truck"]},
		{"pos": Vector3(78, 0, 14),  "col_a": "f5d782", "col_b": "ffd440", "kind": "treasure", "vehicles": ["fire_truck", "excavator", "sar_helicopter"]},
		{"pos": Vector3(16, 0, 96),  "col_a": "f4c95d", "col_b": "ffffff", "kind": "hay",      "vehicles": ["bulldozer", "dump_truck", "tow_truck"]},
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


# DYNAMIC CITY-WIDE EVENTS (1 rotating joyous spectacle across the 4 Super-Districts!)
func _build_city_events() -> void:
	city_events = [
		{"id": "parade",   "title": "DOWNTOWN CONFETTI PARADE!", "icon": "🎈", "pos": Vector3(0, 0, -22),  "zone": "downtown", "col": "ff66b2"},
		{"id": "harbor",   "title": "BAY BRIDGE DOLPHIN SHOW!",  "icon": "🏖", "pos": Vector3(106, 0, 0),  "zone": "harbor",   "col": "45c4e0"},
		{"id": "roundup",  "title": "FARM ANIMAL ROUNDUP!",      "icon": "🚜", "pos": Vector3(18, 0, 90),  "zone": "valley",   "col": "9bdd43"},
		{"id": "crystals", "title": "QUARRY CRYSTAL PARTY!",     "icon": "⭐", "pos": Vector3(106, 0, 96), "zone": "skyport",  "col": "ffcf44"},
	]
	# Festive 3D Parade Float / Event Ring marker
	parade_float = Node3D.new()
	add_child(parade_float)
	toys.part(parade_float, Vector3(0, 0.72, 0), Vector3(2.8, 1.0, 4.4), "ff66b2")
	toys.part(parade_float, Vector3(0, 1.45, 0), Vector3(2.4, 0.55, 3.6), "ffcf44")
	toys.part(parade_float, Vector3(0, 2.45, 0), Vector3(1.6, 1.6, 0.5), "ffd440")
	toys.part(parade_float, Vector3(0, 2.45, 0), Vector3(1.6, 1.6, 0.5), "ffd440").rotation.z = PI * 0.25
	active_event_beacon = Node3D.new()
	add_child(active_event_beacon)
	toys.part(active_event_beacon, Vector3(0, 0.14, 0), Vector3(6.8, 0.12, 6.8), "ffcf44", 2)
	_activate_city_event(0)


func _activate_city_event(idx: int) -> void:
	active_event_idx = posmod(idx, city_events.size())
	event_timer = 42.0
	var ev: Dictionary = city_events[active_event_idx]
	var ep: Vector3 = ev.pos
	var ey: float = get_ground_height(ep.x, ep.z)
	if is_instance_valid(active_event_beacon):
		active_event_beacon.position = Vector3(ep.x, ey, ep.z)
	if is_instance_valid(parade_float):
		parade_float.position = Vector3(ep.x, ey, ep.z)


func get_active_event() -> Dictionary:
	if city_events.is_empty():
		return {}
	return city_events[active_event_idx]


func _setup_ambience() -> void:
	ambience_player = AudioStreamPlayer.new()
	ambience_player.volume_db = -32.0
	add_child(ambience_player)
	ambience_streams["harbor"] = _make_ambience_wav(0.18, 220.0, true)
	ambience_streams["valley"] = _make_ambience_wav(0.11, 540.0, false)
	ambience_streams["skyport"] = _make_ambience_wav(0.14, 320.0, true)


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

	if is_instance_valid(radar_dish) and cp.distance_squared_to(radar_dish.position) < CULL_SQ:
		radar_dish.rotation.y += dt * 1.8
	if is_instance_valid(lighthouse_beam) and cp.distance_squared_to(lighthouse_beam.position) < CULL_SQ:
		lighthouse_beam.rotation.y += dt * (3.2 if active_event_idx == 1 else 1.4)
	if is_instance_valid(ferris_wheel) and cp.distance_squared_to(ferris_wheel.position) < CULL_SQ:
		ferris_wheel.rotation.z += dt * 0.45
		for g in ferris_gondolas:
			if is_instance_valid(g):
				g.rotation.z = -ferris_wheel.rotation.z
	# Proximity Carnival Calliope Music by the Ferris Wheel! (full volume <=16m, fades in smoothly from 34m; only while driving!)
	if is_instance_valid(ferris_wheel):
		var in_drive: bool = (game == null or ((game.stage == "drive" or game.stage == "gp_race") and game.town.visible))
		var fw_dist: float = Vector2(cp.x - ferris_wheel.position.x, cp.z - ferris_wheel.position.z).length()
		carnival_strength = clampf(1.0 - (fw_dist - 16.0) / 18.0, 0.0, 1.0) if in_drive else 0.0
		MusicManager.set_carnival_proximity(carnival_strength, dt)
		var show_notes: bool = MusicManager.enabled and MusicManager.carnival_mix > 0.08
		for fn in ferris_notes:
			var nl: Label3D = fn["node"]
			if not is_instance_valid(nl):
				continue
			nl.visible = show_notes
			if show_notes:
				var p: float = fposmod(clock * 0.38 + float(fn["phase"]), 1.0)
				var base_p: Vector3 = fn["base"]
				var sway: float = sin(p * TAU * 1.5 + float(fn["phase"]) * 12.0) * 3.8
				nl.position = base_p + Vector3(sway, p * 9.5, cos(p * TAU) * 1.6)
				var alpha: float = sin(p * PI) * MusicManager.carnival_mix
				nl.modulate.a = clampf(alpha, 0.0, 1.0)
	if is_instance_valid(carousel) and cp.distance_squared_to(carousel.position) < CULL_SQ:
		carousel.rotation.y += dt * 0.9
		for ch in carousel_horses:
			if is_instance_valid(ch[0]):
				ch[0].position.y = 1.9 + sin(clock * 3.6 + float(ch[1])) * 0.42
	if is_instance_valid(farm_windmill) and cp.distance_squared_to(farm_windmill.position) < CULL_SQ:
		farm_windmill.rotation.z += dt * 1.5
	if is_instance_valid(cable_car) and cp.distance_squared_to(cable_car.position) < CULL_SQ:
		cable_car.position.x = -24.0 + sin(clock * 0.45) * 9.0
	if is_instance_valid(airplane) and cp.distance_squared_to(Vector3(90, 0, 90)) < CULL_SQ:
		var a := clock * 0.38
		var next_p := Vector3(90.0 + cos(a) * 32.0, 10.5 + sin(a * 2.0) * 2.5, 66.0 + sin(a) * 18.0)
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
		var boost: float = 1.6 if (float(dl[3]) > 0.0 or active_event_idx == 1) else 1.0
		var arc: float = sin(clock * (4.2 if boost > 1.0 else 2.5) + float(dl[2]))
		dl[0].position.y = maxf(-0.3, arc * 2.4 * boost)
		dl[0].rotation.x = -cos(clock * 2.5 + float(dl[2])) * 0.6
		dl[0].rotation.z = float(dl[3]) * TAU if float(dl[3]) > 0.0 else 0.0

	if is_instance_valid(campfire_smoke):
		campfire_smoke.emitting = cp.distance_squared_to(campfire_smoke.position) < 3025.0

	for an in animals:
		var ap = an.get("anim", null)
		if cp.distance_squared_to(an.home) >= CULL_SQ:
			if ap != null and is_instance_valid(ap) and ap.active:
				ap.active = false
			continue
		if ap != null and is_instance_valid(ap) and not ap.active:
			ap.active = true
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
		var gy_a: float = get_ground_height(target_p.x, target_p.z)
		if ap != null and is_instance_valid(ap):
			var hop: float = pow(absf(sin(clock * 6.5 + float(an.angle))), 0.75) * 0.95 if exc > 0.0 else 0.0
			an.node.position = Vector3(target_p.x, gy_a + hop, target_p.z)
			var want_c: String = str(an.get("exc_clip", "")) if exc > 0.0 else str(an.get("walk_clip", ""))
			if want_c != "" and want_c != str(an.get("cur_anim", "")):
				ap.play(want_c, 0.2)
				an["cur_anim"] = want_c
			ap.speed_scale = 1.45 if exc > 0.0 else 1.0
		else:
			var hop: float = pow(absf(sin(clock * 7.5 + float(an.angle))), 0.75) * 1.45 if exc > 0.0 else absf(sin(clock * 8.0 + float(an.angle))) * 0.16
			an.node.position = Vector3(target_p.x, gy_a + hop, target_p.z)

	# Interactive Stunt Jump Ramp Launch!
	ramp_launch_cd = maxf(0.0, ramp_launch_cd - dt)
	if not car.flight and car.jumping <= 0.0 and ramp_launch_cd <= 0.0:
		var spd_xz: float = Vector2(car.velocity.x, car.velocity.z).length()
		if spd_xz > 4.2:
			for rm in stunt_ramps:
				var p: Vector3 = rm.pos
				var d: Vector3 = rm.dir
				var rt: Vector3 = rm.right
				var rx: float = cp.x - p.x
				var rz: float = cp.z - p.z
				var along: float = rx * d.x + rz * d.z
				var side: float = absf(rx * rt.x + rz * rt.z)
				var rlen: float = float(rm.len)
				var fwd_dot: float = car.velocity.x * d.x + car.velocity.z * d.z
				if along >= rlen * 0.72 and along <= rlen * 1.08 and side <= float(rm.w) * 0.52 and fwd_dot > 3.6:
					car.jumping = 1.0
					car.pulse_squash(-4.4)
					ramp_launch_cd = 1.1
					car.sound("15_slide_whistle_up.wav")
					GameManager.haptic(26)
					if game and game.toybox:
						game.toybox.spawn_confetti_3d(cp + Vector3(0, 2.2, 0))
					break

	# Gently drift 3D Sky Clouds (hidden at Night)
	var show_clouds: bool = (game == null or game.weather != 3)
	for sc in sky_clouds:
		var cl: Node3D = sc["cloud"]
		var sh: MeshInstance3D = sc["shadow"]
		cl.visible = show_clouds
		sh.visible = show_clouds and (game == null or game.weather == 0 or game.weather == 4)
		if show_clouds:
			cl.position.x += dt * float(sc["speed"])
			if cl.position.x > 140.0:
				cl.position.x = -45.0
			sh.position.x = cl.position.x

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
	if is_instance_valid(active_event_beacon):
		active_event_beacon.visible = free_mode
		active_event_beacon.scale = Vector3.ONE * (1.0 + sin(clock * 4.5) * 0.08)
	if is_instance_valid(parade_float):
		parade_float.visible = free_mode and active_event_idx == 0
		if parade_float.visible:
			parade_float.rotation.y += dt * 1.4
	for ec in extra_chains:
		ec.stage_a.visible = free_mode and ec.stage == 0
		ec.stage_b.visible = free_mode and ec.stage == 1
		if ec.stage == 1 and cp.distance_squared_to(ec.pos_b) < CULL_SQ:
			ec.stage_b.rotation.y += dt * 2.2
	for c in collectibles:
		c.node.visible = free_mode and not c.found
	# The menus tick this for the live flyover: don't hand out stars while nobody is driving.
	if not free_mode or game.stage != "drive": return

	# Dynamic City-Wide Events tick & completion!
	if not city_events.is_empty():
		event_timer -= dt
		var cur_ev: Dictionary = city_events[active_event_idx]
		var ev_p: Vector3 = cur_ev.pos
		if Vector2(cp.x - ev_p.x, cp.z - ev_p.z).length() < 6.5:
			GameManager.total_stars += 1
			GameManager.save_profile()
			GameManager.haptic(35)
			if game and game.toybox:
				game.toybox.spawn_confetti_3d(Vector3(ev_p.x, get_ground_height(ev_p.x, ev_p.z) + 2.2, ev_p.z))
			car.sound("07_party_kazoo.wav")
			VoiceManager.named("Great work, {kid}!")
			banner_text = cur_ev.title
			banner_icon = cur_ev.icon
			banner_color = cur_ev.col
			banner_timer = 3.2
			_activate_city_event(active_event_idx + 1)
		elif event_timer <= 0.0:
			_activate_city_event(active_event_idx + 1)

	# Spin & collect 4 Golden Super-Stars!
	for c in collectibles:
		if c.found: continue
		if cp.distance_squared_to(c.pos) < CULL_SQ:
			c.node.rotation.y += dt * 2.6
			c.node.position.y = c.pos.y + sin(clock * 3.5) * 0.35
		if Vector2(cp.x - c.pos.x, cp.z - c.pos.z).length() < 4.0:
			c.found = true
			c.node.visible = false
			secrets_found += 1
			if not c.zone in GameManager.profile.secret_zones:
				GameManager.profile.secret_zones.append(c.zone)
			GameManager.total_stars += 1
			GameManager.save_profile()
			GameManager.haptic(35)
			if game and game.toybox: game.toybox.spawn_confetti_3d(c.pos + Vector3(0, 1.2, 0))
			car.sound("07_party_kazoo.wav" if secrets_found >= 4 else "20_trumpet_charge.wav")
			VoiceManager.named("Great work, {kid}!")

	# Emergent Multi-Step Rescue Chain (Fallen Tree -> Broken Car -> Bonus Star!)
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
	if auto_cycle and game != null and game.stage != "gp_race": # races use their own forecast sky
		time_of_day = fposmod(time_of_day + dt * 0.018, 1.0)
		var sun_h := sin(time_of_day * TAU)
		var day_t := clampf((sun_h + 0.3) / 1.3, 0.0, 1.0)
		game.light.light_energy = lerpf(0.05, 0.54, day_t)
		game.cam.environment.ambient_light_energy = lerpf(0.09, 0.26, day_t)
		game.cam.environment.tonemap_exposure = lerpf(0.74, 0.86, day_t)
		game.cam.environment.fog_light_energy = lerpf(0.45, 0.70, day_t)
		if sun_h < -0.15:
			game.light.light_color = Color("6e88cc")
			game.cam.environment.ambient_light_color = Color("22356b")
			game.cam.environment.background_color = Color("070d1c")
			game.cam.environment.fog_light_color = Color("0b1429")
			car.headlights.visible = true
			game.district.set_night(true)
		elif sun_h < 0.25:
			game.light.light_color = Color("ffc994")
			game.cam.environment.ambient_light_color = Color("d9a07c")
			game.cam.environment.background_color = Color("e08e6d")
			game.cam.environment.fog_light_color = Color("e6a47c")
			car.headlights.visible = false
			game.district.set_night(false)
		else:
			game.light.light_color = Color("fff2d6")
			game.cam.environment.ambient_light_color = Color("b8d5f0")
			game.cam.environment.background_color = Color("66b3eb")
			game.cam.environment.fog_light_color = Color("a8d1f0")
			car.headlights.visible = false
			game.district.set_night(false)


func restore_stars():
	if not GameManager.profile.has("secret_zones"): GameManager.profile.secret_zones = []
	secrets_found = 0
	for c in collectibles:
		c.found = c.zone in GameManager.profile.secret_zones
		c.node.visible = not c.found
		if c.found: secrets_found += 1
