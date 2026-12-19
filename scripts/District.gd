extends Node3D
var toys=preload("res://scripts/Toys.gd").new()
var blocks=[]
var batches={}
var geometry={}
var window_batches=[]
var night_window_mat:StandardMaterial3D
var traffic=[]
var citizens=[]
var train_body
var game
const cream="fff2ce"
const navy="223956"
func piece(pos,size,c,kind=0):
	if not batches.has(kind):batches[kind]=[]
	batches[kind].append([Transform3D(Basis.from_scale(size),pos),Color(c)])
func solid(pos,size,parent=self,layer=1,add_to_blocks=true):
	var body=StaticBody3D.new()
	body.collision_layer=layer
	body.collision_mask=0
	parent.add_child(body)
	body.position=pos
	var hit=CollisionShape3D.new()
	body.add_child(hit)
	hit.shape=BoxShape3D.new()
	hit.shape.size=size
	if parent==self and add_to_blocks:blocks.append(Rect2(Vector2(pos.x-size.x/2,pos.z-size.z/2),Vector2(size.x,size.z)))
	return body
func solid_cyl(pos,radius,height,parent=self,layer=1,add_to_blocks=true):
	var body=StaticBody3D.new()
	body.collision_layer=layer
	body.collision_mask=0
	parent.add_child(body)
	body.position=pos
	var hit=CollisionShape3D.new()
	body.add_child(hit)
	var shape=CylinderShape3D.new()
	shape.radius=radius
	shape.height=height
	hit.shape=shape
	if parent==self and add_to_blocks:blocks.append(Rect2(Vector2(pos.x-radius,pos.z-radius),Vector2(radius*2.0,radius*2.0)))
	return body
func resolve_circle(pos:Vector3,vel:Vector3,radius:float)->Array:
	var p:Vector3=pos
	var v:Vector3=vel
	for rect:Rect2 in blocks:
		var cx:float=clampf(p.x,rect.position.x,rect.end.x)
		var cz:float=clampf(p.z,rect.position.y,rect.end.y)
		var dx:float=p.x-cx
		var dz:float=p.z-cz
		var d2:float=dx*dx+dz*dz
		if d2<radius*radius:
			var nx:float=0.0
			var nz:float=0.0
			var push:float=0.0
			if d2>0.00001:
				var d:float=sqrt(d2)
				nx=dx/d
				nz=dz/d
				push=radius-d
			else:
				var left:float=p.x-rect.position.x
				var right:float=rect.end.x-p.x
				var top:float=p.z-rect.position.y
				var bottom:float=rect.end.y-p.z
				var m:float=minf(minf(left,right),minf(top,bottom))
				if m==left:nx=-1.0;push=left+radius
				elif m==right:nx=1.0;push=right+radius
				elif m==top:nz=-1.0;push=top+radius
				else:nz=1.0;push=bottom+radius
			p.x+=nx*push
			p.z+=nz*push
			var vn:float=v.x*nx+v.z*nz
			if vn<0.0:
				v.x-=1.6*vn*nx
				v.z-=1.6*vn*nz
	return [p,v]
func valid(p,pad=2.25):
	for rect in blocks:
		if rect.grow(pad).has_point(Vector2(p.x,p.z)):return false
	return abs(p.x)<130 and abs(p.z)<130
func safe(p,pad=2.25):
	if valid(p,pad):return p
	for radius in range(1,20):
		for i in 24:
			var q=p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/24)*radius
			if valid(q,pad):return q
	return Vector3.ZERO
func tree(x,z,h):
	var base=Vector3(x,0,z)
	solid(base+Vector3.UP,Vector3(0.7,2,0.7))
	piece(base+Vector3.UP,Vector3(.58,2,.58),"905337",2)
	piece(base+Vector3.UP*(h-.7),Vector3(2.95,2.64,2.95),"158568",1)
	piece(base+Vector3(-.17,h+.18,0),Vector3(2.3,2.42,2.3),"46b965",1)
	piece(base+Vector3(.22,h+.92,0),Vector3(1.5,1.23,1.55),"97d555",1)
