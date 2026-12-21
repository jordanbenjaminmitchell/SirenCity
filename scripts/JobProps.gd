extends Node3D

## Live 3D Rescue Props for both Free Drive quick events and Mission Arrival stages.
## Renders vehicle-specific 3D flames/water, mailboxes/parcels, medical stretchers,
## police cones/stars, cargo crates, and boulder rubble reacting smoothly to progress 0..1.

var toys = preload("res://scripts/Toys.gd").new()
var flames: Array = []
var drops: Array = []
var boxes: Array = []
var mailbox_group: Node3D
var mail_parcel: Node3D
var medical_group: Node3D
var med_heart: Node3D
var police_group: Node3D
var police_star: Node3D
var rubble_group: Node3D
var rubble_rocks: Array = []

var fire: bool = false
var lifting: bool = false
var active_kind: String = ""

func _ready() -> void:
	# 1. Fire & Water Stream
	for i in 7:
		var n: MeshInstance3D = toys.part(self, Vector3(cos(i * 2.4) * 0.85, 1.0, sin(i * 2.4) * 0.6), Vector3.ONE, "ff6227" if i % 2 == 0 else "ffc243", 1)
		flames.append(n)
	for i in 13:
		drops.append(toys.part(self, Vector3.ZERO, Vector3.ONE * 0.34, "46cfff", 1))

	# 2. Cargo Crates (Crane / Tow / Helicopters)
	for i in 3:
		var box := Node3D.new()
		add_child(box)
		boxes.append(box)
		toys.part(box, Vector3.ZERO, Vector3(1.18, 1.0, 1.0), "b76b32")
		for j in [-1, 1]:
			toys.part(box, Vector3(j * 0.39, 0, 0), Vector3(0.13, 1.04, 1.05), "ffce78")

	# 3. Classic Blue Postal Mailbox + Flying Parcel (Mail Truck)
	mailbox_group = Node3D.new()
	add_child(mailbox_group)
	toys.part(mailbox_group, Vector3(0, 0.75, 0), Vector3(0.24, 1.5, 0.24), "7a4829", 2)
	toys.part(mailbox_group, Vector3(0, 1.68, 0), Vector3(0.95, 0.72, 1.25), "1d4ed8")
	toys.part(mailbox_group, Vector3(0, 2.02, 0), Vector3(0.95, 0.38, 1.25), "1d4ed8", 2).rotation.x = PI * 0.5
	toys.part(mailbox_group, Vector3(0.52, 1.78, 0.15), Vector3(0.08, 0.55, 0.14), "ff424b") # Little red flag!
	mail_parcel = Node3D.new()
	mailbox_group.add_child(mail_parcel)
	toys.part(mail_parcel, Vector3.ZERO, Vector3(0.76, 0.56, 0.76), "d99b52")
	toys.part(mail_parcel, Vector3(0, 0.30, 0), Vector3(0.78, 0.08, 0.18), "ff424b")

	# 4. Medical Rescue Stretcher + Floating Cross Badge (Ambulance / Medevac)
	medical_group = Node3D.new()
	add_child(medical_group)
	toys.part(medical_group, Vector3(0, 0.48, 0), Vector3(1.25, 0.24, 2.15), "fff7db")
	toys.part(medical_group, Vector3(0, 0.66, 0), Vector3(1.02, 0.16, 1.72), "ff424b")
	for sx in [-0.52, 0.52]:
		for sz in [-0.85, 0.85]:
			toys.part(medical_group, Vector3(sx, 0.22, sz), Vector3(0.14, 0.44, 0.14), "94a3b8", 2)
	med_heart = Node3D.new()
	med_heart.position = Vector3(0, 1.65, 0)
	medical_group.add_child(med_heart)
	toys.part(med_heart, Vector3.ZERO, Vector3(0.92, 0.28, 0.28), "ff424b")
	toys.part(med_heart, Vector3.ZERO, Vector3(0.28, 0.92, 0.28), "ff424b")

	# 5. Police Safety Cones + Spinning Gold Star (Police Car / Police Chopper)
	police_group = Node3D.new()
	add_child(police_group)
	for ci in 4:
		var ang: float = float(ci) * TAU * 0.25 + 0.4
		var cp := Vector3(cos(ang) * 1.45, 0.0, sin(ang) * 1.45)
		toys.part(police_group, cp + Vector3(0, 0.48, 0), Vector3(0.55, 0.95, 0.55), "ff7b25", 2)
		toys.part(police_group, cp + Vector3(0, 0.55, 0), Vector3(0.48, 0.22, 0.48), "fff7db", 2)
	police_star = Node3D.new()
	police_star.position = Vector3(0, 1.65, 0)
	police_group.add_child(police_star)
	toys.part(police_star, Vector3.ZERO, Vector3(1.15, 1.15, 0.36), "ffd440")
	toys.part(police_star, Vector3.ZERO, Vector3(1.15, 1.15, 0.36), "ffd440").rotation.z = PI * 0.25

	# 6. Boulder & Dirt Rubble Pile (Bulldozer / Excavator / Dump Truck)
	rubble_group = Node3D.new()
	add_child(rubble_group)
	for ri in 6:
		var ang: float = float(ri) * 1.05
		var rad: float = 0.45 + float(ri % 3) * 0.55
		var rk: MeshInstance3D = toys.part(rubble_group, Vector3(cos(ang) * rad, 0.55 + float(ri % 2) * 0.32, sin(ang) * rad), Vector3(1.1, 0.85, 1.05), "a87c52" if ri % 2 == 0 else "8d6240", 1)
		rubble_rocks.append(rk)

	_hide_all()

