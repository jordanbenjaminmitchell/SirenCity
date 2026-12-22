extends Node3D
const ModelKit = preload("res://scripts/ModelKit.gd")
var toys=preload("res://scripts/Toys.gd").new()
const COMM_MODELS:Array=["comm_a.glb","comm_b.glb","comm_c.glb","comm_d.glb","comm_e.glb","comm_f.glb","comm_g.glb","comm_h.glb","comm_i.glb","comm_l.glb"]
const CAR_MODELS:Array=["car_sedan.glb","car_suv.glb","car_taxi.glb","car_hatch.glb"]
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
const stone="cfd8e3"
const shadow_skirt="3a5244"

func piece(pos,size,c,kind=0):
	if not batches.has(kind):batches[kind]=[]
	batches[kind].append([Transform3D(Basis.from_scale(size),pos),Color(c)])

func piece_rot(pos,size,rot_y,c,kind=0):
	if not batches.has(kind):batches[kind]=[]
	batches[kind].append([Transform3D(Basis(Vector3.UP,rot_y)*Basis.from_scale(size),pos),Color(c)])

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

# 8-sided chamfered building collider (45-deg beveled corners let vehicles glide smoothly around corners!)
func solid_building(pos:Vector3,size:Vector3,bevel:float=0.85,parent=self,layer:int=1,add_to_blocks:bool=true):
	var body:=StaticBody3D.new()
	body.collision_layer=layer
	body.collision_mask=0
	parent.add_child(body)
	body.position=pos
	var hit:=CollisionShape3D.new()
	body.add_child(hit)
	var hx:float=size.x*0.5
	var hy:float=size.y*0.5
	var hz:float=size.z*0.5
	var b:float=minf(bevel,minf(hx,hz)*0.35)
	var pts:=PackedVector3Array()
	for y in [-hy,hy]:
		pts.append(Vector3(-hx+b,y,-hz))
		pts.append(Vector3(hx-b,y,-hz))
		pts.append(Vector3(hx,y,-hz+b))
		pts.append(Vector3(hx,y,hz-b))
		pts.append(Vector3(hx-b,y,hz))
		pts.append(Vector3(-hx+b,y,hz))
		pts.append(Vector3(-hx,y,hz-b))
		pts.append(Vector3(-hx,y,-hz+b))
	var shape:=ConvexPolygonShape3D.new()
	shape.points=pts
	hit.shape=shape
	if parent==self and add_to_blocks:
		blocks.append(Rect2(Vector2(pos.x-hx,pos.z-hz),Vector2(size.x,size.z)))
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

# Buildings near a point, looked up from a coarse grid instead of checking the whole city every time
const NEAR_CELL:=12.0
const NEAR_PAD:=4.0
var near_grid:Dictionary={}
var near_count:int=-1
func _blocks_near(p:Vector3,pad:float)->Array:
	if pad>NEAR_PAD:return blocks
	if near_count!=blocks.size():
		near_count=blocks.size()
		near_grid.clear()
		for rect:Rect2 in blocks:
			var r:=rect.grow(NEAR_PAD)
			for gx in range(floori(r.position.x/NEAR_CELL),floori(r.end.x/NEAR_CELL)+1):
				for gz in range(floori(r.position.y/NEAR_CELL),floori(r.end.y/NEAR_CELL)+1):
					var key:=Vector2i(gx,gz)
					if not near_grid.has(key):near_grid[key]=[]
					near_grid[key].append(rect)
	return near_grid.get(Vector2i(floori(p.x/NEAR_CELL),floori(p.z/NEAR_CELL)),[])

func resolve_circle(pos:Vector3,vel:Vector3,radius:float)->Array:
	var p:Vector3=pos
	var v:Vector3=vel
	for rect:Rect2 in _blocks_near(pos,radius):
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
	for rect in _blocks_near(p,pad):
		if rect.grow(pad).has_point(Vector2(p.x,p.z)):return false
	return p.x>-42.5 and p.x<130.5 and p.z>-42.5 and p.z<130.5

func safe(p,pad=2.25):
	if valid(p,pad):return p
	for radius in range(1,20):
		for i in 24:
			var q=p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/24)*radius
			if valid(q,pad):return q
	return Vector3.ZERO

