extends SceneTree

## Plays every Moon, Dino, Siren Bay and train mini-game to the end, plus the 4.2 helpers.
## Run via: godot --headless --script tests/minigames.gd

var g
var c

func _initialize():
	go.call_deferred()

func reachable(p: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.3
	sh.height = 1.6
	q.shape = sh
	q.collision_mask = 1 | 8 | 16
	for r in [0.0, radius * 0.4, radius * 0.8]:
		for a in 12:
			var at: Vector3 = p + Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 12.0) * r
			q.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 1.0, at.z))
			if g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() and c.clamp_to_world(Vector3(at.x, 0, at.z)).distance_to(Vector3(at.x, 0, at.z)) < 0.01:
				return true
	return false

# Filling a sticker page is worth 5 extra stars, once
var pages: Dictionary = {}
func page_bonus(name: String) -> int:
	if pages.has(name) or g.gm.sticker_count(name) < g.book_ids(name).size():
		return 0
	pages[name] = true
	return 5

func play(world, name: String, id: String, rescues: String) -> void:
	assert(world.mission_type == id and world.mission_active, "%s %s did not start" % [name, id])
	var line: String = str(world.QuestKit.info(name, id)["say"])
	assert(ResourceLoader.exists("res://voice/" + line.md5_text() + ".mp3"), "No spoken intro for %s %s" % [name, id])
	var stars: int = g.gm.total_stars
	var steps: int = 0
	var pressed: bool = false
	while world.mission_active and steps < 400:
		steps += 1
		assert(reachable(world.mission_pos, 6.5 if name != "bay" else 9.0), "%s %s target out of reach: %s" % [name, id, world.mission_pos])
		# Glide there like a real drive, so followers have a trail
		c.position = c.position.move_toward(Vector3(world.mission_pos.x, 0, world.mission_pos.z), 3.0)
		if c.position.distance_to(Vector3(world.mission_pos.x, 0, world.mission_pos.z)) < 1.0 and steps % 5 == 0:
			g.on_unified_action()
			pressed = true
		var about: Array = world.mission_info()
		assert(int(about[1]) <= int(about[2]) or int(about[2]) == 0, "Picture count overflow in %s %s" % [name, id])
		world.tick(0.1, steps * 0.1)
	assert(not world.mission_active, "%s %s never finished" % [name, id])
	assert(g.gm.has_sticker(name, id), "%s %s gave no sticker" % [name, id])
	assert(g.gm.total_stars == stars + 1 + page_bonus(name), "%s %s gave %d stars" % [name, id, g.gm.total_stars - stars])

