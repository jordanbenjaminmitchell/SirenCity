extends Node3D

## Rigged 3D Toy-Town Walker
## Uses real skeletal CC0 GLB characters with AnimationPlayer blending
## (idle, walk, sprint, excited wave/jump), ground contact shadows,
## and automatic procedural fallback if a model asset is absent.

const ModelKit = preload("res://scripts/ModelKit.gd")
const CHAR_MODELS: Array = ["char_0.glb", "char_1.glb", "char_2.glb", "char_3.glb", "char_4.glb", "char_5.glb"]

var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var glb_holder: Node3D
var anim_player: AnimationPlayer
var cur_anim: String = ""
var use_glb: bool = false
var clip_idle: String = ""
var clip_walk: String = ""
var clip_sprint: String = ""
var clip_alert: String = ""

var alert_badge: Sprite3D
var pickup_ring: MeshInstance3D
var pickup_badge: Sprite3D
var sick_tint: MeshInstance3D
var yaw: float = 0.0
var is_pickup: bool = false

const SHIRT_COLS: Array = ["fc7945", "6a52c3", "04a2ae", "ffbd17", "ef527e", "2175dc"]
const SKIN_COL: String = "ffcca3"
const PANTS_COL: String = "223956"
const SHOE_COL: String = "fff7db"

static var _siren_tex: Texture2D
static var _star_tex: Texture2D
static var _heart_tex: Texture2D
static var _face_cache: Dictionary = {}

static func _get_emoji_tex(glyph: String) -> Texture2D:
	if not _face_cache.has(glyph):
		var path: String = "res://art/" + str(glyph.unicode_at(0)) + ".svg"
		_face_cache[glyph] = load(path) if ResourceLoader.exists(path) else null
	return _face_cache[glyph]

func setup(toys, w, pickup: bool = false) -> void:
	is_pickup = pickup
	var idx: int = int(w.shirt)
	var shirt: String = SHIRT_COLS[idx % SHIRT_COLS.size()]

	# Soft ground contact shadow
	toys.add_shadow(self, 1.15, 1.15)

	# Prefer real rigged CC0 character GLB with skeletal AnimationPlayer
	var char_file: String = CHAR_MODELS[idx % CHAR_MODELS.size()]
	var placed: Dictionary = ModelKit.place_animated(self, char_file, Vector3.ZERO, 1.72, 0.0)
	if not placed.is_empty():
		use_glb = true
		glb_holder = placed["holder"]
		anim_player = placed["anim"]
		if anim_player != null:
			ModelKit.configure_loops(anim_player, ["idle", "walk", "sprint", "jump", "emote-yes"])
			clip_idle = ModelKit.pick_anim(anim_player, ["idle", "static"])
			clip_walk = ModelKit.pick_anim(anim_player, ["walk", "sprint", "idle"])
			clip_sprint = ModelKit.pick_anim(anim_player, ["sprint", "walk"])
			clip_alert = ModelKit.pick_anim(anim_player, ["emote-yes", "jump", "idle"])
			if clip_idle != "":
				anim_player.play(clip_idle)
				anim_player.seek(fposmod(float(idx) * 0.37, 0.8), true)
				cur_anim = clip_idle
	else:
		# Procedural articulated fallback
		leg_l = Node3D.new()
		leg_l.position = Vector3(-0.14, 0.58, 0.0)
		add_child(leg_l)
		toys.part(leg_l, Vector3(0, -0.24, 0), Vector3(0.18, 0.44, 0.2), PANTS_COL, 2)
		toys.part(leg_l, Vector3(0, -0.5, 0.04), Vector3(0.22, 0.14, 0.3), SHOE_COL, 1)

		leg_r = Node3D.new()
		leg_r.position = Vector3(0.14, 0.58, 0.0)
		add_child(leg_r)
		toys.part(leg_r, Vector3(0, -0.24, 0), Vector3(0.18, 0.44, 0.2), PANTS_COL, 2)
		toys.part(leg_r, Vector3(0, -0.5, 0.04), Vector3(0.22, 0.14, 0.3), SHOE_COL, 1)

		torso = Node3D.new()
		torso.position = Vector3(0, 0.62, 0)
		add_child(torso)
		toys.part(torso, Vector3(0, 0.32, 0), Vector3(0.56, 0.62, 0.38), shirt, 1)

		arm_l = Node3D.new()
		arm_l.position = Vector3(-0.34, 0.52, 0.0)
		torso.add_child(arm_l)
		toys.part(arm_l, Vector3(0, -0.22, 0), Vector3(0.16, 0.42, 0.16), shirt, 2)
		toys.part(arm_l, Vector3(0, -0.45, 0), Vector3(0.18, 0.18, 0.18), SKIN_COL, 1)

		arm_r = Node3D.new()
		arm_r.position = Vector3(0.34, 0.52, 0.0)
		torso.add_child(arm_r)
		toys.part(arm_r, Vector3(0, -0.22, 0), Vector3(0.16, 0.42, 0.16), shirt, 2)
		toys.part(arm_r, Vector3(0, -0.45, 0), Vector3(0.18, 0.18, 0.18), SKIN_COL, 1)

		head = Node3D.new()
		head.position = Vector3(0, 0.78, 0)
		torso.add_child(head)
		toys.part(head, Vector3(0, 0.12, 0), Vector3(0.46, 0.46, 0.46), SKIN_COL, 1)
		var face_sp := Sprite3D.new()
		face_sp.texture = _get_emoji_tex(str(w.face))
		face_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		face_sp.pixel_size = 0.0085
		face_sp.position = Vector3(0, 0.16, 0)
		face_sp.render_priority = 2
		head.add_child(face_sp)

	# Siren alert bubble
	alert_badge = Sprite3D.new()
	if _siren_tex == null:
		_siren_tex = _get_emoji_tex("🚨")
	alert_badge.texture = _siren_tex
	alert_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert_badge.pixel_size = 0.008
	alert_badge.position = Vector3(0.45, 2.35, 0)
	alert_badge.visible = false
	alert_badge.render_priority = 4
	add_child(alert_badge)

	if pickup:
		pickup_ring = toys.part(self, Vector3(0, 0.09, 0), Vector3(1.85, 0.06, 1.85), "ffcf44", 2)
		var tint_parent: Node3D = self if use_glb else head
		var tint_pos: Vector3 = Vector3(0, 1.48, 0) if use_glb else Vector3(0, 0.15, 0)
		sick_tint = toys.part(tint_parent, tint_pos, Vector3(0.72, 0.72, 0.72), "6be04c", 1)
		sick_tint.visible = false
		pickup_badge = Sprite3D.new()
		if _star_tex == null:
			_star_tex = _get_emoji_tex("⭐")
		if _heart_tex == null:
			_heart_tex = _get_emoji_tex("❤")
		pickup_badge.texture = _star_tex
		pickup_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pickup_badge.pixel_size = 0.009
		pickup_badge.position = Vector3(0, 2.55, 0)
		pickup_badge.render_priority = 4
		add_child(pickup_badge)

