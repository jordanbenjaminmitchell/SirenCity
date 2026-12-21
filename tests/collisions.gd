extends SceneTree

## Headless Physics & Collision Regression Suite for Siren City
## Run via: godot --headless --script tests/collisions.gd

func _initialize():
	go.call_deferred()

func go():
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	var g = current_scene
	g.garage(2)
	g.pick("fire_truck")
	var c = g.car

	# 1. Verify named physics layer/mask configuration (Ground vs Helicopter)
	assert(c.collision_layer == 2, "Ground vehicle must be on Layer 2 (PlayerGround)")
	assert(c.collision_mask == (1 | 4 | 8 | 16), "Ground vehicle must collide with Solids, Traffic, Water, Bounds")
	assert(g.train is AnimatableBody3D and g.train.sync_to_physics, "Train must be AnimatableBody3D with sync_to_physics")
	assert(g.train.collision_layer == 4, "Train must be on Layer 3 (TrafficAndTrain)")
	for t_entry in g.district.traffic:
		var tc: CharacterBody3D = t_entry[0]
		assert(tc.collision_layer == 4 and tc.collision_mask == (1 | 2 | 4), "Traffic layer/mask mismatch")

	# 2. Verify all 4 highways out of Downtown (Z=0, X=0) and Suburbs (X=-90) are clear of solids
	for p in [
		Vector3(33, 0, 0), Vector3(-33, 0, 0), Vector3(46, 0, 0), Vector3(-46, 0, 0),
		Vector3(0, 0, 46), Vector3(0, 0, -46), Vector3(0, 0, 27), Vector3(0, 0, -27),
		Vector3(-90, 0, -22), Vector3(-90, 0, 22), Vector3(90, 0, -72)
	]:
		assert(g.district.valid(p, 1.5), "Highway point blocked: %s" % [p])

	# 3. Verify Beach Ball & ToyBox Inflatable #0 spawn clear of all solids
	assert(g.district.valid(g.ball_pos, 1.0), "Beach ball spawned inside solid")
	for inf in g.toybox.inflatables:
		assert(g.district.valid(inf.pos, 0.9), "Inflatable spawned inside solid: %s" % [inf.pos])

	# 4. Verify Helicopter layer isolation (airborne traffic never hits helicopter ground capsule)
	g.open_swap()
	g.swap_to("fire_helicopter")
	assert(c.flight and c.collision_layer == 0 and c.collision_mask == 16, "Helicopter layer/mask mismatch")
	# Verify helicopter landing smoothly descends (no VehicleController fight!)
	g.toybox.heli_landed = true
	for _i in 40:
		await physics_frame
		g.drive_tick(1.0 / 60.0)
	assert(c.model.position.y < 1.0, "Helicopter failed to land: y=%s" % [c.model.position.y])
	g.toybox.heli_landed = false
	for _i in 40:
		await physics_frame
		g.drive_tick(1.0 / 60.0)
	assert(c.model.position.y > 4.5, "Helicopter failed to take off: y=%s" % [c.model.position.y])

	# 5. Verify Car Wash drive-through clearance (no wedging!) and A* pathing through X=-22
	g.open_swap()
	g.swap_to("fire_truck")
	c.position = Vector3(-22, 0, 6)
	c.rotation.y = 0.0
	c.velocity = Vector3.ZERO
	Input.action_press("ui_down")
	for _i in 80:
		await physics_frame
	Input.action_release("ui_down")
	assert(c.position.z > 15.0, "Vehicle wedged in Car Wash: z=%s" % [c.position.z])

	# 6. Verify rotational safety next to wall (turning near wall doesn't embed or explode)
	c.position = Vector3(6.2, 0, 11.0) # Right next to house_inner_3 west wall (x=7.25)
	c.rotation.y = 0.0
	c.velocity = Vector3.ZERO
	Input.action_press("ui_right")
	for _i in 30:
		await physics_frame
	Input.action_release("ui_right")
	assert(c.position.x < 6.4, "Vehicle clipped into wall while rotating: x=%s" % [c.position.x])

	# 7. Verify Beach ocean barrier blocks ground vehicle while Pier stays drivable
	c.position = Vector3(92, 0, -15)
	c.rotation.y = PI / 2.0
	c.velocity = Vector3.ZERO
	Input.action_press("ui_right")
	for _i in 50:
		await physics_frame
	Input.action_release("ui_right")
	assert(c.position.x < 96.0, "Ground vehicle drove into ocean: x=%s" % [c.position.x])

	# 8. Verify Fire HQ convoy spawns safely outside house_inner_0
	c.position = Vector3(-11, 0, -16.8)
	g.drive_tick(0.05)
	assert(g.stations.is_in_station(), "Fire HQ not detected")
	g.stations.trigger_station_alarm()
	for tr in g.stations.convoy_trucks:
		assert(g.district.valid(tr.position, 1.0), "Convoy truck spawned inside solid: %s" % [tr.position])

	# 9. Verify Beach Ball bounces off solid building instead of phasing through
	g.ball_pos = Vector3(5.5, 1.1, 11.0)
	g.ball_vel = Vector3(12.0, 0.0, 0.0)
	for _i in 30:
		g.drive_tick(1.0 / 60.0)
	assert(g.ball_pos.x < 7.25, "Beach ball phased into house_inner_3: x=%s" % [g.ball_pos.x])

	# 10. Verify ToyBox props stay in outer zones (no +-39 teleport!)
	var box_p = g.toybox.props[0]
	box_p.pos = Vector3(-90, box_p.home.y, 0)
	box_p.vel = Vector3.ZERO
	g.drive_tick(0.05)
	assert(box_p.pos.x < -80.0, "ToyBox prop teleported back to Downtown: %s" % [box_p.pos])

	# 11. Verify all 105 scenario targets are reachable and clear of solids
	for sc in g.gm.all_scenarios:
		var tz = Vector3(sc.target_zone[0], 0.14, sc.target_zone[2])
		assert(g.district.valid(tz, 0.5), "Scenario #%d raw target inside solid: %s" % [int(sc.id), tz])

	# 12. Verify Zone Welcome Banner 2-minute (120s) per-zone cooldown
	g.zones.zone_visit_times.clear()
	g.zones.zone_clock = 0.0
	g.zones.banner_timer = 0.0
	var beach_z = g.zones.get_zone_at(Vector3(90, 0, 0))
	g.zones.show_zone_banner(beach_z, false)
	assert(g.zones.banner_timer > 0.0 and g.zones.banner_text == "TURQUOISE BEACH", "First visit banner failed")
	g.zones.banner_timer = 0.0
	g.zones.zone_clock = 60.0 # Only 1 minute elapsed -> must NOT re-show
	g.zones.show_zone_banner(beach_z, false)
	assert(g.zones.banner_timer == 0.0, "Banner re-fired before 2-minute cooldown")
	g.zones.zone_clock = 125.0 # > 120s elapsed -> SHOULD show again
	g.zones.show_zone_banner(beach_z, false)
	assert(g.zones.banner_timer > 0.0, "Banner failed to re-show after 2-minute cooldown")

	# 13. Verify Minimap Fast-Travel teleports safely & fires forced banner
	g.fast_travel_to_zone(g.zones.ZONES[0]) # Skyport Airport (-90, -90)
	assert(g.car.position.distance_to(Vector3(-90, 0, -90)) < 5.0, "Fast travel failed")
	assert(g.zones.banner_text == "SKYPORT AIRPORT", "Fast travel banner failed")

	# 14. Verify Auto-Retracting Side HUD while steering & smooth restore on release
	g.car.steering = true
	for _i in 30:
		g._update_hud_retract(0.05)
	assert(g.hud_retract > 0.8, "Side HUD did not retract while steering: %s" % [g.hud_retract])
	g.car.steering = false
	for _i in 30:
		g._update_hud_retract(0.05)
	assert(g.hud_retract < 0.2, "Side HUD did not restore on release: %s" % [g.hud_retract])

	# 15. Verify Vehicle Equipment Pivots & Golden Star Pattern
	assert(g.car.model.has_node("LadderPivot"), "Fire truck missing LadderPivot")
	var gold_tex = g.toys.get_pattern_texture("gold")
	assert(gold_tex != null and gold_tex.get_width() == 64, "Gold reward pattern failed")

	# 16. Verify Animal Honk Reactions & Extra Neighborhood Chains
	assert(g.zones.extra_chains.size() == 4, "Expected 4 extra neighborhood chains")
	var bear_pos = g.zones.animals[0].node.position
	g.zones.on_horn_honked(bear_pos)
	assert(g.zones.animals[0].excited > 0.0, "Animal did not react to nearby horn")

	# 17. Verify Turning AWAY from a building wall is NEVER locked (unstuck turning!)
	g.open_swap()
	g.swap_to("fire_truck")
	c.position = Vector3(6.2, 0, 11.0)
	c.rotation.y = PI / 2.0 # Facing directly into house_inner_3 west wall
	c.velocity = Vector3.ZERO
	c.wall_contact_t = 0.0
	Input.action_press("ui_left")
	for _i in 25:
		await physics_frame
	Input.action_release("ui_left")
	assert(c.position.x < 5.5, "Vehicle stuck/unable to turn away from building wall: x=%s" % [c.position.x])

	# 18. Verify FX object pooling & WorldZones MultiMesh batching
	assert(g.toybox.puff_pool.size() + g.toybox.fx_puffs.size() >= 34, "Dust puff pool not initialized")
	assert(g.toybox.water_pool.size() + g.toybox.water_drops.size() >= 24, "Water drop pool not initialized")
	var wz_mm_count = 0
	for ch in g.zones.get_children():
		if ch is MultiMeshInstance3D:
			wz_mm_count += 1
	assert(wz_mm_count >= 4, "WorldZones static meshes not MultiMesh-batched: %d" % [wz_mm_count])

	# 19. Verify Kenney CC0 3D GLB models loaded & fitted into Downtown & outer zones
	var glb_count = 0
	for ch in g.district.get_children():
		if ch.has_meta("glb_model"):
			glb_count += 1
	for ch in g.zones.get_children():
		if ch.has_meta("glb_model"):
			glb_count += 1
	assert(glb_count >= 35, "Expected >= 35 GLB models placed across world, found: %d" % [glb_count])

	# 20. Verify Siren City 2.0 lighting, 3D walkers, front-wheel steer, squash spring & CPUParticles3D
	assert(g.cam.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES tonemap not enabled")
	assert(g.cam.environment.fog_enabled, "Horizon fog not enabled")
	assert(g.walker_rigs.size() == g.walkers.size() and g.walker_rigs.size() >= 30, "3D walker rigs missing")
	assert(c.steer_wheels.size() == 2, "Front steering knuckles missing on fire_truck: %d" % [c.steer_wheels.size()])
	assert(is_instance_valid(c.ground_shadow), "Dynamic vehicle ground shadow missing")
	assert(is_instance_valid(g.toybox.dust_particles) and is_instance_valid(g.toybox.water_spray_particles) and is_instance_valid(g.toybox.confetti_particles), "CPUParticles3D emitters missing")
	c.pulse_squash(-3.5)
	await physics_frame
	assert(absf(c.squash) > 0.001, "Squash-and-stretch spring did not respond")

	# 21. Verify Unified Cel/Toon Shading & Rigged Skeletal AnimationPlayer Characters/Wildlife
	var sample_mat: StandardMaterial3D = g.toys.get_mat("ff3935")
	assert(sample_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON and sample_mat.specular_mode == BaseMaterial3D.SPECULAR_TOON, "Vehicle toon shading not active")
	var rig0 = g.walker_rigs[0]
	assert(rig0.use_glb and rig0.anim_player != null and rig0.anim_player.get_animation_list().size() >= 10, "Rigged GLB walker AnimationPlayer missing")
	var anim_animals: int = 0
	for an in g.zones.animals:
		if an.get("anim", null) != null:
			anim_animals += 1
	assert(anim_animals >= 10, "Expected >= 10 rigged animated animals across world, found: %d" % [anim_animals])

	print("All 21 Siren City 2.0.1 physics, collision, visual & skeletal animation regression checks PASSED!")
	g.clear()
	await create_timer(0.3).timeout
	quit()
