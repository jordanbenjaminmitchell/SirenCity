extends SceneTree
func _initialize():go.call_deferred()
func go():
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	var g=current_scene
	var m=root.get_node("MusicManager")
	var v=root.get_node("VoiceManager")
	g.gm.profile.coop=true
	g.garage(2)
	g.pick("fire_truck")
	for i in 8:
		m.play_track(i)
		assert(m.player.playing and m.player.stream.loop_end>0)
	g.car.toggle_siren()
	assert(m.duck_sources.has("siren"))
	g.car.toggle_siren()
	assert(not m.duck_sources.has("siren"))
	g.mute_voice()
	assert(v.muted)
	g.toggle_music()
	assert(not m.player.playing and not m.enabled)
	g.toggle_music()
	g.car.steering=true
	var touch=InputEventScreenTouch.new()
	touch.index=1
	touch.position=Vector2(93,605)
	touch.pressed=true
	g._input(touch)
	assert(g.car.siren_active and g.car.steering)
	g.car.position=g.ball_pos-Vector3.UP*1.1
	g.drive_tick(.05)
	assert(g.ball_vel.length()>0)
	for t in g.gm.VEHICLE_CATALOG:
		if t in ["police_car","ambulance"]:continue
		g.open_swap()
		g.swap_to(t)
		if t=="mail_truck":
			for i in 3:
				g.car.next_signal()
				assert(g.car.tones[g.car.channel].playing)
			g.car.toggle_siren()
			for i in 16:g.toybox.trigger_equipment()
			assert(g.toybox.dumped_piles.size()==14)
			print("Mail truck signals and parcels passed")
		g.drive_tick(1.6)
		g.car.position=g.target
		g.drive_tick(.1)
		assert(g.event_button.visible)
		g.do_event()
		g.drive_tick(.4)
		assert(not g.active)
		g.drive_tick(9.7)
		assert(g.active)
		await process_frame
	g.open_swap()
	g.swap_to("ambulance")
	g.drive_tick(.1)
	assert(g.is_job_ready())
	var healed=g.gm.profile.get("healed",0)
	g.on_unified_action()
	assert(g.passengers.size()==1 and g.target==g.HOSPITAL)
	g.car.position=g.HOSPITAL
	g.drive_tick(.1)
	assert(g.gm.profile.healed==healed+1)
	g.drive_tick(2.2)
	assert(g.passengers.is_empty())
	g.settings()
	g.toggle_setting("eco")
	assert(Engine.max_fps==30)
	print("All tracks, ducking, mute, co-op, ball, 13 jobs, swap, power passed")
	g.clear()
	m.player.stop()
	await create_timer(.6).timeout
	quit()
