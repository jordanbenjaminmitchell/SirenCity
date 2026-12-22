extends SceneTree

## 4.3: sticker book, spoken town jobs, no-lose helpers, paint undo, back gesture and town speed.
## Run via: godot --headless --script tests/play.gd

func _initialize():
	go.call_deferred()

func go():
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	var g = current_scene
	var c = g.car
	var gm = g.gm
	await physics_frame

	# 1. Every sticker opens its own game, and has a picture and a spoken line
	var total: int = 0
	for page in g.BOOK:
		g.open_stickers(page[0])
		for id in g.book_ids(page[0]):
			total += 1
			var line: String = str(g.QuestKit.info(page[0], id)["say"])
			assert(g.art(g.sticker_icon(page[0], id)) != null, "No picture for %s %s" % [page[0], id])
			assert(ResourceLoader.exists("res://voice/" + line.md5_text() + ".mp3"), "No voice for %s %s" % [page[0], id])
			g.play_sticker(page[0], id)
			match page[0]:
				"moon": assert(g.moon_world.mission_type == id, "Sticker opened the wrong Moon game: " + id)
				"dino": assert(g.dino_world.mission_type == id, "Sticker opened the wrong Dino game: " + id)
				"bay": assert(g.harbor_world.mission_type == id, "Sticker opened the wrong Bay game: " + id)
				"train": assert(g.train_jobs.job == id and g.stage == "train", "Sticker opened the wrong train job: " + id)
				_: assert(c.vehicle_type == id and g.mode == 2 and g.stage == "drive", "Sticker opened the wrong vehicle: " + id)
			await process_frame
	assert(total == g.book_total() and total == 47, "Expected 47 stickers, found %d" % [total])
	for id in ["new", "page", "book"]:
		assert(ResourceLoader.exists("res://voice/" + str(g.QuestKit.info("stickers", id)["say"]).md5_text() + ".mp3"), "No voice for sticker line " + id)

	# 2. A sticker is earned once and survives a restart
	gm.profile.stickers.clear()
	assert(g.give_sticker("moon", "mice") and not g.give_sticker("moon", "mice") and not g.give_sticker("moon", "nonsense"), "Sticker rules broken")
	gm.read_save()
	assert(gm.has_sticker("moon", "mice") and gm.profile.stickers.size() == 1, "Sticker not saved")

	# 3. Missions finished before the book existed still count
	gm.completed_ids = [gm.all_scenarios[0]["id"]]
	gm.save_profile()
	gm.read_save()
	assert(gm.has_sticker("town", gm.all_scenarios[0]["vehicle_type"]), "Old missions gave no sticker")

	# 4. Stopping beside a town job finishes it without the button, and says it out loud first
	g.garage(2)
	g.pick("fire_truck")
	g.jobs_said.clear()
	g.drive_tick(1.6)
	assert(g.active and g.jobs_said.has("fire_truck"), "Town job not announced")
	c.position = g.target
	c.velocity = Vector3.ZERO
	var stars: int = gm.total_stars
	for i in 40:
		g.drive_tick(0.1)
	assert(gm.total_stars > stars, "Waiting beside a job did nothing")
	await process_frame

	# 5. The bay job helps itself too
	g.garage(4)
	g.pick("fire_boat")
	g.harbor_world.play_now("fire")
	c.position = g.harbor_world.mission_pos + Vector3(6, 0, 0)
	for i in 120:
		c.velocity = Vector3.ZERO
		g.harbor_world.tick(0.1, i * 0.1)
		if not g.harbor_world.mission_active:
			break
	assert(not g.harbor_world.mission_active, "Waiting beside the barge fire did nothing")

	# 6. The train parks itself at the right station and finishes the job if nobody taps
	g.start_train_mode()
	g.train_throttle = 1.8
	stars = gm.total_stars
	var parked: bool = false
	for i in 1200:
		g._process(0.05)
		parked = parked or (g.train_jobs.at_station() and absf(g.train_speed) < 0.3)
		if gm.total_stars > stars:
			break
	assert(parked and gm.total_stars > stars, "Train did not stop and load by itself")

	# 7. Surprise paint changes the truck and Undo brings it back
	g.garage(3)
	g.pick("fire_truck")
	var before: Dictionary = g.draft.duplicate(true)
	g.surprise_paint()
	assert(g.draft != before and g.draft.parts.size() > 4, "Surprise paint did nothing")
	g.fill_all_vehicle()
	g.undo_paint()
	g.undo_paint()
	assert(g.draft == before, "Undo did not restore the paint")
	g.undo_paint()

	# 8. Android's back swipe never ends a drive, and steps out of menus
	assert(not quit_on_go_back, "Back gesture still quits the game")
	g.garage(2)
	g.pick("fire_truck")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(g.stage == "drive", "Back swipe interrupted a drive")
	g.settings()
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(g.stage == "garage", "Back swipe did not leave settings")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(g.stage == "title", "Back swipe did not reach the title")

	# 9. Fast building lookups match a full check, and hidden worlds stop animating
	for i in 4000:
		var p := Vector3(randf_range(-46, 134), 0, randf_range(-46, 134))
		var pad: float = randf_range(0.3, 3.9)
		var want: bool = p.x > -42.5 and p.x < 130.5 and p.z > -42.5 and p.z < 130.5
		for r in g.district.blocks:
			if r.grow(pad).has_point(Vector2(p.x, p.z)):
				want = false
		assert(g.district.valid(p, pad) == want, "Building lookup differs at %s" % [p])
	g.garage(7)
	g.pick("moon_rover")
	assert(g.town_anims.filter(func(ap): return is_instance_valid(ap) and ap.active).is_empty(), "Townsfolk animate while the town is hidden")
	g.garage(2)
	g.pick("fire_truck")
	g.drive_tick(0.02)
	assert(g.walker_rigs.filter(func(r): return r.visible and r.anim_player.active).size() > 0, "Townsfolk stayed frozen")

	print("All 9 play checks PASSED")
	g.clear()
	await create_timer(0.3).timeout
	quit()