## Hidden walkers stop animating altogether
func set_shown(on: bool) -> void:
	if visible == on and (anim_player == null or anim_player.active == on):
		return
	visible = on
	if anim_player != null:
		anim_player.active = on


func sync_walker(w, dt: float, clock: float, is_ambulance: bool = false, car_pos: Vector3 = Vector3.ZERO) -> void:
	var reaction: float = sin(PI * clampf(float(w.alert) / 1.3, 0.0, 1.0))
	var hop: float = reaction * 0.28 if use_glb else (absf(sin(float(w.phase))) * 0.18 * float(w.stride) + reaction * 0.34)
	position = Vector3(w.pos.x, hop, w.pos.z)

	var spd: Vector3 = w.speed
	if reaction > 0.1:
		var look: Vector3 = car_pos - w.pos
		if look.length_squared() > 0.04:
			yaw = lerp_angle(yaw, atan2(look.x, look.z), minf(1.0, dt * 10.0))
	elif spd.length_squared() > 0.08:
		yaw = lerp_angle(yaw, atan2(spd.x, spd.z), minf(1.0, dt * 9.0))
	rotation.y = yaw

	if use_glb:
		if anim_player != null:
			if w.pos.distance_squared_to(car_pos) > 3600.0:
				anim_player.speed_scale = 0.0
			else:
				var want: String = clip_idle
				var rate: float = 1.0
				var st: float = float(w.stride)
				if reaction > 0.08:
					want = clip_alert
					rate = 1.35
				elif st > 0.75:
					want = clip_sprint
					rate = 1.1
				elif st > 0.12:
					want = clip_walk
					rate = clampf(0.85 + st * 0.55, 0.85, 1.55)
				if want != "" and want != cur_anim:
					anim_player.play(want, 0.18)
					cur_anim = want
				anim_player.speed_scale = rate
	else:
		# Procedural fallback limb swing
		var swing: float = sin(float(w.phase)) * 0.65 * float(w.stride)
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
		arm_l.rotation.x = -swing * 0.85
		if reaction > 0.08:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -2.55 + sin(clock * 16.0) * 0.35, minf(1.0, dt * 14.0))
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.35, minf(1.0, dt * 12.0))
		else:
			arm_r.rotation.x = swing * 0.85
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, minf(1.0, dt * 10.0))
		torso.rotation.z = sin(float(w.phase)) * 0.08 * float(w.stride)
		head.rotation.z = -torso.rotation.z * 0.5

	alert_badge.visible = reaction > 0.08
	if alert_badge.visible:
		alert_badge.scale = Vector3.ONE * clampf(reaction, 0.2, 1.1)
		alert_badge.position.y = 2.15 + reaction * 0.35

	if is_pickup and is_instance_valid(pickup_badge):
		pickup_badge.texture = _heart_tex if is_ambulance else _star_tex
		pickup_badge.position.y = 2.45 + sin(clock * 4.5) * 0.16
		if is_instance_valid(sick_tint):
			sick_tint.visible = is_ambulance
		if is_instance_valid(pickup_ring):
			pickup_ring.scale = Vector3.ONE * (1.8 + sin(clock * 4.0) * 0.14)
			pickup_ring.scale.y = 0.06
