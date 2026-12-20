extends Node3D

var gates=[]
var whistle=AudioStreamPlayer.new()
var bell=AudioStreamPlayer.new()
var bell_cd=0.0
var previous_x=50.0
func build(toys):
	add_child(whistle)
	whistle.stream=load("res://audio/horns/06_train_whistle.wav")
	whistle.volume_db=-16
	add_child(bell)
	bell.stream=load("res://audio/horns/09_bike_bell.wav")
	bell.volume_db=-18
	for x in [-22,0,22]:
		var stand=Node3D.new()
		add_child(stand)
		stand.position=Vector3(x-3.35,1.5,28.5)
		toys.part(stand,Vector3(0,-.54,0),Vector3(.44,2,.44),"213252")
		var lamp=toys.part(stand,Vector3(0,.56,0),Vector3(.7,.7,.7),"ff3636",1)
		var glow:=OmniLight3D.new()
		glow.light_color=Color("ff3935")
		glow.omni_range=7.5
		glow.light_energy=4.5
		glow.visible=false
		glow.position=Vector3(0,0.8,0)
		stand.add_child(glow)
		var arm=Node3D.new()
		stand.add_child(arm)
		arm.rotation.z=1.46
		for i in 8:
			toys.part(arm,Vector3(.43+i*.82,0,0),Vector3(.83,.22,.27),"ef4644" if i%2 else "fff9dd")
		# Glowing road stop-bars north and south of tracks (shown while train approaches)
		var pad_n=toys.part(self,Vector3(x,0.08,27.2),Vector3(6.4,0.06,1.1),"ff424b")
		var pad_s=toys.part(self,Vector3(x,0.08,34.8),Vector3(6.4,0.06,1.1),"ff424b")
		pad_n.visible=false
		pad_s.visible=false
		gates.append([x,arm,lamp,glow,pad_n,pad_s,false])
func is_caution_zone(pos:Vector3)->bool:
	for gate in gates:
		if not gate[6]:continue
		if absf(pos.x-gate[0])<3.8 and pos.z>25.2 and pos.z<36.8:
			return true
	return false
func tick(dt,x,clock,car):
	bell_cd=maxf(0.0,bell_cd-dt)
	for gate in gates:
		var dist=x-gate[0]
		var approaching=dist<14 and dist> -19
		var was_approaching:bool=gate[6]
		gate[6]=approaching
		var near_car:bool=car.position.distance_to(Vector3(gate[0],0,31))<22
		if dist<=12 and previous_x-gate[0]>12 and near_car:
			whistle.play()
		if approaching and not was_approaching and near_car and bell_cd<=0.0:
			bell.play()
			bell_cd=1.8
		elif approaching and near_car and bell_cd<=0.0 and not bell.playing:
			bell.play()
			bell_cd=2.4
		gate[1].rotation.z=move_toward(gate[1].rotation.z,0 if approaching else 1.46,dt*2.0)
		var blink:bool=approaching and sin(clock*13)>0
		gate[2].visible=blink
		gate[3].visible=blink and near_car
		gate[4].visible=approaching
		gate[5].visible=approaching
	previous_x=x
