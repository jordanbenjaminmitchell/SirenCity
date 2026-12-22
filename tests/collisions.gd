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

	# 2. Verify all 2x2 Super-City highways out of Downtown (East Z=0, South X=0) and outer ring (X=90, Z=90) are clear of solids
	for p in [
		Vector3(33, 0, 0), Vector3(-33, 0, 0), Vector3(46, 0, 0),
		Vector3(0, 0, 46), Vector3(0, 0, 27), Vector3(0, 0, -27),
		Vector3(90, 0, 45), Vector3(45, 0, 90), Vector3(90, 0, 90)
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

	# 10. Verify ToyBox props stay in outer 2x2 districts (no +-39 teleport!)
	var box_p = g.toybox.props[0]
	box_p.pos = Vector3(90, box_p.home.y, 90)
	box_p.vel = Vector3.ZERO
	g.drive_tick(0.05)
	assert(box_p.pos.x > 80.0, "ToyBox prop teleported back to Downtown: %s" % [box_p.pos])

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
	assert(g.zones.banner_timer > 0.0 and g.zones.banner_text == "HARBOR & FUNFAIR", "First visit banner failed")
	g.zones.banner_timer = 0.0
	g.zones.zone_clock = 60.0 # Only 1 minute elapsed -> must NOT re-show
	g.zones.show_zone_banner(beach_z, false)
	assert(g.zones.banner_timer == 0.0, "Banner re-fired before 2-minute cooldown")
	g.zones.zone_clock = 125.0 # > 120s elapsed -> SHOULD show again
	g.zones.show_zone_banner(beach_z, false)
	assert(g.zones.banner_timer > 0.0, "Banner failed to re-show after 2-minute cooldown")

	# 13. Verify 2x2 Minimap Fast-Travel teleports safely & fires forced banner
	g.fast_travel_to_zone(g.zones.ZONES[3]) # Skyport & Suburbs (90, 90)
	assert(g.car.position.distance_to(Vector3(90, 0, 90)) < 5.0, "Fast travel failed")
	assert(g.zones.banner_text == "SKYPORT & SUBURBS", "Fast travel banner failed")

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

	# 21. Verify Balanced Lighting, Depth Fog, Stylized Shading & Rigged Skeletal Characters/Wildlife
	var sample_mat: StandardMaterial3D = g.toys.get_mat("ff3935")
	assert(sample_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_LAMBERT_WRAP, "Vehicle stylized shading not active")
	assert(g.cam.environment.fog_mode == Environment.FOG_MODE_DEPTH, "Depth fog mode not active")
	g.set_weather(3)
	assert(g.light.light_energy <= 0.06 and g.cam.environment.ambient_light_energy <= 0.10 and g.cam.environment.tonemap_exposure <= 0.76, "Night lighting still too bright")
	g.set_weather(0)
	var rig0 = g.walker_rigs[0]
	assert(rig0.use_glb and rig0.anim_player != null and rig0.anim_player.get_animation_list().size() >= 10, "Rigged GLB walker AnimationPlayer missing")
	var anim_animals: int = 0
	for an in g.zones.animals:
		if an.get("anim", null) != null:
			anim_animals += 1
	assert(anim_animals >= 10, "Expected >= 10 rigged animated animals across world, found: %d" % [anim_animals])

	# 22. Verify Milestone 1 Hero Vehicles Overhaul (Mail Truck + All 15 Vehicles & Moving Pivots!)
	var pivot_checks := {
		"mail_truck": ["BeaconPivot", "MailDoorPivot", "MailParcel"],
		"fire_truck": ["LadderPivot", "SirenBar"],
		"ambulance": ["RearDoorPivotL", "RearDoorPivotR", "SirenBar"],
		"police_car": ["SirenBar"],
		"tow_truck": ["BoomPivot"],
		"crane": ["BoomPivot"],
		"excavator": ["ArmPivot"],
		"dump_truck": ["BedPivot"],
		"bulldozer": ["BladePivot"],
		"fire_helicopter": ["MainRotor", "RotorBlur", "AttachPivot"],
		"police_helicopter": ["MainRotor", "RotorBlur", "SearchlightPivot"],
		"medevac_helicopter": ["MainRotor", "RotorBlur", "AttachPivot"],
		"sar_helicopter": ["MainRotor", "RotorBlur", "AttachPivot"],
		"skycrane_helicopter": ["MainRotor", "RotorBlur", "AttachPivot"],
		"helicopter": ["MainRotor", "RotorBlur", "AttachPivot"],
	}
	for vt in pivot_checks:
		g.open_swap()
		g.swap_to(vt)
		for pname in pivot_checks[vt]:
			assert(c.model.has_node(pname), "Vehicle %s missing expected pivot %s" % [vt, pname])
		if vt == "mail_truck":
			assert(not c.model.has_node("SirenBar"), "Mail Truck must NOT have emergency SirenBar!")
			assert(c.steer_wheels.size() == 2, "Mail Truck missing steerable front wheels")
			g.toybox.trigger_equipment()
			assert(g.toybox.mail_anim_t > 0.5, "Mail Truck delivery door animation did not trigger")

	# 23. Verify Milestone 2 Real 3D Terrain Elevation (Hills, Bridges, Overpasses & Stunt Ramps in 2x2 City)
	assert(g.zones.get_ground_height(0.0, 0.0) == 0.0, "Downtown center must remain flat")
	assert(g.zones.get_ground_height(58.0, 0.0) > 2.0 and g.zones.get_ground_height(0.0, 58.0) > 2.0, "Highway arch overpasses missing elevation")
	assert(g.zones.get_ground_height(106.0, 0.0) > 2.1, "Turquoise Harbor suspension bridge missing elevation")
	assert(g.zones.get_ground_height(-28.0, 58.0) > 2.0 and g.zones.get_ground_height(-32.0, 102.0) > 2.2, "Forest/Alpine rolling hills missing elevation")
	assert(g.zones.stunt_ramps.size() == 4, "Expected 4 interactive stunt jump ramps")
	# Drive onto East Overpass and verify vehicle smoothly climbs
	g.open_swap()
	g.swap_to("fire_truck")
	c.position = Vector3(58.0, 0.0, 0.0)
	c.velocity = Vector3.ZERO
	for _i in 20:
		await physics_frame
	assert(c.terrain_y > 1.8 and c.model.position.y > 1.7, "Vehicle did not climb East Overpass: y=%s" % [c.terrain_y])
	# Verify stunt ramp launch at speed triggers jump arc!
	c.position = Vector3(74.2, 0.0, 90.0)
	c.velocity = Vector3(9.0, 0.0, 0.0)
	c.jumping = 0.0
	g.zones.ramp_launch_cd = 0.0
	g.zones.tick(0.05, 1.0)
	assert(c.jumping > 0.5, "Stunt jump ramp failed to launch vehicle")

	# 24. Verify Milestone 3 Live 3D Rescue Showcase & Upgraded JobProps on Mission Arrival
	g.garage(0)
	g.start_chosen_mission(101) # Mail Truck Airport Air-Mail Rush (or any emergency mission)
	g.car.position = g.target
	g._process(0.02)
	assert(g.stage == "action" and g.town.visible and g.car.visible and g.props.visible, "Live 3D Rescue Stage did not stay visible on arrival")
	assert(g.props.active_kind in ["fire", "mail", "medical", "police", "rubble", "lift"], "JobProps active_kind invalid: %s" % [g.props.active_kind])
	g.advance(0)
	assert(g.step_pulse > 0.5 and g.action_pops.size() >= 1, "Tactile rescue step feedback did not trigger")

	# 25. Verify Milestone 4 Living Streetscape (20+ detailed props, working traffic lights & night streetlamps)
	assert(g.streetscape.prop_catalog_counts.size() >= 20, "Expected >= 20 detailed streetscape prop types, found: %d" % [g.streetscape.prop_catalog_counts.size()])
	assert(g.streetscape.traffic_lights.size() >= 5, "Expected >= 5 intersection traffic lights")
	g.streetscape.light_timer = 0.0
	g.streetscape.tick(0.1, 0.1)
	assert(not g.streetscape.is_ew_red(), "Traffic light EW should start green")
	g.streetscape.tick(9.0, 9.1)
	assert(g.streetscape.is_ew_red(), "Traffic light EW should cycle to red")
	g.set_weather(3)
	assert(g.streetscape.night_lamps_node.visible and g.streetscape.night_pools_node.visible, "Night streetlamps did not turn on")
	g.set_weather(0)
	assert(not g.streetscape.night_lamps_node.visible, "Streetlamps did not turn off in daytime")

	# 26. Verify Milestone 5 Custom Shaders (Ocean Water, Sky Clouds, Rain Wet Sheen & Role-Matched Vehicle Shading)
	assert(is_instance_valid(g.zones.ocean_mesh_node) and g.zones.ocean_mesh_node.material_override is ShaderMaterial, "Animated ocean water shader not applied")
	assert(g.zones.sky_clouds.size() >= 10, "Drifting 3D sky clouds missing")
	g.set_weather(1)
	assert(g.static_road_mats.size() >= 1 and g.static_road_mats[0].roughness < 0.35, "Rainy wet-road sheen not active")
	g.set_weather(0)
	var shaded_cnt: int = 0
	for ch in c.model.get_children():
		if ch is MeshInstance3D and ch.material_override is ShaderMaterial:
			shaded_cnt += 1
	assert(shaded_cnt >= 3, "Role-matched vehicle paint shader not active on hero vehicle: %d" % [shaded_cnt])

	# 27. Verify Milestone 6 Drive-In HQ Stations (5 Hubs, Crew, Doors) & Live 3D Paint Shop Bay
	assert(g.stations.stations.size() == 5, "Expected 5 Drive-In HQ Stations, found: %d" % [g.stations.stations.size()])
	# Drive into Mail Depot HQ (11, 0, -16.8) in Free Drive and verify bay detection + door opens smoothly without snagging
	g.garage(2)
	g.pick("mail_truck")
	c.position = Vector3(11.0, 0.0, -16.8)
	g.drive_tick(0.1)
	assert(g.stations.is_in_station() and g.stations.stations[3].door_open > 0.1, "Mail Depot HQ bay door did not open")
	# Open Paint Shop and verify 3D Garage Bay, rotating turntable, & cheering crew spawn cleanly
	g.garage(3)
	g.pick("mail_truck")
	assert(g.stage == "shop" and is_instance_valid(g.shop_bay) and is_instance_valid(g.shop_turntable), "Live 3D Paint Shop Garage Bay missing")
	assert(g.shop_crew.size() == 2, "Expected 2 rigged Paint Shop crew characters, found: %d" % [g.shop_crew.size()])

	# 28. Verify Milestone 7 Turn-Taking Pass-the-Tablet Mode (No Split-Screen!)
	g.gm.turn_taking = true
	g.gm.choose("Ezra")
	assert(g.gm.next_turn_slot() == "Liam", "Turn roster should advance Ezra -> Liam")
	g.open_turn_handoff(false)
	assert(g.stage == "handoff" and g.gm.slot == "Liam", "Turn handoff did not switch to Liam")
	g.open_turn_handoff(false)
	assert(g.stage == "handoff" and g.gm.slot == "Ezra", "Turn handoff did not cycle back to Ezra")
	g.gm.turn_taking = false

	# 29. Verify Milestone 8 Compact 4-Square Super-City (2x2) & Dynamic City-Wide Events
	assert(g.zones.ZONES.size() == 4, "Expected 4 compact super-districts, found: %d" % [g.zones.ZONES.size()])
	assert(g.zones.collectibles.size() == 4, "Expected 4 Golden Super-Stars, found: %d" % [g.zones.collectibles.size()])
	assert(g.zones.city_events.size() == 4 and not g.zones.get_active_event().is_empty(), "Dynamic City-Wide Events missing")
	assert(not g.district.valid(Vector3(-50, 0, 0), 1.0) and not g.district.valid(Vector3(0, 0, -50), 1.0), "2x2 world bounds should enclose NW Downtown edge")

	# 30. Verify Milestone 9 Storybook House Trim & Full Sculpted 3D Landmarks
	assert(g.zones.ferris_gondolas.size() == 8, "Expected 8 self-leveling Ferris Wheel gondolas")
	assert(g.zones.carousel_horses.size() == 6, "Expected 6 bobbing Carousel horses")
	assert(g.train.get_child_count() >= 30, "Express Steam Train should have detailed sculpted geometry: %d" % [g.train.get_child_count()])
	assert(g.district.has_node("NightWindows"), "Storybook house porch lanterns & night windows missing")

	# 31. Verify Ferris Wheel Proximity Carnival Calliope Music & Floating Notes
	assert(ResourceLoader.exists("res://audio/music/carnival_ferris.wav"), "Missing carnival_ferris.wav track")
	assert(g.zones.ferris_notes.size() >= 4, "Expected floating carnival music notes on Ferris Wheel")
	var mm = root.get_node("MusicManager")
	mm.set_carnival_proximity(1.0, 2.0)
	assert(mm.carnival_mix >= 0.9, "Carnival music should crossfade in near Ferris Wheel: %f" % [mm.carnival_mix])
	mm.set_carnival_proximity(0.0, 2.0)
	assert(mm.carnival_mix <= 0.05, "Carnival music should fade out when leaving Ferris Wheel: %f" % [mm.carnival_mix])

	# 32. Verify Milestone 10 Playable Siren Bay Boating Level & All 6 Unique Rescue Boats
	var boats: Array = g.gm.get_boat_vehicles()
	assert(boats.size() == 6 and boats.has("police_boat") and boats.has("fire_boat") and boats.has("hovercraft"), "Expected all 6 playable rescue boats")
	g.garage(4)
	assert(g.stage == "garage" and g.mode == 4, "Boat Mode garage failed to open")
	g.pick("police_boat")
	assert(g.stage == "drive" and g.car.is_boat and g.harbor_world.visible and not g.town.visible, "Siren Bay Boating Level failed to activate")
	assert(g.harbor_world.island_centers.size() == 5, "Expected 5 Siren Bay islands, found: %d" % [g.harbor_world.island_centers.size()])
	assert(g.harbor_world.mission_active, "Harbor Water Mini-Game did not spawn")
	for bt in boats:
		g.car.configure_vehicle(bt)
		assert(g.car.is_boat and is_instance_valid(g.car.model) and g.car.model.get_child_count() >= 10, "Boat model failed to build: %s" % [bt])
	g.garage(0)
	assert(not g.harbor_world.visible, "HarborWorld did not deactivate on leaving Boat Mode")

	# 33. Verify Siren City 3.0 Grand Finale: Live 3D Title Flyover, Soundscape 2.0, Playable Express Train & Boat Paint Shop
	g.open_title()
	assert(g.stage == "title" and g.town.visible, "Live 3D Title Flyover did not open cleanly")
	assert(g.soundscape.built, "Soundscape 2.0 did not initialize")
	for wav_p in [
		"res://audio/sfx/engine_truck.wav", "res://audio/sfx/engine_car.wav",
		"res://audio/sfx/engine_boat.wav", "res://audio/sfx/engine_hover.wav",
		"res://audio/sfx/train_chug.wav", "res://audio/sfx/train_whistle.wav",
		"res://audio/ambience/ocean_waves.wav", "res://audio/ambience/forest_birds.wav",
	]:
		assert(ResourceLoader.exists(wav_p), "Missing Soundscape 2.0 audio asset: %s" % [wav_p])
	g.start_train_mode()
	assert(g.stage == "train" and g.mode == 5 and g.town.visible, "Playable Express Train Mode failed to start")
	g.train_blast_whistle()
	g.train_x = g.train_jobs.station_x()
	var prev_tr: int = g.train_rescues
	g.train_pickup_station()
	assert(g.train_rescues == prev_tr + 1, "Express Train station pickup did not award star/pickup")
	g.paint_boats_tab = true
	g.garage(3)
	g.pick("police_boat")
	assert(g.stage == "shop" and g.selected == "police_boat" and is_instance_valid(g.shop_bay), "Boat Paint Shop drydock failed to open")
	g.paint_boats_tab = false

	# 34. Verify Siren City 4.0 Milestone 1: Siren Grand Prix Core Racing Engine (21 Profiles, 5 AI Rivals, Boost Pads & Assist!)
	assert(g.gp.vehicle_profiles.size() >= 21, "Expected >= 21 vehicle Grand Prix profiles, found: %d" % [g.gp.vehicle_profiles.size()])
	assert(g.gp.tracks.size() >= 1, "Expected Grand Prix tracks loaded")
	g.open_gp_pick()
	assert(g.stage == "gp_pick" and g.mode == 6, "Grand Prix racer picker did not open")
	g.start_gp_race("police_car")
	assert(g.stage == "gp_race" and g.gp.state == "countdown" and g.gp.rivals.size() == 5, "Grand Prix race failed to start with 5 AI rivals")
	assert(g.gp.boost_pads.size() >= 4 and g.gp.track_stars.size() >= 6, "Grand Prix track props missing")
	# Advance past 3-2-1-GO countdown into live racing!
	for _i in 35:
		g.gp.tick(0.1, float(_i) * 0.1)
	assert(g.gp.state == "racing" and g.car.enabled and g.gp.podium_order.size() == 6, "Grand Prix did not transition cleanly into live racing")
	# Verify boat can race land circuit with aqua hover-skids cleanly!
	g.start_gp_race("police_boat")
	assert(g.gp.skid_nodes.size() == 2 and not g.car.is_boat, "Boat did not equip land hover-skids for Downtown circuit")

	# 35. Verify Siren City 4.0 Milestone 2: All 12 Mario-Kart Items, Rainbow Cubes, Mail Truck 2-Slot Passive & 3D Projectiles/Traps!
	assert(g.gp.items_catalog.size() == 12, "Expected 12 Grand Prix items, found: %d" % [g.gp.items_catalog.size()])
	g.start_gp_race("mail_truck")
	assert(g.gp.max_item_slots == 2, "Mail Truck Special Delivery should grant 2 item slots")
	assert(g.gp.item_cubes.size() >= 9, "Expected >= 9 spinning Rainbow Item Cubes on circuit")
	for _i in 35:
		g.gp.tick(0.1, float(_i) * 0.1)
	assert(g.gp.state == "racing", "Mail Truck GP race did not enter racing state")
	for it in g.gp.items_catalog:
		var iid: String = str(it["id"])
		g.gp.player_items.clear()
		g.gp.give_player_item(iid)
		var fired: String = g.gp.use_player_item()
		assert(fired == iid, "Failed to fire GP item: %s" % [iid])
	g.gp.tick(0.1, 4.0)

	# 36. Verify Siren City 4.0 Milestone 3: All 100 Roguelite Upgrades, Modifier Compiler, Synergy Stacking & 3-Card Draft UI!
	assert(g.gp.upg_engine.catalog.size() == 100, "Expected 100 roguelite upgrades, found: %d" % [g.gp.upg_engine.catalog.size()])
	var draft3: Array = g.gp.open_draft()
	assert(draft3.size() == 3, "Expected 3 upgrade draft cards, found: %d" % [draft3.size()])
	# Stack Monster Truck (#35) + Triple Bubble Fan (#18) + Triple Slot Express (#58) + Emperor's Crown (#100) and verify live compilation!
	var test_mods: Dictionary = g.gp.upg_engine.compile([18, 35, 58, 100], g.gp.get_profile("fire_truck"))
	assert(int(test_mods["bubble_count"]) >= 2 and float(test_mods["scale_mult"]) >= 0.3 and int(test_mods["extra_slots"]) >= 3 and float(test_mods["all_stats_pct"]) >= 0.15, "Upgrade compiler did not stack mods cleanly")
	g.open_gp_draft(true)
	assert(g.stage == "gp_draft" and g.gp.draft_choices.size() == 3, "Grand Prix Upgrade Draft UI did not open")
	g.gp.pick_upgrade(int(g.gp.draft_choices[0]["id"]))
	assert(g.gp.picked_upgrades.size() == 1 and g.gp.cup_race_num == 2, "Picking upgrade did not advance Cup race")

	# 37. Verify Siren City 4.0 Milestone 4: All 6 Race Circuits, Siren Bay Water GP Pontoons & 5 Chaos Forecast Weather Modifiers!
	assert(g.gp.tracks.size() >= 6, "Expected >= 6 Grand Prix tracks, found: %d" % [g.gp.tracks.size()])
	assert(g.gp.forecasts.size() == 5, "Expected 5 Chaos Forecast weather modes, found: %d" % [g.gp.forecasts.size()])
	for ti in 6:
		g.start_gp_race("fire_truck", ti)
		assert(g.gp.active_track_idx == ti and g.gp.waypoints.size() >= 10, "Track %d failed to initialize" % [ti])
		assert(g.gp.boost_pads.size() >= 4 and g.gp.item_cubes.size() >= 9, "Track %d props missing" % [ti])
		if ti == 4: # Siren Bay Wave Grand Prix
			assert(g.gp.is_water_track and g.harbor_world.visible and not g.town.visible, "Track 5 Siren Bay did not switch to HarborWorld")
			assert(g.car.is_boat and g.gp.skid_nodes.size() == 2, "Land vehicle did not equip float pontoons on Siren Bay GP")
		else:
			assert(not g.gp.is_water_track and g.town.visible and not g.harbor_world.visible, "Land track %d did not show Town world" % [ti])
		g.gp.tick(0.1, 0.1)
	g.gp.roll_forecast("starry_neon")
	assert(str(g.gp.active_forecast["id"]) == "starry_neon", "Failed to activate Starry Neon forecast")

	# 38. Verify Siren City 4.0 Milestone 5: All 10 Boss Cars, 1.45x 3D Crown Rigs, Telegraphed Hazards & Profile Defeat Tracking!
	assert(g.gp.bosses_catalog.size() == 10, "Expected 10 Boss Cars, found: %d" % [g.gp.bosses_catalog.size()])
	g.gp.cup_race_num = 3
	g.gp.start_race("police_car", 2, "", "captain_blaze")
	assert(not g.gp.active_boss.is_empty() and is_instance_valid(g.gp.boss_racer) and g.gp.boss_racer.is_boss, "Mid-Boss Captain Blaze did not spawn on Race 3")
	assert(is_instance_valid(g.gp.boss_racer.crown_node) and is_instance_valid(g.gp.boss_racer.boss_halo), "Boss 3D Crown / Halo missing")
	g.gp.cup_race_num = 6
	g.gp.start_race("fire_truck", 5, "", "emperor_siren")
	assert(str(g.gp.active_boss["id"]) == "emperor_siren" and is_instance_valid(g.gp.boss_racer), "Final Boss Emperor Siren did not spawn on Race 6")
	for _bi in 35:
		g.gp.tick(0.1, float(_bi) * 0.1)
	g.gp._trigger_boss_hazard()
	assert(g.gp.traps.size() >= 1, "Boss Car signature hazard did not spawn on track")
	assert(g.gm.record_boss_defeated("emperor_siren") or g.gm.get_defeated_bosses().has("emperor_siren"), "Boss defeat profile persistence failed")

	# 39. Verify Siren City 4.0 Milestones 6-9: 8-Race World Tour Cup Trophies, Endless Gauntlet, Trophy Room Museum & Victory Flags!
	assert(g.gp.cup_total_races == 8, "Expected 8-Race World Tour Cup, found: %d" % [g.gp.cup_total_races])
	g.gp.cup_start_race = 1
	g.gp.cup_race_num = 8
	g.gp.cup_points = 58
	g.gp.player_rank = 1
	g.gp._finish_player_race()
	assert(g.gp.cup_trophy_tier == "platinum", "Expected Platinum Crown Cup trophy on 68+ pts finish, got: %s" % [g.gp.cup_trophy_tier])
	assert(int(g.gm.get_gp_trophies().get("platinum", 0)) >= 1, "Platinum Cup trophy did not persist in GameManager profile")
	g.gp.continue_endless_gauntlet()
	assert(g.gp.endless_mode and g.gp.cup_race_num == 9 and g.gp.flag_nodes.size() == 2, "Endless Turbo Gauntlet did not advance to Race 9 with waving victory flags")
	g.open_gp_museum()
	assert(g.stage == "gp_museum", "Grand Prix Trophy Room & Boss Museum screen failed to open")
	g.gp.deactivate()
	assert(g.gp.state == "inactive" and g.gp.rivals.is_empty() and g.gp.projectiles.is_empty() and g.gp.traps.is_empty() and g.gp.active_boss.is_empty(), "Grand Prix did not deactivate cleanly")

	# 40. Verify Siren City 4.0 Dedicated Emma Grand Prix Voice Clips & Refreshed 4.0 App Logo!
	assert(ResourceLoader.exists("res://art/app_icon.png"), "Missing refreshed 4.0 app logo")
	for kid_n in ["Ezra", "Liam", "Captain"]:
		for tpl in [
			"Welcome to Siren Grand Prix, %s! Pick your favorite racer!",
			"Three, two, one, GO, %s!",
			"Final lap, %s! Go, go, go!",
			"Watch out, %s! A Boss Car is on the track!",
			"Awesome race, %s! Pick a super upgrade for your racer!",
			"You won the Siren Grand Prix Cup, %s! What a champion!",
		]:
			var line_txt: String = tpl % [kid_n]
			var vpath: String = "res://voice/" + line_txt.md5_text() + ".mp3"
			assert(ResourceLoader.exists(vpath), "Missing 4.0 Emma GP voice clip: %s (%s)" % [line_txt, vpath])

	# 41. Verify Toddler 1-Finger Assist is DEFAULT & Optional Twin-Stick Controls Work Cleanly!
	assert(g.gp.assist_mode == true, "Toddler Assist mode must be ON by default")
	assert(not g.gm.is_twin_stick(), "Toddler 1-Finger controls must be DEFAULT (twin_stick=false)")
	assert(g.gm.toggle_twin_stick() == true, "Twin-Stick toggle failed to enable")
	g.car.twin_stick = true
	g.car.enabled = true
	g.car.left_stick = Vector2(1.0, 0.0)
	g.car.right_stick = Vector2(0.0, 1.0)
	g.car.right_drift_active = true
	g.car._physics_process(0.1)
	assert(g.car.velocity.length() > 0.5, "Twin-Stick left joystick did not drive vehicle")
	g.car.reset_sticks()
	assert(g.car.left_stick == Vector2.ZERO and not g.car.right_drift_active, "reset_sticks() did not zero joysticks")
	g.gm.toggle_twin_stick()
	g.car.twin_stick = false

	# 42. Verify Build-a-Super-Truck Mix-and-Match Toy Creator (3 Save Slots, 3D Rig, Dynamic GP Stats & Playable Everywhere!)
	var bcat: Dictionary = g.gm.custom_builder.load_catalog()
	assert(bcat.get("chassis", []).size() == 6 and bcat.get("wheels", []).size() == 6 and bcat.get("roof", []).size() == 6, "Custom truck parts catalog incomplete")
	assert(bcat.get("bumper", []).size() == 5 and bcat.get("tail", []).size() == 5, "Custom truck bumper/tail catalog incomplete")
	assert(ResourceLoader.exists("res://art/custom_truck.png"), "Missing custom_truck.png vehicle card")
	g.open_truck_builder(0)
	assert(g.stage == "builder" and is_instance_valid(g.preview) and g.preview.has_node("CustomBody"), "3D Build-a-Super-Truck Studio failed to build preview")
	g.gm.select_custom_slot(1)
	g.gm.set_custom_part("roof", "royal_crown")
	var cprof: Dictionary = g.gp.get_profile("custom_truck")
	assert(str(cprof.get("passive_id", "")) == "guardian_aura", "Custom truck dynamic GP passive did not match Royal Crown roof")
	g.gm.randomize_custom_truck()
	g.start_gp_race("custom_truck", 0)
	assert(g.stage == "gp_race" and g.gp.player_vehicle == "custom_truck" and g.car.model.has_node("CustomBody"), "Custom Super-Truck failed to launch in Siren Grand Prix")
	g.gp.deactivate()

	# 43. Verify Siren Moon Base Low-Gravity Level, Moon Rover, Space Shuttle & Track 7 Crater Zero-G Grand Prix!
	assert(g.gp.vehicle_profiles.size() >= 23 and g.gp.tracks.size() >= 7, "Expected Moon vehicles & Track 7 loaded")
	for scard in ["res://art/moon_rover.png", "res://art/space_shuttle.png"]:
		assert(ResourceLoader.exists(scard), "Missing space vehicle card: %s" % [scard])
	g.garage(7)
	assert(g.stage == "garage" and g.mode == 7, "Moon Base garage mode failed to open")
	g.pick("moon_rover")
	assert(g.stage == "drive" and g.moon_world.visible and not g.town.visible and g.car.low_gravity and g.car.moon_bounds, "Siren Moon Base low-gravity mode failed to activate")
	assert(g.moon_world.landmark_centers.size() == 4 and g.moon_world.mission_active, "Moon Base landmarks or mini-game missing")
	g.moon_world.trigger_moon_action()
	assert(g.car.jumping > 0.5, "Low-gravity Moon Hop did not trigger")
	g.start_gp_race("space_shuttle", 6)
	assert(g.stage == "gp_race" and g.gp.is_moon_track and g.moon_world.visible and g.car.low_gravity, "Track 7 Crater Zero-G Grand Prix failed to activate")
	g.gp.tick(0.1, 0.1)
	g.gp.deactivate()
	g.moon_world.deactivate()
	assert(not g.moon_world.visible and not g.car.low_gravity and not g.car.moon_bounds, "Moon Base did not deactivate cleanly")

	# 44. Verify Dinosaur Park Safari Island, 4 Sculpted Animated Dinos, Safari Jeep & Track 8 Jurassic Canyon Loop!
	assert(g.gp.vehicle_profiles.size() >= 24 and g.gp.tracks.size() >= 8, "Expected Safari Jeep & Track 8 Jurassic Canyon loaded")
	assert(ResourceLoader.exists("res://art/safari_jeep.png"), "Missing safari_jeep.png vehicle card")
	g.garage(8)
	assert(g.stage == "garage" and g.mode == 8, "Dinosaur Park garage mode failed to open")
	g.pick("safari_jeep")
	assert(g.stage == "drive" and g.dino_world.visible and not g.town.visible and g.car.dino_bounds, "Dinosaur Park Safari Island failed to activate")
	assert(g.dino_world.dinos.size() == 4 and g.dino_world.landmark_centers.size() == 4 and g.dino_world.mission_active, "Dino Park dinos/landmarks/mission missing")
	g.dino_world.trigger_dino_action()
	g.start_gp_race("safari_jeep", 7)
	assert(g.stage == "gp_race" and g.gp.is_dino_track and g.dino_world.visible and g.car.dino_bounds, "Track 8 Jurassic Canyon Grand Prix failed to activate")
	g.gp.tick(0.1, 0.1)
	g.gp.deactivate()
	g.dino_world.deactivate()
	assert(not g.dino_world.visible and not g.car.dino_bounds, "Dinosaur Park did not deactivate cleanly")

	# 45. Verify 4.3.1 QA & UX Fixes (1-Finger 2nd-touch HUD, Twin-Stick Emulation Guard, Drivable Dino Gate, Mid-World Swap, Bay Quest Cleanup, Paint Shop 18 Trucks, Back Swipe & Keyboard Action)
	# 45a. 1-Finger default allows 2nd-finger Siren tap while steering (coop=false, twin_stick=false)
	g.gm.profile.coop = false
	g.car.twin_stick = false
	g.garage(2)
	g.pick("fire_truck")
	g.car.steering = true
	var t2 := InputEventScreenTouch.new()
	t2.index = 1
	t2.position = Vector2(93, 620)
	t2.pressed = true
	g._input(t2)
	assert(g.car.siren_active and g.car.steering, "2nd-finger Siren tap failed in default 1-Finger mode")
	g.car.toggle_siren()
	# 45b. Twin-Stick ignores emulated mouse from touch & sits above Siren/Horn (y=445)
	g.car.twin_stick = true
	g.car.reset_sticks()
	assert(g.car.left_origin.y <= 450.0 and g.car.right_origin.y <= 450.0, "Twin-Stick origins overlap bottom Siren/Horn buttons")
	var ts_down := InputEventScreenTouch.new()
	ts_down.index = 0
	ts_down.position = Vector2(180, 420)
	ts_down.pressed = true
	g.car._unhandled_input(ts_down)
	var emu_mb := InputEventMouseButton.new()
	emu_mb.button_index = MOUSE_BUTTON_LEFT
	emu_mb.device = InputEvent.DEVICE_ID_EMULATION
	emu_mb.position = Vector2(180, 420)
	emu_mb.pressed = true
	g.car._unhandled_input(emu_mb)
	assert(g.car.left_touch_id == 0, "Emulated mouse clobbered Twin-Stick touch ID: %d" % [g.car.left_touch_id])
	g.car.reset_sticks()
	g.car.twin_stick = false
	# 45c. Dino Park Arch Gate center is drivable while both pillars are solid
	g.garage(8)
	g.pick("safari_jeep")
	var dq := PhysicsShapeQueryParameters3D.new()
	var dsh := CylinderShape3D.new()
	dsh.radius = 1.2
	dsh.height = 1.6
	dq.shape = dsh
	dq.collision_mask = 1
	dq.transform = Transform3D(Basis.IDENTITY, Vector3(-300.0, 1.0, 48.0))
	assert(g.get_world_3d().direct_space_state.intersect_shape(dq, 1).is_empty(), "Dino Park Arch Gate center should be drivable")
	dq.transform = Transform3D(Basis.IDENTITY, Vector3(-305.4, 1.0, 48.0))
	assert(not g.get_world_3d().direct_space_state.intersect_shape(dq, 1).is_empty(), "Dino Park Arch Gate west pillar should be solid")
	# 45d. Swapping vehicle in Moon/Dino preserves position & active mini-game + keyboard E works
	g.garage(7)
	g.pick("moon_rover")
	g.moon_world.play_now("mice")
	var saved_moon_pos := Vector3(12.0, 0.0, -295.0)
	g.car.position = saved_moon_pos
	g.open_swap()
	g.swap_to("custom_truck")
	assert(g.car.position.distance_to(saved_moon_pos) < 0.5 and g.moon_world.mission_type == "mice", "Mid-world swap reset Moon position or mini-game")
	var e_act := InputEventAction.new()
	e_act.action = "action_trigger"
	e_act.pressed = true
	g._unhandled_input(e_act)
	assert(g.car.jumping > 0.5, "Keyboard action_trigger did not hop on Moon")
	# 45e. HarborWorld activate_scenery_only clears QuestKit props cleanly
	g.garage(4)
	g.pick("fire_boat")
	g.harbor_world.play_now("dolphins")
	assert(g.harbor_world.quest.active, "Bay dolphins quest did not start")
	g.harbor_world.activate_scenery_only()
	assert(not g.harbor_world.quest.active, "HarborWorld.activate_scenery_only leaked active QuestKit props")
	# 45f. Paint Shop includes safari_jeep, moon_rover, space_shuttle & paints them
	g.paint_boats_tab = false
	g.garage(3)
	for nv in ["safari_jeep", "moon_rover", "space_shuttle"]:
		assert(g.cards.has(nv), "Paint Shop missing vehicle: %s" % [nv])
	g.pick("safari_jeep")
	g.surprise_paint()
	assert(g.draft.has("parts") and g.draft["parts"].size() > 0, "Safari Jeep has no paintable paint_ids")
	# 45g. Android back swipe in GP Museum -> GP Pick, ignored in GP Draft
	g.open_gp_museum()
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(g.stage == "gp_pick", "Back swipe from GP Museum did not return to GP Pick")
	g.open_gp_draft(true)
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(g.stage == "gp_draft", "Back swipe interrupted GP Draft mid-Cup")
	# 45h. Sticker Book Bay Slalom spawns police_boat & Paint Shop Drive! sends boats to Siren Bay
	g.play_sticker("bay", "slalom")
	assert(g.car.vehicle_type == "police_boat" and g.harbor_world.mission_type == "slalom", "Bay Slalom sticker did not launch Police Boat")
	g.garage(3)
	g.paint_boats_tab = true
	g.garage(3)
	g.pick("police_boat")
	g.drive_painted()
	assert(g.stage == "drive" and g.mode == 4 and g.harbor_world.visible, "Paint Shop Drive! on a boat did not launch Siren Bay")
	g.paint_boats_tab = false

	print("All 45 Siren City 4.3.1 regression checks PASSED!")
	g.clear()
	await create_timer(0.3).timeout
	quit()