func tree(x,z,h):
	var base=Vector3(x,0,z)
	solid_cyl(base+Vector3.UP,0.45,2.0)
	piece(base+Vector3.UP*.05,Vector3(1.65,0.05,1.65),shadow_skirt,2)
	var t_file:String="tree_oak.glb" if (int(absf(x+z))%2==0) else "tree_detailed.glb"
	if ModelKit.place(self,t_file,base,Vector3(3.5,maxf(4.2,h*1.6),3.5),fposmod(x*0.7+z*0.3,TAU))==null:
		piece(base+Vector3.UP,Vector3(.58,2,.58),"905337",2)
		piece(base+Vector3.UP*(h-.7),Vector3(2.95,2.64,2.95),"158568",1)
		piece(base+Vector3(-.17,h+.18,0),Vector3(2.3,2.42,2.3),"46b965",1)
		piece(base+Vector3(.22,h+.92,0),Vector3(1.5,1.23,1.55),"97d555",1)

func house(x,z,i):
	var p=Vector3(x,0,z)
	var style:int=i%10
	var h:float=6.2 if style in [0,2,3,6,8] else 5.4

	# Chamfered 8-sided building collider matching the sculpted GLB footprint
	solid_building(p+Vector3.UP*2.5,Vector3(7.5,5.0,6.6),0.85)

	# Soft ground shadow skirt & stone sidewalk curb pad
	piece(p+Vector3.UP*0.04,Vector3(8.1,0.05,7.2),shadow_skirt)
	var glb_name:String=COMM_MODELS[style]
	var yaw:float=0.0 if z>=0 else PI
	var placed:Node3D=ModelKit.place(self,glb_name,p,Vector3(7.35,8.2,6.45),yaw,true)
	if placed==null:
		piece(p+Vector3.UP*2.2,Vector3(7.2,4.4,6.2),"e65c4f")
	else:
		# Storybook architectural dressing: stone plinth, striped porch awning, flower boxes,
		# stepping stones, brick chimney & warm glowing porch lanterns!
		var fz:float=3.35 if z>=0 else -3.35
		var sgn:float=1.0 if z>=0 else -1.0
		var awning_cols:Array=["ef4444","0ea5e9","f59e0b","10b981","ec4899"]
		var acol:String=awning_cols[style%awning_cols.size()]
		# Stone porch plinth + 2 entry steps + stepping stone path
		piece(p+Vector3(0,0.12,fz+sgn*0.35),Vector3(3.2,0.24,1.15),"d6cfc2")
		piece(p+Vector3(0,0.06,fz+sgn*1.12),Vector3(1.8,0.10,0.62),"e7e1d5")
		# Striped canopy awning projecting cleanly above front door
		for ai in 5:
			piece(p+Vector3(-1.32+float(ai)*0.66,2.45,fz+sgn*0.42),Vector3(0.64,0.16,0.92),acol if ai%2==0 else "fff8e7")
		# Blooming terracotta window flower boxes on both sides of door
		for dx in [-2.15,2.15]:
			piece(p+Vector3(dx,1.12,fz+sgn*0.24),Vector3(1.38,0.34,0.44),"b86b43")
			piece(p+Vector3(dx,1.34,fz+sgn*0.24),Vector3(1.24,0.26,0.36),"3ca363",1)
			piece(p+Vector3(dx-0.32,1.46,fz+sgn*0.28),Vector3(0.22,0.22,0.22),"ffd440",1)
			piece(p+Vector3(dx+0.32,1.46,fz+sgn*0.28),Vector3(0.22,0.22,0.22),"ff5978",1)
			# Warm glowing night porch lanterns + illuminated upper windows
			window_batches.append(Transform3D(Basis.from_scale(Vector3(0.32,0.38,0.32)),p+Vector3(dx*0.62,2.1,fz+sgn*0.22)))
			window_batches.append(Transform3D(Basis.from_scale(Vector3(0.95,0.82,0.14)),p+Vector3(dx,3.25,fz)))
		# Cozy brick chimney + cap on roof flank
		piece(p+Vector3(2.35,h+0.45,-1.55*sgn),Vector3(0.95,1.55,0.95),"a64b3a")
		piece(p+Vector3(2.35,h+1.26,-1.55*sgn),Vector3(1.15,0.16,1.15),"d6cfc2")
		_build_specialty_trim(p,h,style)

	var sign=Label3D.new()
	add_child(sign)
	sign.text=["FIRE","CAFÉ","CLINIC","BANK","SHOP","BAKERY","SCHOOL","GARAGE","CITY","JAIL"][style]
	sign.font_size=60
	sign.outline_size=18
	sign.outline_modulate=Color(navy)
	sign.pixel_size=.022
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.position=p+Vector3(0,h+2.35,0.8)

