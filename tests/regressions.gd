extends SceneTree

## Regressions fixed in 4.1.1
## Run via: godot --headless --script tests/regressions.gd

func _initialize():
	go.call_deferred()

func press(g, at: Vector2) -> void:
	for b in g.ui.get_children():
		if b is Button and b.position == at and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
	assert(false, "No button at %s on %s" % [at, g.stage])

func go():
	var gm = root.get_node("GameManager")

	# 1. Stars and finished missions survive a restart, and stay with their own player
	gm.total_stars = 37
	gm.completed_ids = [1.0, 2.0]
	gm.save_profile()
	gm.total_stars = 0
	gm.completed_ids = []
	gm.load_profile()
	assert(gm.total_stars == 37 and gm.completed_ids.size() == 2, "Progress lost on restart: %d" % [gm.total_stars])
	gm.choose("Liam")
	assert(gm.total_stars == 0 and gm.completed_ids.is_empty(), "Ezra's stars leaked into Liam's save")
	gm.choose("Ezra")
	assert(gm.total_stars == 37, "Ezra's stars lost after switching players")

	# 2. A damaged save falls back to the backup copy
	gm.save_profile()
	var f = FileAccess.open("user://save_ezra.json", FileAccess.WRITE)
	f.store_string("{\"stars\":3")
	f.close()
	gm.read_save()
	assert(gm.total_stars == 37, "Damaged save did not recover from backup")

	# 3. Upgrades are not counted twice after a reload
	gm.record_gp_upgrade(3)
	gm.read_save()
	gm.record_gp_upgrade(3)
	assert(gm.get_discovered_upgrades().size() == 1, "Upgrade counted twice after reload")

	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	var g = current_scene
	var c = g.car
	await physics_frame

	# 4. The four newest vehicles work in Free Drive
	for t in ["custom_truck", "safari_jeep", "moon_rover", "space_shuttle"]:
		g.garage(2)
		g.pick(t)
		assert(g.EVENTS.has(t), "%s has no Free Drive job" % [t])
		g.toybox.trigger_equipment()
		assert(g.toybox.mail_anim_t > 0.5, "%s action button does nothing" % [t])
		g.drive_tick(1.6)
		c.position = g.target
		g.update_unified_action_button(true)
		assert(g.is_job_ready() and not g.event_button.is_queued_for_deletion(), "%s job button missing" % [t])
		g.do_event()
		await process_frame

	# 5. Builder "Drive!" leaves the garage behind, even straight after a Moon trip
	g.garage(7)
	g.pick("moon_rover")
	g.open_truck_builder(0)
	press(g, Vector2(26, 574))
	assert(g.stage == "drive" and c.vehicle_type == "custom_truck", "Builder Drive! did not start")
	assert(not is_instance_valid(g.shop_bay) or g.shop_bay.is_queued_for_deletion(), "Garage left standing in town")
	assert(c.terrain_provider == g.zones, "Town drive is using Moon terrain")

	# 6. Passing the phone keeps the same world and loads the next kid's found stars
	gm.turn_taking = true
	for m in [[7, "moon_rover", g.moon_world], [8, "safari_jeep", g.dino_world], [4, "fire_boat", g.harbor_world]]:
		g.garage(m[0])
		g.pick(m[1])
		g.open_turn_handoff(true)
		assert(gm.profile.has("secret_zones"), "New player has no secret star list")
		press(g, Vector2(330, 545))
		assert(g.stage == "drive" and m[2].visible and not g.town.visible, "Handoff dropped mode %d into the wrong world" % [m[0]])
	gm.turn_taking = false

	# 7. Effects show, and boats animate, outside the town
	g.garage(4)
	g.pick("fire_boat")
	assert(g.toybox.confetti_particles.is_visible_in_tree() and g.toybox.puff_pool[0].get_parent().is_visible_in_tree(), "Effects hidden in Siren Bay")
	g.harbor_world.spray_hold_t = 0.5
	g.drive_tick(0.02)
	assert(c.anim_state.get("spray", false), "Fireboat cannon animation overwritten")

	# 8. The Moon keeps its black sky
	g.garage(7)
	g.pick("moon_rover")
	g.set_weather(1)
	assert(g.cam.environment.background_color == Color("070c22"), "Weather changed the Moon sky")

	# 9. No stars for sitting in a menu
	g.garage(2)
	g.pick("fire_truck")
	c.position = g.zones.get_active_event().pos
	g.garage(2)
	var before: int = gm.total_stars
	g._process(0.02)
	assert(gm.total_stars == before, "Star awarded in the garage menu")

	# 10. The rescue close-up shows the scene, with the truck out in the open
	var hidden: int = 0
	for sc in gm.all_scenarios:
		g.garage(int(sc.mode == "construction"))
		g.start_chosen_mission(int(sc.id))
		c.position = g.target
		g._process(0.01)
		for spot in [g.target, c.position]:
			var ray := PhysicsRayQueryParameters3D.create(g.cam.position, Vector3(spot.x, 1.0, spot.z), 1)
			if not g.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				hidden += 1
		assert(g.district.valid(c.position, 0.8), "Mission %d parks inside a building" % [int(sc.id)])
		await process_frame
	assert(hidden == 0, "%d rescue scenes hidden behind buildings" % [hidden])
	g.garage(0)
	assert(g.cam.rotation.y == 0.0, "Camera still turned after a rescue")

	# 11. Button words fit their buttons
	for words in ["Rescue Chopper", "Balloon on the Clocktower"]:
		var px: int = g.fit_size(words, 108, 22, 8)
		assert(ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 108, "Text overflows: " + words)

	# 12. Grand Prix: crossing the start line is not a lap, and finishing order sticks
	g.start_gp_race("police_car", 0)
	var gp = g.gp
	assert(g.train.collision_layer == 0, "Parked train blocks the circuit")
	for i in 32:
		gp.tick(0.1, i * 0.1)
	c.position = gp.waypoints[0] + (gp.waypoints[1] - gp.waypoints[0]).normalized()
	gp.tick(0.02, 4.0)
	assert(gp.player_lap == 1, "Start line counted as a lap")
	for lap in 2:
		for i in range(1, gp.waypoints.size() + 1):
			c.position = gp.waypoints[i % gp.waypoints.size()] + (Vector3(1.0, 0, 0) if i == gp.waypoints.size() else Vector3.ZERO)
			gp.tick(0.02, 4.0)
			for ai in gp.rivals:
				ai.position = gp.waypoints[1]
				ai.seg_idx = 0
				ai.lap = 1
	assert(gp.state == "finished" and gp.player_rank == 1, "Winner shown in place %d (%s)" % [gp.player_rank, gp.state])
	g.garage(2)
	assert(g.train.collision_layer == 4 and g.train.visible, "Train not restored after racing")

	print("All 12 regression groups PASSED")
	g.clear()
	await create_timer(0.3).timeout
	quit()