func house(x,z,i):
	var p=Vector3(x,0,z)
	var color=["ff785e","39a7ce","f8b84c","ad88db","39bca9","f497b2"][i%6]
	var h=3.7+(i%3)*.55
	solid(p+Vector3.UP*2,Vector3(7.5,5,6.6))
	piece(p+Vector3.UP*h*.5,Vector3(7.4,h,6.4),color)
	piece(p+Vector3.UP*.3,Vector3(7.54,.56,6.48),cream)
	piece(p+Vector3.UP*h,Vector3(7.92,.39,6.98),cream)
	piece(p+Vector3.UP*(h+.32),Vector3(7.5,.33,6.6),"3b5377")
	piece(p+Vector3(-2,h+.7,-1.3),Vector3(1.65,.6,1.5),"9ab4c9")
	for side in [-1,1]:
		for dx in [-2.55,2.55]:
			piece(p+Vector3(dx,2.1,side*3.23),Vector3(1.71,1.85,.14),cream)
			piece(p+Vector3(dx,2.1,side*3.32),Vector3(1.39,1.5,.09),"285a86")
			piece(p+Vector3(dx,2.4,side*3.38),Vector3(1.29,.61,.05),"84d3ef")
		for dz in [-1.65,0,1.65]:
			piece(p+Vector3(side*3.72,2.1,dz),Vector3(.13,1.6,1.25),navy)
			piece(p+Vector3(side*3.81,2.35,dz),Vector3(.05,.84,1.04),"a2e5ff")
		piece(p+Vector3(0,1.26,side*3.24),Vector3(2.3,2.45,.2),navy)
		for j in 7:
			piece(p+Vector3((j-3)*.44,2.87,side*3.52),Vector3(.44,.29,.92),cream if j%2==0 else "ff5652")
		if i==9:
			for j in 5:piece(p+Vector3((j-2)*.45,1.32,side*3.38),Vector3(.1,2.4,.1),"b0c7d8")
	for side in [-1,1]:
		for dx in [-2.55,2.55]:
			window_batches.append(Transform3D(Basis.from_scale(Vector3(1.36,1.46,0.12)),p+Vector3(dx,2.1,side*3.36)))
	if i==0:
		piece(p+Vector3(2.2,h+1.35,-1.2),Vector3(1.4,2.1,1.4),"ef4444")
		piece(p+Vector3(2.2,h+2.55,-1.2),Vector3(0.75,0.55,0.75),"ffd440",2)
	elif i==2:
		piece(p+Vector3(0,h+0.55,0),Vector3(4.6,0.14,4.6),"ffffff",2)
		piece(p+Vector3(0,h+0.64,0),Vector3(3.9,0.12,3.9),"3b5377",2)
		piece(p+Vector3(-0.7,h+0.72,0),Vector3(0.32,0.08,1.8),"ffffff")
		piece(p+Vector3(0.7,h+0.72,0),Vector3(0.32,0.08,1.8),"ffffff")
		piece(p+Vector3(0,h+0.72,0),Vector3(1.4,0.08,0.32),"ffffff")
	_build_specialty_trim(p, h, i)
	var sign=Label3D.new()
	add_child(sign)
	sign.text=["FIRE","CAFÉ","CLINIC","BANK","SHOP","BAKERY","SCHOOL","GARAGE","CITY","JAIL"][i%10]
	sign.font_size=60
	sign.outline_size=18
	sign.outline_modulate=Color(navy)
	sign.pixel_size=.022
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.position=p+Vector3(0,h+.93,1.25)
func parked(x,z,i):
	var p=Vector3(x,0,z)
	var c=["ff6279","ffd052","52c6da","976be5"][i%4]
	solid(p+Vector3.UP,Vector3(2.1,2,3.95))
	piece(p+Vector3.UP*.73,Vector3(1.95,.78,3.9),c)
	piece(p+Vector3.UP*1.45,Vector3(1.7,.75,2.4),"305171")
	piece(p+Vector3.UP*1.88,Vector3(1.77,.16,2.11),c)
	for side in [-1,1]:
		for j in [-1,1]:
			piece(p+Vector3(side*.94,.47,j*1.22),Vector3(.44,.92,.94),navy,1)
			piece(p+Vector3(side*.61,.81,j*1.96),Vector3(.46,.23,.1),cream if j>0 else "bd2342")