func parked(x,z,i):
	var p=Vector3(x,0,z)
	solid_building(p+Vector3.UP,Vector3(2.1,2,3.95),0.45)
	piece(p+Vector3.UP*0.04,Vector3(2.2,0.04,4.0),shadow_skirt)
	if ModelKit.place(self,CAR_MODELS[i%CAR_MODELS.size()],p,Vector3(1.95,1.85,3.85),0.0 if i%2==0 else PI,true)==null:
		var c=["ff6279","ffd052","52c6da","976be5"][i%4]
		piece(p+Vector3.UP*.73,Vector3(1.95,.78,3.9),c)

func build(g):
	game=g
	for i in 4:
		var x=11 if i%2 else -11
		var z=11 if i>=2 else -11
		piece(Vector3(x,.03,z),Vector3(15.2,.1,15.2),"dfe7e0")
		# Warm raised sidewalk curb border framing each Downtown block
		for s in [-1,1]:
			piece(Vector3(x,.09,z+s*7.48),Vector3(15.2,.14,.28),"e8efe9")
			piece(Vector3(x+s*7.48,.09,z),Vector3(.28,.14,15.2),"e8efe9")
		piece(Vector3(x,.086,z),Vector3(12,.06,12),"86cb80")
		house(x,z,i)
		# Place yard trees on open left edge (eliminates U-shaped trap behind parked car!)
		tree(x-5.2,z+3.4,2.8)
		tree(x-5.2,z-3.4,3.1)
		parked(x+4.8,z+1,i)
		for n in 7:
			piece(Vector3(x-3+n,.38,z-4.8),Vector3(1.18,.78,.92),"389462",1)
			piece(Vector3(x-3+n,.76,z-4.8),Vector3(.32,.3,.32),"ffe582" if n%2 else "ff7294",1)
	# 2x2 Compact Super-City World Boundaries ([-44..+134] x [-44..+134])
	solid(Vector3(-44,2,45),Vector3(2,10,180),self,16,false)
	solid(Vector3(134,2,45),Vector3(2,10,180),self,16,false)
	solid(Vector3(45,2,-44),Vector3(180,10,2),self,16,false)
	solid(Vector3(45,2,134),Vector3(180,10,2),self,16,false)
	for k in [-1,1]:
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
		for z in [-38,38]:solid_building(Vector3(x,1.6,z),Vector3(7.2,3.4,4.2),0.7)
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
		var mesh=make_batch_mesh(kind)
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=0.78
		if mesh is PrimitiveMesh:
			mesh.material=mat
		elif mesh is ArrayMesh and mesh.get_surface_count()>0:
			mesh.surface_set_material(0,mat)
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

func make_batch_mesh(kind:int)->Mesh:
	if kind==0:
		return BoxMesh.new()
	if kind==1:
		var s:=SphereMesh.new()
		s.radial_segments=12
		s.rings=6
		return s
	if kind==2:
		var c:=CylinderMesh.new()
		c.height=1.0
		c.radial_segments=10
		return c
	if kind==3:
		var pr:=PrismMesh.new()
		pr.left_to_right=0.5
		pr.size=Vector3(1.0,1.0,1.0)
		return pr
	# kind==4: 4-sided hip/pyramid roof mesh
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex:=Vector3(0.0,0.5,0.0)
	var bl:=Vector3(-0.5,-0.5,0.5)
	var br:=Vector3(0.5,-0.5,0.5)
	var fr:=Vector3(0.5,-0.5,-0.5)
	var fl:=Vector3(-0.5,-0.5,-0.5)
	var tris:Array=[[apex,br,bl],[apex,fr,br],[apex,fl,fr],[apex,bl,fl],[bl,br,fr],[bl,fr,fl]]
	for tri in tris:
		var n:Vector3=(tri[1]-tri[0]).cross(tri[2]-tri[0]).normalized()
		for v in tri:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

