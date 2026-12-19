extends Node3D
var toys=preload("res://scripts/Toys.gd").new()
var flames=[]
var drops=[]
var boxes=[]
var fire=false
var lifting=false
func _ready():
	for i in 7:
		var n=toys.part(self,Vector3(cos(i*2.4)*.85,1,sin(i*2.4)*.6),Vector3.ONE,"ff6227" if i%2==0 else "ffc243",1)
		flames.append(n)
	for i in 13:drops.append(toys.part(self,Vector3.ZERO,Vector3.ONE*.34,"46cfff",1))
	for i in 3:
		var box=Node3D.new()
		add_child(box)
		boxes.append(box)
		toys.part(box,Vector3.ZERO,Vector3(1.18,1,1),"b76b32")
		for j in [-1,1]:toys.part(box,Vector3(j*.39,0,0),Vector3(.13,1.04,1.05),"ffce78")
func refresh(t,center,vehicle,clock,fx,active):
	position=center
	fire=t in ["fire_helicopter","fire_truck"]
	lifting=t in ["crane","skycrane_helicopter","dump_truck","excavator"]
	visible=(active or fx>0) and (fire or lifting)
	if not visible:return
	var p=1.0-fx/1.65 if fx>0 else 0.0
	for i in flames.size():
		var n=flames[i]
		n.visible=fire
		var h=1.6+.9*sin(clock*6+i)+.45*sin(i)
		n.scale=Vector3(.96,h,1.0)*maxf(.01,1-p)
		n.position.y=n.scale.y*.49
	for i in drops.size():
		var q=p*1.85-i*.064
		drops[i].visible=fire and q>0 and q<1
		drops[i].position=(vehicle-center+Vector3.UP*2).lerp(Vector3.ZERO,q)+Vector3(.22*sin(i),sin(PI*q)*3,0)
	for i in boxes.size():
		var b=boxes[i]
		b.visible=lifting
		b.position=Vector3((i-1)*1.21,.55+(4*p if t.contains("crane") else 2*sin(p*PI)),0)
		b.scale=Vector3.ONE*maxf(.01,1-p*.8)