func build(g):
	game=g
	for i in 4:
		var x=11 if i%2 else -11
		var z=11 if i>=2 else -11
		piece(Vector3(x,.025,z),Vector3(15,.08,15),"cbd9ce")
		piece(Vector3(x,.086,z),Vector3(12,.06,12),"86cb80")
		house(x,z,i)
		tree(x-4.9,z+3.9,2.7)
		tree(x+4.9,z-3.9,3.1)
		parked(x+4.8,z+1,i)
		for n in 7:
			piece(Vector3(x-3+n,.38,z-4.8),Vector3(1.18,.78,.92),"389462",1)
			piece(Vector3(x-3+n,.76,z-4.8),Vector3(.32,.3,.32),"ffe582" if n%2 else "ff7294",1)
	for k in [-1,1]:
		solid(Vector3(134*k,2,0),Vector3(2,10,270),self,16,false)
		solid(Vector3(0,2,134*k),Vector3(270,10,2),self,16,false)
		for z in ([-30,-11,11] if k==-1 else [-30,-11]):
			house(k*33,z,4+int(abs(z))%5)
		for x in [-28,-11,11,28]:
			tree(x,k*27,3)
		for x in [-22,0,22]:
			for j in [-1,1]:
				piece(Vector3(x+3.32*j,.074,k*20),Vector3(.1,.02,40),"eaf3ed")
				piece(Vector3(k*20,.075,x+3.32*j),Vector3(40,.02,.1),"eaf3ed")
	house(22,-35,9)
	for x in [-35,-13,9,31]:
		for z in [-38,38]:solid(Vector3(x,1.6,z),Vector3(7.2,3.4,4.2))
	for k in [-1,1]:solid(Vector3(-22+k*2.75,1.8,12),Vector3(.95,3.6,1.55))
	for n in 32:
		var z=-32+n*2
		if abs(z)<4 or abs(abs(z)-22)<4:continue
		piece(Vector3(-4.04,.09,z),Vector3(.98,.14,1.98),"dedccb")
		piece(Vector3(4.04,.09,z),Vector3(.98,.14,1.98),"dedccb")
	for kind in batches:
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		var mesh
		if kind==0:mesh=BoxMesh.new()
		elif kind==1:
			mesh=SphereMesh.new()
			mesh.radial_segments=12
			mesh.rings=6
		else:
			mesh=CylinderMesh.new()
			mesh.height=1
			mesh.radial_segments=10
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mesh.material=mat
		mm.mesh=mesh
		mm.instance_count=batches[kind].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j,batches[kind][j][0])
			mm.set_instance_color(j,batches[kind][j][1])
		node.multimesh=mm
		add_child(node)
	batches.clear()
	if not window_batches.is_empty():
		var w_node=MultiMeshInstance3D.new()
		var w_mm=MultiMesh.new()
		w_mm.transform_format=MultiMesh.TRANSFORM_3D
		var w_mesh=BoxMesh.new()
		night_window_mat=StandardMaterial3D.new()
		night_window_mat.albedo_color=Color("ffe894")
		night_window_mat.emission_enabled=true
		night_window_mat.emission=Color("ffd866")
		night_window_mat.emission_energy_multiplier=1.6
		w_mesh.material=night_window_mat
		w_mm.mesh=w_mesh
		w_mm.instance_count=window_batches.size()
		for j in w_mm.instance_count:
			w_mm.set_instance_transform(j,window_batches[j])
		w_node.multimesh=w_mm
		w_node.name="NightWindows"
		w_node.visible=false
		add_child(w_node)
		window_batches.clear()
func set_night(on:bool):
	if has_node("NightWindows"):
		get_node("NightWindows").visible=on

var grid=AStarGrid2D.new()
var old_from=Vector2i(99,99)
var old_to=Vector2i(99,99)
var route=[]
func roads():
	grid.region=Rect2i(-132,-132,265,265)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for rect in blocks:
		var r=rect.grow(1.95)
		for x in range(maxi(-132,ceili(r.position.x)),mini(133,ceili(r.end.x))):
			for z in range(maxi(-132,ceili(r.position.y)),mini(133,ceili(r.end.y))):
				grid.set_point_solid(Vector2i(x,z))