func set_night(on:bool):
	if has_node("NightWindows"):
		get_node("NightWindows").visible=on
	if game!=null and game.get("streetscape")!=null:
		game.streetscape.set_night(on)

# Fast 2m A* Grid (4x fewer cells = 6-8x faster on Android, returning exact world-meter Vector2i!)
var grid=AStarGrid2D.new()
var old_from=Vector2i(999,999)
var old_to=Vector2i(999,999)
var route=[]
var route_cd:float=0.0
const CELL_STEP:int=2
const GRID_HALF:int=66

func roads():
	grid.region=Rect2i(-GRID_HALF,-GRID_HALF,GRID_HALF*2+1,GRID_HALF*2+1)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for rect:Rect2 in blocks:
		var r:Rect2=rect.grow(1.95)
		var x0:int=maxi(-GRID_HALF,floori(r.position.x/float(CELL_STEP)))
		var x1:int=mini(GRID_HALF,ceili(r.end.x/float(CELL_STEP)))
		var z0:int=maxi(-GRID_HALF,floori(r.position.y/float(CELL_STEP)))
		var z1:int=mini(GRID_HALF,ceili(r.end.y/float(CELL_STEP)))
		for gx in range(x0,x1+1):
			for gz in range(z0,z1+1):
				var wx:float=float(gx*CELL_STEP)
				var wz:float=float(gz*CELL_STEP)
				if r.has_point(Vector2(wx,wz)):
					grid.set_point_solid(Vector2i(gx,gz))

func _road_cell(p:Vector3)->Vector2i:
	var a:=Vector2i(roundi(p.x/float(CELL_STEP)),roundi(p.z/float(CELL_STEP))).clamp(Vector2i(-GRID_HALF,-GRID_HALF),Vector2i(GRID_HALF,GRID_HALF))
	if not grid.is_point_solid(a):return a
	for r in range(1,6):
		for i in range(-r,r+1):
			for offset in [Vector2i(i,r),Vector2i(i,-r),Vector2i(-r,i),Vector2i(r,i)]:
				if grid.is_in_boundsv(a+offset) and not grid.is_point_solid(a+offset):
					return a+offset
	return Vector2i.ZERO

func road(p)->Vector2i:
	return _road_cell(p)*CELL_STEP

func directions(start,finish):
	var a:Vector2i=_road_cell(start)
	var b:Vector2i=_road_cell(finish)
	var now:float=Time.get_ticks_msec()*0.001
	var target_changed:bool=(b!=old_to)
	if target_changed or (a!=old_from and (now>=route_cd or route.is_empty())):
		var raw:Array=grid.get_id_path(a,b)
		route=[]
		for pt in raw:
			route.append(pt*CELL_STEP)
		old_from=a
		old_to=b
		route_cd=now+0.18
	return route

func traffic_init():
	for i in 2:
		var body=CharacterBody3D.new()
		body.collision_layer=4
		body.collision_mask=1|2|4
		add_child(body)
		toys.add_shadow(body,2.5,4.4,0.05)
		body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(2.05,1.8,3.96)
		shape.position.y=1
		body.add_child(shape)
		var t_model:String="car_taxi.glb" if i==0 else "car_van.glb"
		if ModelKit.place(body,t_model,Vector3.ZERO,Vector3(1.95,1.85,3.85),0.0,true)==null:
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
		var red_stop:bool=false
		if game!=null and game.get("streetscape")!=null and game.streetscape.is_ew_red():
			for ix in [-22.0,0.0,22.0]:
				var to_line:float=(ix-dir*5.8-car.position.x)*dir
				if to_line>=-0.6 and to_line<3.2:
					red_stop=true
					break
		var target_z=base_z+(dir*0.75 if yielding else 0.0)
		car.move_and_collide(Vector3(0,0,(target_z-car.position.z)*minf(1.0,dt*4.5)))
		a[2]=move_toward(a[2],0.0 if (yielding or red_stop) else 4.0,dt*(10 if (yielding or red_stop) else 3))
		var advance=(player.position.x-car.position.x)*dir
		if not player.flight and abs(player.position.z-car.position.z)<3.35 and advance>=-1 and advance<6:continue
		if car.position.x*dir>39:
			if not player.flight and player.position.distance_to(Vector3(-dir*39,0,car.position.z))<8.5:continue
			car.position.x=-dir*39
			car.reset_physics_interpolation()
		car.move_and_collide(Vector3(dir*dt*a[2],0,0))