func go():
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	g = current_scene
	c = g.car
	await physics_frame
	await physics_frame
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/minigames.json"))

	# 1-3. All 24 world mini-games
	var played: int = 0
	for spec in [[7, "moon_rover", g.moon_world, "moon"], [8, "safari_jeep", g.dino_world, "dino"]]:
		g.garage(spec[0])
		g.pick(spec[1])
		for i in 8:
			var id: String = spec[2].mission_type
			play(spec[2], spec[3], id, "")
			played += 1
			spec[2]._spawn_next_mission()
	assert(g.moon_world.rocket_ship != null and g.dino_world.skeleton[3].visible, "Rocket or skeleton missing")
	g.garage(4)
	g.pick("fire_boat")
	for id in data["bay"]:
		g.harbor_world.mission_index = ["fire", "cleanup", "ring", "treasure", "tow", "dolphins", "mail", "slalom"].find(id) - 1
		g.harbor_world._spawn_mission_for_boat("fire_boat", false)
		play(g.harbor_world, "bay", id, "")
		played += 1
	assert(played == 24, "Expected 24 mini-games, played %d" % [played])

	# 4. Waiting next to a sleepy dino is enough, no honk needed
	g.garage(8)
	g.pick("safari_jeep")
	while g.dino_world.mission_type != "wake":
		g.dino_world._spawn_next_mission()
	c.position = g.dino_world.mission_pos
	for i in 30:
		g.dino_world.tick(0.1, i * 0.1)
	assert(g.dino_world.mission_info()[1] == 1, "Waiting nearby should wake the dino")

	# 5. Train jobs, driven with the real throttle
	g.start_train_mode()
	var jobs = g.train_jobs
	for id in ["passengers", "cargo", "stars", "ducks"]:
		jobs.start(id)
		assert(ResourceLoader.exists("res://voice/" + str(jobs.info()["say"]).md5_text() + ".mp3"), "No spoken intro for train " + id)
		var before: int = g.gm.total_stars
		var closest: float = INF
		g.train_throttle = 1.8
		for i in 900:
			g._process(0.05)
			if jobs.next_t > 0.0:
				break
			if id == "ducks":
				for d in jobs.things:
					if jobs.hop_t <= 0.0 and jobs.next_t <= 0.0:
						closest = minf(closest, maxf(g.train_x + jobs.FRONT - d["x"], d["x"] - g.train_x - jobs.BACK))
				continue # Nobody taps: the train waits, then helps by itself
			if jobs.button()[2]:
				g.train_pickup_station()
			if jobs.next_t > 0.0:
				break
		assert(g.gm.total_stars == before + 1 + page_bonus("train"), "Train job %s did not finish" % [id])
		if id == "ducks":
			assert(closest > 0.8, "Train reached the ducklings: %.2f" % [closest])
			g.train_throttle = 0.0

	# 6. Stuck helper: pushing straight into a building hops the truck clear, but not at the seaside
	g.garage(2)
	g.pick("fire_truck")
	c.position = Vector3(6.0, 0, 11.0)
	c.rotation.y = PI / 2.0
	var from: Vector3 = c.position
	var hopped: bool = false
	Input.action_press("ui_right")
	for i in 260:
		await physics_frame
		hopped = hopped or c.hop_t > 0.0
	Input.action_release("ui_right")
	assert(hopped, "Stuck truck never hopped free")
	assert(g.district.valid(c.position, 0.8), "Hop landed inside something: %s" % [c.position])
	c.position = Vector3(92, 0, -15)
	c.velocity = Vector3.ZERO
	hopped = false
	Input.action_press("ui_right")
	for i in 240:
		await physics_frame
		hopped = hopped or c.hop_t > 0.0
	Input.action_release("ui_right")
	assert(not hopped and c.position.x < 96.0, "Truck hopped into the ocean")

	# 7. Moving progress between devices
	var gm = g.gm
	gm.choose("Ezra")
	gm.total_stars = 88
	gm.save_look("fire_truck", {"fill": "ff424b", "parts": {}})
	gm.choose("Liam")
	gm.total_stars = 12
	var code: String = gm.export_code()
	assert(gm.read_code("Here you go!\n" + code + "\nSent from my phone").size() > 0, "Code not found inside a message")
	assert(gm.read_code(code.left(60) + "\n" + code.substr(60)).size() > 0, "Code broken by a line wrap")
	assert(gm.read_code(code.left(code.length() - 5)).is_empty() and gm.read_code("hello").is_empty() and gm.read_code("").is_empty(), "Broken code accepted")
	gm.total_stars = 3
	gm.save_profile()
	gm.choose("Ezra")
	gm.total_stars = 1
	gm.save_profile()
	var bundle: Dictionary = gm.read_code(code)
	assert(gm.code_stars(bundle, "Ezra") == 88 and gm.code_stars(bundle, "Liam") == 12, "Preview shows the wrong stars")
	assert(gm.import_bundle(bundle) and gm.total_stars == 88 and gm.item("fire_truck").looks.size() >= 1, "Import lost progress")
	gm.choose("Liam")
	assert(gm.total_stars == 12, "Second player not imported")
	gm.choose("Ezra")
	assert(gm.undo_import() and gm.total_stars == 1 and not gm.can_undo_import(), "Undo did not restore")
	# A nonsense save must not crash the game
	gm.import_bundle({"players": {"Ezra": {"stars": "lots", "items": {"fire_truck": 7, "crane": {"looks": "x", "topper": 9999}}, "done": 4, "custom_trucks": [1, 2, 3], "secret_zones": null}}})
	assert(gm.total_stars == 0 and gm.item("crane").topper < gm.toppers.size(), "Bad save data got through")
	g.garage(2)
	g.pick("crane")

	# 8. Deleting a photo asks first
	var dir: String = "user://photos/" + str(gm.slot)
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 2:
		Image.create(8, 8, false, Image.FORMAT_RGB8).save_png(dir + "/%d_test.png" % [i])
	g.open_album(0)
	g.delete_photo()
	g.open_album(0)
	assert(g.album_photos.size() == 2, "Photo deleted without asking")
	g.open_album(0, true)
	g.delete_photo()
	assert(g.album_photos.size() == 1 and g.stage == "album", "Photo not deleted")
	g.open_album(0, true)
	g.delete_photo()
	assert(g.album_photos.is_empty(), "Last photo not deleted")

	print("All 28 mini-games and 4.2 helpers PASSED")
	g.clear()
	await create_timer(0.3).timeout
	quit()