func road(p):
	var a=Vector2i(roundi(p.x),roundi(p.z)).clamp(Vector2i(-132,-132),Vector2i(132,132))
	if not grid.is_point_solid(a):return a
	for r in range(1,9):
		for i in range(-r,r+1):
			for offset in [Vector2i(i,r),Vector2i(i,-r),Vector2i(-r,i),Vector2i(r,i)]:
				if grid.is_in_boundsv(a+offset) and not grid.is_point_solid(a+offset):return a+offset
	return Vector2i.ZERO
func directions(start,finish):
	var a=road(start)
	var b=road(finish)
	if a!=old_from or b!=old_to:
		route=grid.get_id_path(a,b)
		old_from=a
		old_to=b
	return route
func traffic_init():
	for i in 2:
		var body=CharacterBody3D.new()
		body.collision_layer=4
		body.collision_mask=1|2|4
		add_child(body)
		body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(2.05,1.8,3.96)
		shape.position.y=1
		body.add_child(shape)
		toys.truck(body,"police_car",{"body":"ee6161" if i==0 else "27b894","trim":"fff6d4"})
		for n in body.get_children():
			if n is MeshInstance3D and n.position.y>1.69:n.hide()
		var dir=1 if i==0 else -1
		body.position=Vector3(-dir*30,0,dir*1.95)
		body.rotation.y=dir*PI/2
		traffic.append([body,dir,4.0])
func traffic_tick(dt,player):
	for a in traffic:
		var car=a[0]
		var dir=a[1]
		var base_z=dir*1.95
		var yielding=player.siren_active and not player.flight and player.position.distance_to(car.position)<14.0
		var target_z=base_z+(dir*0.75 if yielding else 0.0)
		car.move_and_collide(Vector3(0,0,(target_z-car.position.z)*minf(1.0,dt*4.5)))
		a[2]=move_toward(a[2],0.0 if yielding else 4.0,dt*(10 if yielding else 3))
		var advance=(player.position.x-car.position.x)*dir
		if not player.flight and abs(player.position.z-car.position.z)<3.35 and advance>=-1 and advance<6:continue
		if car.position.x*dir>39:
			if not player.flight and player.position.distance_to(Vector3(-dir*39,0,car.position.z))<8.5:continue
			car.position.x=-dir*39
			car.reset_physics_interpolation()
		car.move_and_collide(Vector3(dir*dt*a[2],0,0))

func _build_specialty_trim(p:Vector3, h:float, i:int)->void:
	match i%10:
		0:
			piece(p+Vector3(-2.4,h+1.2,-1.6),Vector3(1.2,2.4,1.2),"dc2626")
			piece(p+Vector3(0,h+0.55,0),Vector3(4.2,0.55,3.2),"fff7db")
		1:
			piece(p+Vector3(0,2.55,3.75),Vector3(5.6,0.35,1.3),"f59e0b")
		2:
			piece(p+Vector3(0,h+0.45,0),Vector3(5.0,0.22,5.0),"ffffff",2)
			piece(p+Vector3(0,h+0.62,0),Vector3(2.2,0.16,0.7),"ef4444")
			piece(p+Vector3(0,h+0.62,0),Vector3(0.7,0.16,2.2),"ef4444")
		3:
			for k in [-2.2,-0.75,0.75,2.2]:
				piece(p+Vector3(k,1.9,3.45),Vector3(0.55,3.8,0.55),"e2e8f0",2)
		5:
			piece(p+Vector3(2.5,h+1.1,1.4),Vector3(1.1,2.2,1.1),"d97706")
		6:
			piece(p+Vector3(0,h+1.4,0),Vector3(2.8,2.8,2.8),"facc15")
		8:
			piece(p+Vector3(0,h+1.2,0),Vector3(3.6,2.2,3.6),"38bdf8",1)
		9:
			piece(p+Vector3(2.8,h+1.5,-2.0),Vector3(1.6,3.0,1.6),"334155")
