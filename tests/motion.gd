extends SceneTree
func _initialize():go.call_deferred()
func go():
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	var g=current_scene
	g.patrol()
	var c=g.car
	var w=g.people[0][2]
	var start=w.pos
	c.toggle_siren()
	for n in 45:await physics_frame
	print("Yield ",start," -> ",w.pos," reaction ",w.alert)
	assert(w.heard and w.alert>0 and w.pos.distance_to(start)>1)
	assert(g.event_button.visible)
	assert(g.people[g.nearby][2]==w)
	g.do_event()
	assert(g.passengers.size()==1)
	c.toggle_siren()
	var walker=g.Walker.new(Vector3(0,0,-4),"👦",2)
	c.velocity=Vector3(0,0,-10)
	for i in 25:walker.tick(1.0/60,0,c,g.district)
	print("Dodge ",walker.pos)
	assert(abs(walker.pos.x)>1.2)
	for pos in [Vector3(11,0,3),Vector3(15.8,0,20)]:
		c.position=pos
		c.rotation.y=0
		c.kick=Vector3.ZERO
		c.velocity=Vector3.ZERO
		c.bump=0
		var key="ui_down" if pos.x==11 else "ui_up"
		Input.action_press(key)
		var bounced=false
		for tick in 75:
			await physics_frame
			if c.bump>0:bounced=true
		Input.action_release(key)
		print("collision ",pos," -> ",c.position," bounce ",bounced)
		assert(bounced and (c.position.z<9 if pos.x==11 else c.position.z>15))
	# A long isolated wall checks sliding and sustained contact.
	g.district.solid(Vector3(5,1,0),Vector3(1,3,24))
	c.position=Vector3(0,0,-5)
	c.velocity=Vector3.ZERO
	c.rotation.y=PI/4
	c.bump=0
	c.kick=Vector3.ZERO
	Input.action_press("ui_down")
	Input.action_press("ui_right")
	var hits=0
	for tick in 78:
		await physics_frame
		if c.kick.length()>0:hits+=1
		assert(c.position.x<3.0)
	Input.action_release("ui_down")
	Input.action_release("ui_right")
	print("Wall slide ",c.position," impacts ",hits)
	assert(c.position.z>2 and hits==1)
	g.clear()
	await create_timer(.4).timeout
	quit()
