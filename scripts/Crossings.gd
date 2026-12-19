extends Node3D

var gates=[]
var whistle=AudioStreamPlayer.new()
var previous_x=50.0
func build(toys):
	add_child(whistle)
	whistle.stream=load("res://audio/horns/06_train_whistle.wav")
	whistle.volume_db=-16
	for x in [-22,0,22]:
		var stand=Node3D.new()
		add_child(stand)
		stand.position=Vector3(x-3.35,1.5,28.5)
		toys.part(stand,Vector3(0,-.54,0),Vector3(.44,2,.44),"213252")
		var lamp=toys.part(stand,Vector3(0,.56,0),Vector3(.7,.7,.7),"ff3636",1)
		var arm=Node3D.new()
		stand.add_child(arm)
		arm.rotation.z=1.46
		for i in 8:
			toys.part(arm,Vector3(.43+i*.82,0,0),Vector3(.83,.22,.27),"ef4644" if i%2 else "fff9dd")
		gates.append([x,arm,lamp])
func tick(dt,x,clock,car):
	for gate in gates:
		var dist=x-gate[0]
		var approaching=dist<12 and dist> -18
		if dist<=12 and previous_x-gate[0]>12 and car.position.distance_to(Vector3(gate[0],0,31))<18:
			whistle.play()
		gate[1].rotation.z=move_toward(gate[1].rotation.z,0 if approaching else 1.46,dt*1.8)
		gate[2].visible=approaching and sin(clock*13)>0
	previous_x=x