func _hide_all() -> void:
	for n in flames:
		n.visible = false
	for d in drops:
		d.visible = false
	for b in boxes:
		b.visible = false
	if is_instance_valid(mailbox_group):
		mailbox_group.visible = false
	if is_instance_valid(medical_group):
		medical_group.visible = false
	if is_instance_valid(police_group):
		police_group.visible = false
	if is_instance_valid(rubble_group):
		rubble_group.visible = false

func _kind_for(t: String) -> String:
	if t in ["fire_truck", "fire_helicopter"]:
		return "fire"
	if t == "mail_truck":
		return "mail"
	if t in ["ambulance", "medevac_helicopter"]:
		return "medical"
	if t in ["police_car", "police_helicopter"]:
		return "police"
	if t in ["bulldozer", "excavator", "dump_truck"]:
		return "rubble"
	return "lift"

func _apply_props(t: String, center: Vector3, vehicle: Vector3, clock: float, p: float) -> void:
	position = center
	_hide_all()
	active_kind = _kind_for(t)
	fire = (active_kind == "fire")
	lifting = (active_kind == "lift" or active_kind == "rubble")
	match active_kind:
		"fire":
			for i in flames.size():
				var n: MeshInstance3D = flames[i]
				n.visible = p < 0.98
				var h: float = 1.6 + 0.9 * sin(clock * 6.0 + float(i)) + 0.45 * sin(float(i))
				n.scale = Vector3(0.96, h, 1.0) * maxf(0.01, 1.0 - p)
				n.position.y = n.scale.y * 0.49
			for i in drops.size():
				var q: float = fposmod(clock * 1.45 - float(i) * 0.075, 1.0) if p > 0.02 else -1.0
				drops[i].visible = q > 0.0 and q < 1.0
				if drops[i].visible:
					drops[i].position = (vehicle - center + Vector3.UP * 2.2).lerp(Vector3.ZERO, q) + Vector3(0.22 * sin(float(i)), sin(PI * q) * 2.8, 0.0)
		"mail":
			mailbox_group.visible = true
			var arc_q: float = fposmod(p * 3.0, 1.0) if p > 0.01 and p < 0.99 else (1.0 if p >= 0.99 else 0.0)
			mail_parcel.visible = p > 0.01
			mail_parcel.position = (vehicle - center + Vector3(0, 1.4, 0)).lerp(Vector3(0, 1.75, 0), arc_q) + Vector3(0, sin(PI * arc_q) * 2.2, 0)
			mail_parcel.rotation.y = clock * 3.0
		"medical":
			medical_group.visible = true
			med_heart.rotation.y = clock * 2.4
			med_heart.position.y = 1.55 + p * 1.15 + sin(clock * 4.0) * 0.14
			med_heart.scale = Vector3.ONE * (0.85 + p * 0.45)
		"police":
			police_group.visible = true
			police_star.rotation.y = clock * 2.8
			police_star.position.y = 1.55 + sin(clock * 4.5) * 0.18 + p * 0.65
			police_star.scale = Vector3.ONE * (0.9 + p * 0.35)
		"rubble":
			rubble_group.visible = true
			for ri in rubble_rocks.size():
				var rk: MeshInstance3D = rubble_rocks[ri]
				var ang: float = float(ri) * 1.05
				var rad: float = 0.45 + float(ri % 3) * 0.55 + p * 2.4
				rk.position = Vector3(cos(ang) * rad, maxf(0.18, (0.55 + float(ri % 2) * 0.32) * (1.0 - p * 0.65)), sin(ang) * rad)
				rk.scale = Vector3(1.1, 0.85, 1.05) * maxf(0.12, 1.0 - p * 0.82)
		_:
			for i in boxes.size():
				var b: Node3D = boxes[i]
				b.visible = true
				b.position = Vector3((i - 1) * 1.21, 0.55 + (4.0 * p if (t.contains("crane") or t.ends_with("helicopter")) else 2.0 * sin(p * PI)), 0.0)
				b.scale = Vector3.ONE * maxf(0.15, 1.0 - p * 0.45)

func refresh(t, center, vehicle, clock, fx, active) -> void:
	fire = t in ["fire_helicopter", "fire_truck"]
	lifting = t in ["crane", "skycrane_helicopter", "dump_truck", "excavator"]
	visible = (active or fx > 0) and (fire or lifting)
	if not visible:
		return
	var p: float = 1.0 - fx / 1.65 if fx > 0 else 0.0
	_apply_props(t, center, vehicle, clock, p)

func refresh_mission(t: String, center: Vector3, vehicle: Vector3, clock: float, progress_val: float) -> void:
	visible = true
	_apply_props(t, center, vehicle, clock, clampf(progress_val, 0.0, 1.0))