func _build_specialty_trim(p:Vector3, h:float, style:int)->void:
	match style:
		0: # Firehouse: classic red-brick hose & bell tower + rooftop cornice
			piece(p+Vector3(2.1,h+1.55,-1.1),Vector3(1.8,2.6,1.8),"c83227")
			piece(p+Vector3(2.1,h+2.95,-1.1),Vector3(2.1,0.7,2.1),"8f2018",4)
			piece(p+Vector3(2.1,h+2.25,-1.1),Vector3(0.75,0.65,0.75),"ffd440",2)
			piece(p+Vector3(-1.4,h+0.68,0),Vector3(3.2,0.55,2.6),"fff7db")
		1: # Café: sunny bistro terrace awning + hanging lamp sign
			piece(p+Vector3(0,2.7,3.42),Vector3(4.8,0.25,0.75),"f59e0b")
			piece(p+Vector3(-2.6,0.55,3.45),Vector3(0.6,0.7,0.6),"389462",1)
			piece(p+Vector3(2.6,0.55,3.45),Vector3(0.6,0.7,0.6),"389462",1)
		2: # Clinic: rooftop helipad + glowing red cross emblem
			piece(p+Vector3(0,h+0.62,0),Vector3(4.8,0.16,4.8),"ffffff",2)
			piece(p+Vector3(0,h+0.72,0),Vector3(4.0,0.12,4.0),"3b5377",2)
			piece(p+Vector3(0,h+0.82,0),Vector3(2.2,0.14,0.68),"ef4444")
			piece(p+Vector3(0,h+0.82,0),Vector3(0.68,0.14,2.2),"ef4444")
		3: # Bank: grand marble portico columns + golden crest
			for k in [-2.2,-0.75,0.75,2.2]:
				piece(p+Vector3(k,2.0,3.26),Vector3(0.46,3.6,0.46),"f8fafc",2)
			piece(p+Vector3(0,h+1.65,0),Vector3(1.1,0.5,1.1),"ffd440",1)
		5: # Bakery: warm brick oven chimney + cupcake topper sign
			piece(p+Vector3(2.2,h+1.55,1.1),Vector3(1.05,2.0,1.05),"d97706")
			piece(p+Vector3(2.2,h+2.62,1.1),Vector3(1.22,0.18,1.22),cream)
		6: # School: classic clock & bell cupola tower
			piece(p+Vector3(0,h+2.25,0),Vector3(2.1,1.65,2.1),cream)
			piece(p+Vector3(0,h+3.45,0),Vector3(2.35,0.95,2.35),"c84b31",4)
			piece(p+Vector3(0,h+2.35,1.08),Vector3(0.95,0.95,0.1),"fff7db",2)
		7: # Garage: checkered stripe & twin bay accents
			for k in 7:
				piece(p+Vector3((k-3)*0.92,h-0.38,3.16),Vector3(0.46,0.34,0.12),"1c2536" if k%2==0 else "ffffff")
		8: # City Hall: grand white rotunda & sky-blue civic dome + gold finial
			piece(p+Vector3(0,h+0.95,0),Vector3(3.4,1.2,3.4),cream,2)
			piece(p+Vector3(0,h+1.95,0),Vector3(3.2,2.0,3.2),"38bdf8",1)
			piece(p+Vector3(0,h+3.15,0),Vector3(0.35,0.85,0.35),"ffd440",2)
		9: # Jail: sturdy precinct beacon tower + siren dome
			piece(p+Vector3(2.2,h+1.35,-1.6),Vector3(1.6,2.2,1.6),"334155")
			piece(p+Vector3(2.2,h+2.65,-1.6),Vector3(0.85,0.65,0.85),"2375ee",1)
