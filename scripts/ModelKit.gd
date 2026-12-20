extends RefCounted

## Lightweight loader & auto-fitter for bundled CC0 3D GLB models.
## Caches PackedScenes, measures exact mesh AABB, centers XZ, snaps minY to 0.0,
## and scales cleanly into each building/prop/vehicle collider footprint.

static var _cache: Dictionary = {}

static func _get_scene(file_name: String) -> PackedScene:
	var path: String = "res://models/" + file_name
	if not _cache.has(path):
		if ResourceLoader.exists(path):
			_cache[path] = load(path)
		else:
			_cache[path] = null
	return _cache[path]

static func _measure_aabb(root: Node) -> AABB:
	var out := AABB()
	var has_box: bool = false
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0]
		var xf: Transform3D = item[1]
		if cur is Node3D:
			xf = xf * (cur as Node3D).transform
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur
			if mi.mesh != null:
				var b: AABB = xf * mi.mesh.get_aabb()
				if not has_box:
					out = b
					has_box = true
				else:
					out = out.merge(b)
		for ch in cur.get_children():
			stack.append([ch, xf])
	return out

static func place(parent: Node3D, file_name: String, pos: Vector3, target_size: Vector3, rot_y: float = 0.0, uniform_y: bool = true) -> Node3D:
	var packed: PackedScene = _get_scene(file_name)
	if packed == null:
		return null
	var inst_raw: Node = packed.instantiate()
	if not (inst_raw is Node3D):
		if inst_raw != null:
			inst_raw.free()
		return null
	var inst: Node3D = inst_raw
	var box: AABB = _measure_aabb(inst)
	var holder := Node3D.new()
	holder.set_meta("glb_model", true)
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	holder.add_child(inst)
	if box.size.x > 0.001 and box.size.y > 0.001 and box.size.z > 0.001:
		var sx: float = target_size.x / box.size.x
		var sz: float = target_size.z / box.size.z
		var sy: float = minf(sx, sz) if uniform_y else (target_size.y / box.size.y)
		if target_size.y > 0.0:
			sy = minf(sy, target_size.y / box.size.y)
		var sc := Vector3(sx, sy, sz)
		inst.scale = sc
		var center: Vector3 = box.position + box.size * 0.5
		inst.position = Vector3(-center.x * sc.x, -box.position.y * sc.y, -center.z * sc.z)
	return holder
