extends SceneTree
var g
func _initialize():go.call_deferred()
func press(p,down=true):
	var e=InputEventMouseButton.new()
	e.position=p
	e.button_index=1
	e.pressed=down
	g._unhandled_input(e)
func drag(p):
	var e=InputEventMouseMotion.new()
	e.position=p
	g._unhandled_input(e)
func tap(p):
	press(p)
	press(p,false)
func go():
	root.size=Vector2i(1280,720)
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	g=current_scene
	var gm=g.gm
	var names={}
	for hold in [false,true]:
		gm.profile.hold=hold
		for s in gm.all_scenarios:
			g.garage(int(s.mode=="construction"))
			g.start_chosen_mission(int(s.id))
			assert(g.stage=="drive" and g.car.vehicle_type==s.vehicle_type)
			assert(not g.district.directions(Vector3.ZERO,g.target).is_empty())
			assert(g.district.directions(Vector3.ZERO,g.target).back()==g.district.road(g.target))
			assert(g.district.road(g.target).distance_to(Vector2i(g.target.x,g.target.z))<4)
			g.car.position=g.target
			g._process(.01)
			assert(g.stage=="action")
			names[g.task]=1
			if hold:
				g.start_action()
				g._process(1.2)
				g.stop_action()
				g._process(.3)
				assert(g.progress<.5)
				g.start_action()
				g._process(1.4)
			elif g.task=="pattern":
				for i in g.pattern:tap(Vector2(436+204*i,610))
			elif g.task=="memory_peek":
				g.toggle_action()
				g.start_action()
				g._process(1.3)
				g.toggle_action()
				for i in 4:
					if not i in g.hits:tap(g.path_points[i])
			elif g.task=="scrub":
				press(Vector2(440,350))
				for i in 6:drag(Vector2(830 if i%2==0 else 440,350))
			elif g.task=="traffic_wave":
				for i in 4:tap(Vector2(640,435))
			elif g.task=="spin_crank":
				press(Vector2(739,340))
				for i in 48:drag(Vector2(640,340)+Vector2.RIGHT.rotated(i*PI/6)*99)
			elif g.task=="pump":
				for i in 6:tap(Vector2(640,350))
			elif g.task in ["pop_bubbles","catch_drop","count_tap"]:
				for a in g.path_points:tap(a)
			elif g.tokens.size():
				for i in 3:
					press(g.tokens[i])
					drag(g.docks[i])
					press(g.docks[i],false)
			else:
				press(g.path_points[0])
				for a in g.path_points:drag(a)
				press(Vector2.ZERO,false)
			if g.stage!="win":print("FAIL ",s.id,g.task,g.progress)
			assert(g.stage=="win")
			await process_frame
		print("105 missions complete, hold=",hold)
	print(names.size()," mechanics ",names.keys())
	g.patrol()
	g.drive_tick(.1)
	assert(g.event_button.visible)
	g.do_event()
	assert(g.passengers.size()==1)
	var old=gm.profile.jail
	g.car.position=g.JAIL
	g.drive_tick(.1)
	assert(gm.profile.jail==old+1)
	g.drive_tick(2.25)
	assert(g.passengers.is_empty())
	print("Patrol OK")
	g.clear()
	await create_timer(.5).timeout
	quit()
