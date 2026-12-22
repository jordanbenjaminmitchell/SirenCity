extends RefCounted
const ink="203354"
const white="fff7db"
const sun="ffb421"
const red="ff3935"
const glass="72e1ff"
const blue="2375ee"
const gray="99b7cc"
# Shared by every Toys instance, so a second truck of the same kind costs almost nothing to build
static var mats={}
static var finish_mats={}
var custom_builder=preload("res://scripts/CustomTruckBuilder.gd").new()
static var _paint_shader:Shader
static var _shared_box:BoxMesh
static var _shared_sphere:SphereMesh
static var _shared_cyl:CylinderMesh
static var _shared_quad:PlaneMesh
static var _shadow_mat:StandardMaterial3D
static var _puff_tex:ImageTexture

func get_soft_circle_tex()->ImageTexture:
	if _puff_tex!=null:return _puff_tex
	var sz:=64
	var img:=Image.create(sz,sz,false,Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var dx:float=(float(x)-31.5)/31.5
			var dy:float=(float(y)-31.5)/31.5
			var d:float=sqrt(dx*dx+dy*dy)
			var a:float=clampf(1.0-smoothstep(0.15,1.0,d),0.0,1.0)
			img.set_pixel(x,y,Color(1.0,1.0,1.0,a*a))
	_puff_tex=ImageTexture.create_from_image(img)
	return _puff_tex

func add_shadow(parent:Node3D,sx:float,sz:float,y_off:float=0.045)->MeshInstance3D:
	if _shared_quad==null:
		_shared_quad=PlaneMesh.new()
		_shared_quad.size=Vector2(1.0,1.0)
	if _shadow_mat==null:
		_shadow_mat=StandardMaterial3D.new()
		_shadow_mat.albedo_color=Color(0.05,0.11,0.18,0.42)
		_shadow_mat.albedo_texture=get_soft_circle_tex()
		_shadow_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi:=MeshInstance3D.new()
	mi.name="BlobShadow"
	mi.mesh=_shared_quad
	mi.material_override=_shadow_mat
	mi.scale=Vector3(sx,1.0,sz)
	mi.position=Vector3(0.0,y_off,0.0)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _get_shared_mesh(roundness:int)->Mesh:
	if roundness==1:
		if _shared_sphere==null:
			_shared_sphere=SphereMesh.new()
			_shared_sphere.radial_segments=12
			_shared_sphere.rings=6
		return _shared_sphere
	elif roundness==2:
		if _shared_cyl==null:
			_shared_cyl=CylinderMesh.new()
			_shared_cyl.radial_segments=16
			_shared_cyl.height=1.0
		return _shared_cyl
	if _shared_box==null:
		_shared_box=BoxMesh.new()
	return _shared_box
func get_mat(c:String)->StandardMaterial3D:
	if not mats.has(c):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.roughness=0.52
		mat.metallic=0.05
		mat.rim_enabled=true
		mat.rim=0.16
		mat.rim_tint=0.5
		mats[c]=mat
	return mats[c]

func get_role_finish(t:String)->String:
	if t in ["bulldozer","excavator","dump_truck","crane","skycrane_helicopter","tug_boat"]:
		return "industrial_steel"
	if t in ["mail_truck","mail_ferry"]:
		return "postal_metal"
	if t in ["ambulance","medevac_helicopter","hovercraft"]:
		return "medical_satin"
	return "enamel_gloss"

func get_shaded_mat(col:Color, finish:String)->Material:
	var key:String=col.to_html(false)+":"+finish
	if finish_mats.has(key):
		return finish_mats[key]
	if _paint_shader==null and ResourceLoader.exists("res://shaders/vehicle_paint.gdshader"):
		_paint_shader=load("res://shaders/vehicle_paint.gdshader")
	var rough:float=0.35
	var metal:float=0.10
	var rim_s:float=0.20
	var emis:float=0.0
	match finish:
		"enamel_gloss":
			rough=0.22; metal=0.14; rim_s=0.30
		"medical_satin":
			rough=0.34; metal=0.08; rim_s=0.22
		"postal_metal":
			rough=0.44; metal=0.26; rim_s=0.20
		"industrial_steel":
			rough=0.62; metal=0.24; rim_s=0.14
		"chrome_metal":
			rough=0.18; metal=0.82; rim_s=0.36
		"tinted_glass":
			rough=0.08; metal=0.28; rim_s=0.48
		"matte_rubber":
			rough=0.88; metal=0.0; rim_s=0.05
		"emissive_lamp":
			rough=0.20; metal=0.05; rim_s=0.25; emis=1.35
	if _paint_shader!=null:
		var sm:=ShaderMaterial.new()
		sm.shader=_paint_shader
		sm.set_shader_parameter("albedo_color",col)
		sm.set_shader_parameter("roughness_val",rough)
		sm.set_shader_parameter("metallic_val",metal)
		sm.set_shader_parameter("rim_strength",rim_s)
		sm.set_shader_parameter("emission_strength",emis)
		finish_mats[key]=sm
		return sm
	var fb:=StandardMaterial3D.new()
	fb.albedo_color=col
	fb.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	fb.roughness=rough
	fb.metallic=metal
	fb.rim_enabled=rim_s>0.08
	fb.rim=rim_s
	if emis>0.0:
		fb.emission_enabled=true
		fb.emission=col
		fb.emission_energy_multiplier=emis
	finish_mats[key]=fb
	return fb

func _apply_vehicle_shading(root:Node, t:String)->void:
	var role_fin:String=get_role_finish(t)
	var stack:Array=[[root,false,false]]
	while not stack.is_empty():
		var item:Array=stack.pop_back()
		var cur:Node=item[0]
		var in_siren:bool=bool(item[1]) or cur.name=="SirenBar" or cur.name=="BeaconPivot"
		var in_wheel:bool=bool(item[2]) or cur.has_meta("steer_wheel")
		if cur is MeshInstance3D and not cur.has_meta("no_bevel"):
			var mi:MeshInstance3D=cur
			if mi.material_override is StandardMaterial3D:
				var smat:StandardMaterial3D=mi.material_override
				if smat.albedo_texture==null:
					var col:Color=smat.albedo_color
					var hex:String=col.to_html(false).to_lower()
					var fin:String=role_fin
					if mi.has_meta("finish"):
						fin=str(mi.get_meta("finish"))
					elif mi.has_meta("headlight") or hex in ["fff59a","fa454c","ffaa1d","fff6b3","ffffc7"] or (in_siren and hex in ["ff3935","2375ee","ffb421","fff7db"]):
						fin="emissive_lamp"
					elif hex==glass:
						fin="tinted_glass"
					elif hex in [gray,"e2e8f0","cbd5e1"] and not mi.has_meta("hub"):
						fin="chrome_metal"
					elif mi.has_meta("hub"):
						fin="chrome_metal"
					elif hex==ink and (in_wheel or t in ["excavator","bulldozer"]):
						fin="matte_rubber"
					elif hex==ink:
						fin="industrial_steel"
					mi.material_override=get_shaded_mat(col,fin)
		for ch in cur.get_children():
			stack.append([ch,in_siren,in_wheel])
func part(parent,pos,size,c,roundness=0)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=_get_shared_mesh(roundness)
	n.scale=size
	n.material_override=get_mat(c)
	parent.add_child(n)
	n.position=pos
	return n
func rod(p,a,b,w,c)->MeshInstance3D:
	var d=b-a
	var n:MeshInstance3D=part(p,(a+b)/2,Vector3(w,d.length(),w),c)
	n.quaternion=Quaternion(Vector3.UP,d.normalized())
	return n
func wheel(p, x, z, r, rim_color = gray, steerable: bool = false):
	for s in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * x, r, z)
		if steerable:
			pivot.set_meta("steer_wheel", true)
		p.add_child(pivot)
		var n = part(pivot, Vector3.ZERO, Vector3(r * 2, 0.35, r * 2), ink, 2)
		n.rotation.z = PI / 2
		var hub = part(pivot, Vector3(s * 0.18, 0.0, 0.0), Vector3(r, r, r), rim_color, 1)
		hub.set_meta("hub", true)
		hub.set_meta("hub_side", float(s))


func is_boat_type(t:String)->bool:
	return t in ["fire_boat","police_boat","coast_guard_boat","tug_boat","hovercraft","mail_ferry"]

func truck(p,t,skin: Dictionary = {}):
	if t == "custom_truck":
		var rec: Dictionary = skin if skin.has("chassis") else GameManager.get_custom_truck()
		custom_builder.build_3d(self, p, rec)
		_apply_vehicle_shading(p, "fire_truck")
		return
	if t == "moon_rover" or t == "space_shuttle":
		_build_space_vehicle(p, t, skin)
	elif t == "safari_jeep":
		_build_safari_jeep(p, skin)
	elif is_boat_type(t):
		_build_boat(p,t,skin)
	else:
		_build_truck(p,t,skin)
		if not t.ends_with("helicopter"):
			var is_mail:bool=(t=="mail_truck")
			var is_cop:bool=(t=="police_car")
			for side in [-1,1]:
				part(p,Vector3(side*.69,.76 if is_mail else .79,-1.93),Vector3(.34,.21,.1),"fa454c")
				part(p,Vector3(side*.96,1.42 if is_mail else 1.33,1.22 if is_mail else 1.39),Vector3(.16,.30,.20),ink)
				part(p,Vector3(side*.97,1.45 if is_mail else 1.36,1.24 if is_mail else 1.41),Vector3(.17,.16,.19),gray)
				if not is_mail:
					part(p,Vector3(side*.87,1.44 if not is_cop else 1.2,.8 if not is_cop else .12),Vector3(.09,.55,.08),ink)
			if not is_mail:
				for j in 3:part(p,Vector3(0,.65+j*.09,1.973),Vector3(.72,.037,.035),gray)
				part(p,Vector3(0,.49,-1.957),Vector3(1.92,.18,.13),gray)
		else:
			for side in [-1,1]:
				part(p,Vector3(side*.707,1.56,.2),Vector3(.11,.53,.62),glass,1)
				part(p,Vector3(side*.39,.99,1.23),Vector3(.15,.17,.18),"ffffc7",1)
	var pieces=paint_parts(p)
	var colors=skin.get("parts",{})
	var fill_val:String=str(skin.get("fill",""))
	for i in pieces.size():
		var mesh=pieces[i]
		if mesh.has_meta("no_bevel"):
			continue
		if mesh.mesh is BoxMesh and mesh.scale[mesh.scale.min_axis_index()]>.18:
			mesh.mesh=rounded_block(mesh.scale)
			mesh.scale=Vector3.ONE
		mesh.set_meta("paint_id",str(i))
		if colors.has(str(i)):
			paint_piece(mesh,colors[str(i)])
		elif fill_val!="":
			paint_piece(mesh,fill_val)
	_apply_vehicle_shading(p,t)
func paint_parts(p):
	var pieces=[]
	for node in p.get_children():
		if node is MeshInstance3D:pieces.append(node)
		pieces.append_array(paint_parts(node))
	return pieces
const PATTERNS=["zebra","leopard","rainbow","dots","stars","flames","camo","checkers","tiedye","hearts"]
static var pattern_cache:Dictionary={}
func get_pattern_texture(pname:String)->ImageTexture:
	if pattern_cache.has(pname):return pattern_cache[pname]
	var sz:=64
	var img:=Image.create(sz,sz,false,Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var u:=float(x)/sz
			var v:=float(y)/sz
			var col:=Color.WHITE
			match pname:
				"zebra":
					var wave=sin(v*TAU*2.0)*0.08
					col=Color("1b2432") if int((u+wave)*10.0)%2==0 else Color("fffaf0")
				"leopard":
					col=Color("f5b942")
					var gx=fposmod(u*4.0,1.0)-0.5
					var gy=fposmod(v*4.0+0.5*int(u*4.0),1.0)-0.5
					var d=Vector2(gx,gy).length()
					if d<0.28 and d>0.15:col=Color("3a2618")
					elif d<=0.15:col=Color("d98a2b")
				"rainbow":
					col=Color.from_hsv(fposmod(u+v*0.5,1.0),0.85,1.0)
				"dots":
					col=Color("3ec1f3")
					var dx=fposmod(u*4.0,1.0)-0.5
					var dy=fposmod(v*4.0,1.0)-0.5
					if Vector2(dx,dy).length()<0.28:
						var ci=(int(u*4.0)+int(v*4.0))%4
						col=[Color("ff424b"),Color("ffd440"),Color("ff66b2"),Color("6df3c8")][ci]
				"stars":
					col=Color("1e3a6d")
					var sx=absf(fposmod(u*3.0,1.0)-0.5)
					var sy=absf(fposmod(v*3.0,1.0)-0.5)
					if (sx+sy)<0.22 or (sx<0.09 and sy<0.32) or (sy<0.09 and sx<0.32):
						col=Color("ffd440")
				"flames":
					var fwave=0.5+0.25*sin(u*TAU*3.0)+0.12*cos(u*TAU*5.0)
					if v>fwave+0.15:col=Color("ffd440")
					elif v>fwave-0.08:col=Color("ff7925")
					else:col=Color("e62e2e")
				"camo":
					var n=sin(u*TAU*2.0+sin(v*TAU*2.0))+cos(v*TAU*3.0-u*TAU)
					if n>0.7:col=Color("2f5d34")
					elif n>0.0:col=Color("588f46")
					elif n>-0.7:col=Color("b69b6d")
					else:col=Color("4b382a")
				"checkers":
					col=Color("1c2536") if (int(u*6.0)+int(v*6.0))%2==0 else Color("ffffff")
				"tiedye":
					var ang=atan2(v-0.5,u-0.5)
					var rad=Vector2(u-0.5,v-0.5).length()
					col=Color.from_hsv(fposmod(ang/TAU+rad*2.2,1.0),0.72,1.0)
				"hearts":
					col=Color("fff2f6")
					var hx=(fposmod(u*3.0,1.0)-0.5)*2.6
					var hy=-(fposmod(v*3.0,1.0)-0.5)*2.6
					var eq=pow(hx*hx+hy*hy-0.65,3.0)-hx*hx*hy*hy*hy
					if eq<0.0:col=Color("ff477e")
				"gold":
					var shine=0.5+0.5*sin((u+v)*TAU*2.0)
					col=Color("ffd440").lerp(Color("fff8c4"),shine*0.55)
					var gx2=absf(fposmod(u*3.0,1.0)-0.5)
					var gy2=absf(fposmod(v*3.0,1.0)-0.5)
					if (gx2+gy2)<0.18:col=Color("ffffff")
			img.set_pixel(x,y,col)
	var tex:=ImageTexture.create_from_image(img)
	pattern_cache[pname]=tex
	return tex
func paint_piece(mesh,color):
	var mat=StandardMaterial3D.new()
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.roughness=0.50
	mat.metallic=0.06
	mat.rim_enabled=true
	mat.rim=0.18
	mat.rim_tint=0.5
	var s:=str(color)
	if s.begins_with("pat:"):
		var pname:String=s.substr(4)
		mat.albedo_texture=get_pattern_texture(pname)
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3(0.42,0.42,0.42)
		mat.albedo_color=Color.WHITE
		if pname=="gold":
			mat.metallic=0.72
			mat.roughness=0.22
	else:
		mat.albedo_color=Color(s)
		mat.roughness=0.26
		mat.metallic=0.14
	mesh.material_override=mat
func _build_mail_truck(p, skin: Dictionary = {}) -> void:
	# Iconic Classic Postal Step-Van (LLV silhouette): short sloped nose, tall white boxy cargo van,
	# wraparound windshield, sliding side doors, navy+red postal stripes, 3D envelope crests,
	# amber rotating roof beacon (NO red/blue emergency bars!), roof parcel rack & animated roll-up rear door.
	var c: String = skin.get("body", "f7f9fc")
	var trim: String = skin.get("trim", "")
	var rim: String = skin.get("wheels", gray)
	var stripe_blue: String = trim if trim != "" else "1d4ed8"
	var stripe_red: String = "e63946"

	# Lower chassis skirt & heavy step bumpers
	part(p, Vector3(0, 0.56, -0.05), Vector3(1.88, 0.42, 3.68), c)
	part(p, Vector3(0, 0.44, 1.94), Vector3(1.94, 0.24, 0.22), ink)
	part(p, Vector3(0, 0.44, -1.96), Vector3(1.96, 0.22, 0.34), ink)
	part(p, Vector3(0, 0.56, -2.02), Vector3(1.76, 0.06, 0.24), gray)

	# Short snubby sloped postal hood + recessed grille + true round vintage headlights (1:1 circular!)
	var hood: MeshInstance3D = part(p, Vector3(0, 0.96, 1.56), Vector3(1.74, 0.52, 0.78), c)
	hood.rotation.x = 0.22
	part(p, Vector3(0, 0.82, 1.94), Vector3(0.96, 0.34, 0.08), ink)
	for g_i in 3:
		part(p, Vector3(0, 0.72 + g_i * 0.09, 1.98), Vector3(0.84, 0.035, 0.04), gray)
	part(p, Vector3(0, 1.06, 1.94), Vector3(0.46, 0.14, 0.06), stripe_blue)
	for s in [-1, 1]:
		var bezel: MeshInstance3D = part(p, Vector3(s * 0.68, 0.84, 1.93), Vector3(0.35, 0.12, 0.35), gray, 2)
		bezel.rotation.x = PI * 0.5
		var hl: MeshInstance3D = part(p, Vector3(s * 0.68, 0.84, 1.96), Vector3(0.28, 0.28, 0.10), "fff59a", 1)
		hl.set_meta("headlight", true)
		hl.set_meta("hl_base", Vector3(0.28, 0.28, 0.10))
		part(p, Vector3(s * 0.68, 0.60, 1.94), Vector3(0.22, 0.09, 0.06), "ff9f1c")

	# Step-van cab + mid-body (z = -0.68..+1.21) + GENUINE HOLLOW rear cargo bay (z = -1.77..-0.68)!
	part(p, Vector3(0, 1.48, 0.265), Vector3(1.94, 1.58, 1.89), c)
	# Hollow rear cargo compartment: separate floor, roof, left/right side walls, and dark inner bulkhead
	part(p, Vector3(0, 0.76, -1.225), Vector3(1.94, 0.16, 1.09), "334155") # Cargo bay floor
	part(p, Vector3(0, 2.20, -1.225), Vector3(1.94, 0.16, 1.09), c)        # Cargo bay roof
	for s in [-1, 1]:
		part(p, Vector3(s * 0.89, 1.48, -1.225), Vector3(0.16, 1.58, 1.09), c) # Left & right cargo walls
		part(p, Vector3(s * 0.82, 1.48, -1.75), Vector3(0.18, 1.42, 0.08), c)  # Rear doorway side jambs
	part(p, Vector3(0, 2.13, -1.75), Vector3(1.94, 0.18, 0.08), c)             # Rear doorway header
	part(p, Vector3(0, 1.48, -0.71), Vector3(1.62, 1.30, 0.08), "1e293b")      # Dark inner bulkhead wall
	# Stacked mail parcels visible inside the hollow cargo bay!
	part(p, Vector3(-0.44, 1.08, -1.04), Vector3(0.56, 0.44, 0.50), "c98a55")
	part(p, Vector3(0.46, 1.04, -1.02), Vector3(0.50, 0.38, 0.48), "ffd440")
	# Rounded roof cap spanning full cab + cargo length
	part(p, Vector3(0, 2.30, -0.28), Vector3(1.86, 0.16, 2.90), c)

	# Panoramic upright wraparound front windshield & sliding side cab windows
	part(p, Vector3(0, 1.62, 1.22), Vector3(1.66, 0.72, 0.08), glass)
	part(p, Vector3(0, 1.62, 1.25), Vector3(0.08, 0.74, 0.06), ink) # Center windshield mullion
	for s in [-1, 1]:
		# Recessed sliding cab door frame + window + black door slide track!
		part(p, Vector3(s * 0.98, 1.62, 0.64), Vector3(0.06, 0.68, 0.86), glass)
		part(p, Vector3(s * 0.99, 1.20, 0.64), Vector3(0.05, 0.08, 0.92), ink)
		part(p, Vector3(s * 0.99, 1.24, -0.18), Vector3(0.05, 0.07, 1.15), ink) # Sliding rail track
		part(p, Vector3(s * 0.99, 1.12, 0.95), Vector3(0.06, 0.18, 0.07), ink) # Vertical grab handle

		# Classic wraparound navy-blue & crimson-red postal stripes
		part(p, Vector3(s * 0.985, 0.96, -0.26), Vector3(0.05, 0.24, 2.94), stripe_blue)
		part(p, Vector3(s * 0.985, 0.76, -0.26), Vector3(0.05, 0.12, 2.94), stripe_red)

		# Crisp 3D Envelope Emblem with exact downward-pointing V-flap on both cargo sides!
		var env_z: float = -0.78
		part(p, Vector3(s * 0.995, 1.66, env_z), Vector3(0.06, 0.56, 0.88), "ffffff")
		part(p, Vector3(s * 1.01, 1.92, env_z), Vector3(0.05, 0.07, 0.88), stripe_blue)
		part(p, Vector3(s * 1.01, 1.40, env_z), Vector3(0.05, 0.07, 0.88), stripe_blue)
		# Use exact endpoint rods from both top corners (y=1.91) down to center apex (y=1.63) for an unmistakable V!
		rod(p, Vector3(s * 1.015, 1.91, env_z - 0.41), Vector3(s * 1.015, 1.63, env_z), 0.065, stripe_blue)
		rod(p, Vector3(s * 1.015, 1.91, env_z + 0.41), Vector3(s * 1.015, 1.63, env_z), 0.065, stripe_blue)
		part(p, Vector3(s * 1.025, 1.63, env_z), Vector3(0.06, 0.15, 0.15), stripe_red, 1)

	# Roof features: Classic blue roof mail-sign + tied parcels + spinning AMBER caution beacon!
	part(p, Vector3(0, 2.48, 0.62), Vector3(1.18, 0.28, 0.42), stripe_blue)
	part(p, Vector3(0, 2.50, 0.84), Vector3(0.92, 0.14, 0.05), "fff7db")
	# Roof parcel carrier rack with 2 bright packages whose straps wrap cleanly around the exterior!
	part(p, Vector3(0, 2.40, -0.75), Vector3(1.48, 0.08, 1.32), gray)
	part(p, Vector3(-0.32, 2.66, -0.62), Vector3(0.62, 0.46, 0.68), "d99b52")
	part(p, Vector3(-0.32, 2.66, -0.62), Vector3(0.65, 0.49, 0.12), stripe_red) # Exterior wrap X+Y
	part(p, Vector3(-0.32, 2.66, -0.62), Vector3(0.12, 0.49, 0.71), stripe_red) # Exterior wrap Z+Y
	part(p, Vector3(0.36, 2.62, -0.92), Vector3(0.54, 0.38, 0.56), "ffd440")
	part(p, Vector3(0.36, 2.62, -0.92), Vector3(0.12, 0.41, 0.59), stripe_blue)
	part(p, Vector3(0.36, 2.62, -0.92), Vector3(0.57, 0.41, 0.12), stripe_blue)

	var beacon := Node3D.new()
	beacon.name = "BeaconPivot"
	beacon.position = Vector3(0, 2.52, 0.12)
	p.add_child(beacon)
	part(beacon, Vector3(0, 0.0, 0), Vector3(0.34, 0.12, 0.34), ink, 2)
	part(beacon, Vector3(0, 0.18, 0), Vector3(0.28, 0.28, 0.28), "ffaa1d", 2)
	part(beacon, Vector3(0, 0.20, 0.10), Vector3(0.12, 0.14, 0.10), "fff6b3", 1)

	# Animated Rear Roll-Up Cargo Door & Peek-a-Boo Delivery Parcel sitting inside the hollow cargo bay!
	var parcel_pop: MeshInstance3D = part(p, Vector3(0, 1.09, -1.36), Vector3(0.68, 0.50, 0.62), "d99b52")
	parcel_pop.name = "MailParcel"
	var mail_door := Node3D.new()
	mail_door.name = "MailDoorPivot"
	mail_door.position = Vector3(0, 1.44, -1.79)
	p.add_child(mail_door)
	part(mail_door, Vector3.ZERO, Vector3(1.48, 1.24, 0.07), "e5ecf4")
	for sl in 4:
		part(mail_door, Vector3(0, -0.42 + sl * 0.28, -0.042), Vector3(1.38, 0.04, 0.03), gray)
	part(mail_door, Vector3(0, -0.52, -0.055), Vector3(0.42, 0.07, 0.05), ink) # Door handle

	# Steerable front wheels + rear wheels
	for a in [-1.14, 1.16]:
		wheel(p, 0.92, a, 0.45, rim, a > 0.0)


func _build_truck(p, t, skin: Dictionary = {}):
	if t.ends_with("helicopter"):
		_build_helicopter(p,t,skin)
		return
	if t == "mail_truck":
		_build_mail_truck(p, skin)
		return
	var work = t in ["bulldozer", "excavator", "dump_truck", "crane"]
	var defaults = {
		"fire_truck": red, "ambulance": white, "police_car": blue, "mail_truck": white,
		"tow_truck": "04ac9e", "excavator": sun, "bulldozer": "ff7925",
		"dump_truck": "80bc32", "crane": "ffc424"
	}
	var c: String = skin.get("body", defaults[t])
	var trim: String = skin.get("trim", "")
	var rim: String = skin.get("wheels", gray)

	var accent_sun: String = trim if trim != "" else sun
	var accent_white: String = trim if trim != "" else white

	var cop = t == "police_car"
	var z = 0.22 if cop else 0.94
	var top = 1.56 if cop else 2.02

	# Lower chassis, heavy bumper, front grille & cab
	part(p, Vector3(0, 0.64, 0), Vector3(1.86, 0.62, 3.82), c)
	part(p, Vector3(0, 0.46, 1.96), Vector3(1.94, 0.24, 0.20), ink if cop else gray)
	part(p, Vector3(0, 0.75, 1.94), Vector3(0.86, 0.26, 0.07), ink)

	if cop:
		# Sleek Interceptor Push-Bumper, Sloped Hood, White Roof & Rear Spoiler!
		part(p, Vector3(0, 0.76, 1.35), Vector3(1.76, 0.34, 1.18), c).rotation.x = 0.09
		for pb in [-0.46, 0.46]:
			part(p, Vector3(pb, 0.68, 2.08), Vector3(0.11, 0.56, 0.14), ink)
		part(p, Vector3(0, 0.84, 2.10), Vector3(1.06, 0.10, 0.10), ink)
		part(p, Vector3(0, 0.62, 2.10), Vector3(1.06, 0.10, 0.10), ink)
		# Rear trunk spoiler & radio whip antenna
		part(p, Vector3(0, 1.14, -1.78), Vector3(1.78, 0.10, 0.28), ink)
		part(p, Vector3(-0.68, 1.52, -1.64), Vector3(0.05, 0.88, 0.05), ink)

	part(p, Vector3(0, (top + 0.9) / 2, z), Vector3(1.68, top - 0.9, 1.68), ink)
	part(p, Vector3(0, top - 0.4, z + 0.85), Vector3(1.48, 0.54, 0.05), glass)
	part(p, Vector3(0, top, z), Vector3(1.86, 0.14, 1.85), accent_white if cop else c)

	# Roof Lightbars / Beacons
	var siren_bar := Node3D.new()
	siren_bar.name = "SirenBar"
	siren_bar.position = Vector3(0, top + 0.18, z)
	p.add_child(siren_bar)
	for s in [-1, 1]:
		var hl = part(p, Vector3(s * 0.67, 0.78, 1.94), Vector3(0.36, 0.23, 0.09), "fff59a")
		hl.set_meta("headlight", true)
		part(p, Vector3(s * 0.85, top - 0.4, z), Vector3(0.05, 0.52, 1.45), glass)
		part(p, Vector3(s * 0.95, 0.75, -1.24), Vector3(0.12, 0.2, 1.14), accent_white)
		if cop:
			part(p, Vector3(s * 0.93, 0.86, 0.15), Vector3(0.08, 0.56, 1.42), accent_white)
			# Crisp 3D Gold Sheriff Star on Police Doors
			part(p, Vector3(s * 0.99, 0.90, 0.15), Vector3(0.06, 0.42, 0.42), accent_sun).rotation.x = 0.785
			part(p, Vector3(s * 0.99, 0.90, 0.15), Vector3(0.06, 0.42, 0.42), accent_sun)
		if work or t == "tow_truck":
			part(siren_bar, Vector3(s * 0.58, 0.02, 0), Vector3(0.28, 0.30, 0.28), accent_sun, 2)
		else:
			part(siren_bar, Vector3(s * 0.42, 0.0, 0), Vector3(0.62, 0.24, 0.34), red if s == 1 else blue)
	if not work and t != "tow_truck":
		part(siren_bar, Vector3(0, 0.0, 0), Vector3(0.28, 0.22, 0.32), white)

	# Wheels / Heavy Cleated Crawler Tracks
	for a in [-1.21, 1.21]:
		wheel(p, 0.92, a, 0.48, rim, a > 0.0 and not (t in ["excavator", "bulldozer"]))
	if t in ["excavator", "bulldozer"]:
		for s in [-1, 1]:
			part(p, Vector3(s * 0.94, 0.46, 0), Vector3(0.38, 0.86, 2.58), ink)
			for cl in 6:
				part(p, Vector3(s * 0.96, 0.91, -1.05 + cl * 0.42), Vector3(0.42, 0.08, 0.14), gray)
		wheel(p, 0.92, 0, 0.44, rim)

	match t:
		"ambulance":
			# High-Roof Paramedic Module + Roof Red Cross + Corner Strobe Pods + Animated Rear Barn Doors!
			part(p, Vector3(0, 1.54, -0.96), Vector3(1.98, 1.42, 2.04), c)
			part(p, Vector3(0, 2.28, -0.96), Vector3(1.88, 0.14, 1.94), c)
			# High-visibility Red Medical Cross RIGHT ON THE ROOF (pops from -50deg camera!)
			var med_red: String = trim if trim != "" else red
			part(p, Vector3(0, 2.38, -0.96), Vector3(1.06, 0.07, 0.34), med_red)
			part(p, Vector3(0, 2.38, -0.96), Vector3(0.34, 0.07, 1.06), med_red)
			for s in [-1, 1]:
				part(p, Vector3(s * 1.01, 1.12, -0.96), Vector3(0.06, 0.18, 2.02), med_red)
				for size in [Vector3(0.08, 0.88, 0.29), Vector3(0.09, 0.29, 0.88)]:
					part(p, Vector3(s * 1.01, 1.66, -0.96), size, med_red)
				# 4 Corner Emergency Strobe Pods on roof
				for rz in [-1.86, -0.06]:
					part(p, Vector3(s * 0.88, 2.22, rz), Vector3(0.24, 0.18, 0.20), med_red)
			# Animated double rear barn doors (swing open when stretcher is deployed!)
			for ds in [-1, 1]:
				var door := Node3D.new()
				door.name = "RearDoorPivotL" if ds < 0 else "RearDoorPivotR"
				door.position = Vector3(ds * 0.84, 1.48, -1.99)
				p.add_child(door)
				part(door, Vector3(-ds * 0.40, 0, 0), Vector3(0.78, 1.24, 0.08), c)
				part(door, Vector3(-ds * 0.40, 0.24, -0.05), Vector3(0.48, 0.42, 0.04), glass)
		"fire_truck":
			# Classic Hook & Ladder Engine: chrome brass front bell, roller shutters, rolled yellow hoses,
			# turntable pedestal & brass water-cannon nozzle on the animated aerial ladder!
			part(p, Vector3(0, 1.48, -1.0), Vector3(1.96, 1.32, 2.02), c)
			part(p, Vector3(0, 1.02, 2.02), Vector3(0.26, 0.26, 0.22), accent_sun, 1) # Brass fire bell!
			for s in [-1, 1]:
				part(p, Vector3(s * 1.01, 0.62, -0.98), Vector3(0.16, 0.10, 1.88), gray) # Chrome running board
				for i in 4:
					part(p, Vector3(s * 1.01, 1.15 + i * 0.20, -1.0), Vector3(0.05, 0.15, 1.54), gray)
				# Rolled yellow fire hose reel on rear flank
				part(p, Vector3(s * 1.03, 1.52, -1.72), Vector3(0.14, 0.46, 0.46), accent_sun, 2).rotation.z = PI / 2.0
			# Turntable pedestal
			part(p, Vector3(0, 2.24, -1.48), Vector3(1.22, 0.26, 1.22), gray, 2)
			var ladder := Node3D.new()
			ladder.name = "LadderPivot"
			ladder.position = Vector3(0, 2.44, -1.50)
			p.add_child(ladder)
			for s in [-1, 1]:
				part(ladder, Vector3(s * 0.52, 0.0, 1.52), Vector3(0.14, 0.18, 4.65), accent_white)
			for i in 10:
				part(ladder, Vector3(0, 0.01, -0.5 + i * 0.46), Vector3(1.02, 0.10, 0.10), accent_white)
			# Brass Water Monitor Nozzle at ladder tip!
			part(ladder, Vector3(0, 0.16, 3.82), Vector3(0.24, 0.22, 0.46), accent_sun, 2).rotation.x = PI / 2.0
		"tow_truck":
			# Heavy Wrecker: Chrome exhaust stacks, side toolboxes, diamond-plate flatbed & animated BoomPivot!
			part(p, Vector3(0, 0.96, -1.05), Vector3(1.94, 0.24, 1.92), gray) # Flatbed deck
			for s in [-1, 1]:
				part(p, Vector3(s * 0.88, 1.48, 0.02), Vector3(0.14, 1.46, 0.14), gray, 2) # Chrome exhaust stacks
				part(p, Vector3(s * 0.88, 0.72, -1.15), Vector3(0.24, 0.42, 1.38), c) # Side toolboxes
			var boom := Node3D.new()
			boom.name = "BoomPivot"
			boom.position = Vector3(0, 1.05, -0.45)
			p.add_child(boom)
			var b_tip := Vector3(0, 1.45, -2.05)
			rod(boom, Vector3(-0.42, 0, 0), b_tip, 0.22, accent_sun)
			rod(boom, Vector3(0.42, 0, 0), b_tip, 0.22, accent_sun)
			rod(boom, Vector3(0, 0, -1.18), b_tip * 0.58, 0.16, ink)
			part(boom, Vector3(0, 0.24, -0.35), Vector3(0.72, 0.34, 0.34), ink, 2).rotation.z = PI / 2.0 # Winch drum
			var hook := Node3D.new()
			hook.name = "HookSwing"
			hook.position = b_tip
			boom.add_child(hook)
			rod(hook, Vector3.ZERO, Vector3(0, -1.08, 0), 0.08, ink)
			part(hook, Vector3(0, -1.16, 0), Vector3(0.46, 0.46, 0.46), red, 1)
		"crane":
			# Mobile Lattice Crane: Stabilizer outriggers, hazard counterweight, slewing BoomPivot & red hook!
			part(p, Vector3(0, 1.32, -0.82), Vector3(1.88, 0.72, 1.72), ink)
			for i in 4:
				part(p, Vector3(0, 1.34, -0.22 - i * 0.40), Vector3(1.94, 0.54, 0.19), accent_sun).rotation.x = 0.4
			# Rear heavy counterweight + 4 stabilizer outrigger feet
			part(p, Vector3(0, 1.48, -1.78), Vector3(1.96, 0.82, 0.52), accent_sun)
			for s in [-1, 1]:
				for oz in [-1.55, 0.55]:
					part(p, Vector3(s * 1.12, 0.36, oz), Vector3(0.32, 0.18, 0.32), accent_sun)
			var c_boom := Node3D.new()
			c_boom.name = "BoomPivot"
			c_boom.position = Vector3(0, 1.48, -0.55)
			p.add_child(c_boom)
			var c_tip := Vector3(0, 2.15, -2.45)
			rod(c_boom, Vector3.ZERO, c_tip, 0.36, accent_sun)
			rod(c_boom, Vector3(0, -0.18, -1.15), c_tip * 0.52, 0.18, gray)
			var c_hook := Node3D.new()
			c_hook.name = "HookSwing"
			c_hook.position = c_tip
			c_boom.add_child(c_hook)
			rod(c_hook, Vector3.ZERO, Vector3(0, -1.95, 0), 0.08, ink)
			part(c_hook, Vector3(0, -2.06, 0), Vector3(0.50, 0.50, 0.50), red, 1)
		"excavator":
			# Tracked Digger: Rear hazard counterweight, safety roof bars & 2-stage digging arm + toothed bucket!
			part(p, Vector3(0, 1.34, -1.05), Vector3(1.86, 0.82, 1.78), c)
			part(p, Vector3(0, 1.42, -1.92), Vector3(1.88, 0.62, 0.32), ink)
			part(p, Vector3(-0.62, 1.98, -1.52), Vector3(0.16, 0.72, 0.16), ink, 2) # Exhaust stack
			var arm := Node3D.new()
			arm.name = "ArmPivot"
			arm.position = Vector3(0.76, 1.05, 1.0)
			p.add_child(arm)
			rod(arm, Vector3.ZERO, Vector3(0, 2.08, 1.28), 0.34, accent_sun)
			rod(arm, Vector3(0, 0.42, 0.25), Vector3(0, 1.52, 0.92), 0.14, gray) # Hydraulic piston
			rod(arm, Vector3(0, 2.08, 1.28), Vector3(0, 0.18, 2.12), 0.31, accent_sun)
			var bkt := Node3D.new()
			bkt.name = "BucketPivot"
			bkt.position = Vector3(0, 0.12, 2.10)
			arm.add_child(bkt)
			part(bkt, Vector3(0, -0.10, 0.04), Vector3(1.32, 0.82, 0.86), ink).rotation.x = 0.45
			for ti in 4:
				part(bkt, Vector3(-0.45 + ti * 0.30, -0.46, 0.36), Vector3(0.11, 0.14, 0.26), gray)
		"dump_truck":
			# Quarry Dumper: Protective cab canopy shield, chrome exhaust stacks, ribbed tipping bed & rock load!
			for s in [-1, 1]:
				part(p, Vector3(s * 0.88, 1.56, 0.04), Vector3(0.14, 1.42, 0.14), gray, 2)
			var bed := Node3D.new()
			bed.name = "BedPivot"
			bed.position = Vector3(0, 1.0, -2.0)
			p.add_child(bed)
			part(bed, Vector3(0, 1.32, 2.48), Vector3(1.94, 0.18, 1.08), accent_sun) # Protective overhead cab shield!
			for s in [-1, 1]:
				part(bed, Vector3(s * 0.96, 0.62, 0.82), Vector3(0.18, 1.24, 2.38), accent_sun)
				for i in 4:
					part(bed, Vector3(s * 1.07, 0.62, 1.7 - i * 0.54), Vector3(0.11, 1.04, 0.12), "e17b15")
			part(bed, Vector3(0, 0.56, -0.28), Vector3(2.02, 1.24, 0.18), accent_sun)
			var dirt := Node3D.new()
			dirt.name = "DirtLoad"
			bed.add_child(dirt)
			part(dirt, Vector3(0, 0.72, 0.90), Vector3(1.92, 1.52, 2.24), "ab663d", 1)
			part(dirt, Vector3(-0.42, 1.26, 0.56), Vector3(0.68, 0.56, 0.68), "8f5a38", 1)
			part(dirt, Vector3(0.45, 1.22, 1.18), Vector3(0.62, 0.52, 0.62), "c48556", 1)
		"bulldozer":
			# Heavy Crawler: Armored engine hood, exhaust stack, rear 3-tooth ripper claw & wide curved blade!
			part(p, Vector3(0, 1.28, -1.02), Vector3(1.84, 0.78, 1.76), c)
			part(p, Vector3(0.54, 2.02, 1.32), Vector3(0.16, 0.78, 0.16), ink, 2) # Tall front exhaust stack
			# Rear 3-tooth ripper claw
			part(p, Vector3(0, 0.72, -2.04), Vector3(1.56, 0.24, 0.28), ink)
			for ri in [-0.52, 0.0, 0.52]:
				part(p, Vector3(ri, 0.44, -2.18), Vector3(0.14, 0.64, 0.22), gray).rotation.x = 0.28
			var blade := Node3D.new()
			blade.name = "BladePivot"
			blade.position = Vector3(0, 0.52, 2.0)
			p.add_child(blade)
			for ps in [-0.95, 0.95]:
				rod(blade, Vector3(ps, 0.02, -0.55), Vector3(ps, 0.14, 0.35), 0.18, ink)
			part(blade, Vector3(0, 0.22, 0.38), Vector3(3.04, 1.30, 0.38), accent_sun).rotation.x = -0.18
			part(blade, Vector3(0, 0.84, 0.28), Vector3(2.96, 0.18, 0.24), ink) # Top spill guard
			part(blade, Vector3(0, -0.32, 0.56), Vector3(3.06, 0.24, 0.24), gray)


func _build_helicopter(p, t: String, skin: Dictionary = {}) -> void:
	var defaults := {
		"helicopter": ["00b6ab", white],
		"fire_helicopter":     [red, sun],
		"police_helicopter":   [blue, white],
		"medevac_helicopter":  [white, red],
		"sar_helicopter":      ["ff6a1a", white],
		"skycrane_helicopter": [sun, ink],
	}
	var body_c: String = skin.get("body", defaults[t][0])
	var trim_c: String = skin.get("trim", defaults[t][1])
	var skid_c: String = skin.get("wheels", gray)
	var is_skycrane := (t == "skycrane_helicopter")

	# Fuselage + Twin Side Turbine Nacelles
	if is_skycrane:
		part(p, Vector3(0, 1.56, 1.08), Vector3(1.56, 1.18, 1.52), body_c)
		part(p, Vector3(0, 1.66, 1.80), Vector3(1.38, 0.78, 0.22), glass)
		part(p, Vector3(0, 1.38, 0.34), Vector3(1.12, 0.66, 0.52), glass) # Rear winch operator bubble!
		part(p, Vector3(0, 1.98, -0.58), Vector3(0.68, 0.46, 3.72), trim_c)
		for s in [-1, 1]:
			part(p, Vector3(s * 0.58, 2.24, 0.18), Vector3(0.46, 0.44, 1.52), body_c, 2).rotation.x = PI / 2.0
	else:
		part(p, Vector3(0, 1.36, 0.10), Vector3(1.78, 1.38, 2.86), body_c, 1)
		part(p, Vector3(0, 1.50, 0.98), Vector3(1.54, 0.96, 1.32), glass, 1)
		part(p, Vector3(0, 1.24, 0.04), Vector3(1.86, 0.26, 2.22), trim_c)
		# Sleek Twin Turbine Engine Cowlings on roof
		for s in [-1, 1]:
			part(p, Vector3(s * 0.42, 2.06, -0.22), Vector3(0.36, 0.36, 1.24), trim_c, 2).rotation.x = PI / 2.0

	# Tapered Tail Boom, Horizontal Stabilizer Wings & Swept Vertical Fin
	part(p, Vector3(0, 1.56, -2.08), Vector3(0.42, 0.42, 2.28), body_c)
	part(p, Vector3(0, 1.58, -2.42), Vector3(1.42, 0.10, 0.38), trim_c) # Horizontal tail stabilizers
	part(p, Vector3(0, 1.98, -2.98), Vector3(0.18, 1.02, 0.68), trim_c).rotation.x = 0.18

	# Landing Skids + Boarding Step Bars
	var skid_x := 1.08 if is_skycrane else 0.84
	for s in [-1, 1]:
		part(p, Vector3(s * skid_x, 0.25, 0.12), Vector3(0.16, 0.14, 3.04), skid_c)
		part(p, Vector3(s * skid_x, 0.34, 1.62), Vector3(0.16, 0.22, 0.26), skid_c).rotation.x = -0.55
		rod(p, Vector3(s * 0.55, 1.05, 0.82), Vector3(s * skid_x, 0.28, 0.82), 0.11, ink)
		rod(p, Vector3(s * 0.55, 1.05, -0.62), Vector3(s * skid_x, 0.28, -0.62), 0.11, ink)

	# Unique Animated Attachment per Helicopter (under AttachPivot!)
	var attach := Node3D.new()
	attach.name = "AttachPivot"
	attach.position = Vector3(0, 0.78, 0.10)
	p.add_child(attach)
	match t:
		"fire_helicopter":
			rod(attach, Vector3.ZERO, Vector3(0, -1.22, 0), 0.07, ink)
			part(attach, Vector3(0, -1.42, 0), Vector3(0.98, 0.78, 0.98), "ff6a1a", 2)
			part(attach, Vector3(0, -1.08, 0), Vector3(0.88, 0.12, 0.88), glass, 2)
		"police_helicopter":
			var sl := Node3D.new()
			sl.name = "SearchlightPivot"
			sl.position = Vector3(0, 0.88, 1.52)
			p.add_child(sl)
			part(sl, Vector3.ZERO, Vector3(0.42, 0.42, 0.42), ink, 1)
			part(sl, Vector3(0, -0.04, 0.20), Vector3(0.32, 0.32, 0.14), "fff59a", 2)
			part(p, Vector3(-0.80, 1.84, 0.20), Vector3(0.28, 0.22, 0.40), blue)
			part(p, Vector3(0.80, 1.84, 0.20), Vector3(0.28, 0.22, 0.40), red)
		"medevac_helicopter":
			for s in [-1, 1]:
				part(p, Vector3(s * 0.92, 1.38, -0.15), Vector3(0.08, 0.70, 0.24), red)
				part(p, Vector3(s * 0.92, 1.38, -0.15), Vector3(0.08, 0.24, 0.70), red)
			# High-vis red cross on tail stabilizer too
			part(p, Vector3(0, 1.66, -2.42), Vector3(0.42, 0.05, 0.14), red)
			part(p, Vector3(0, 1.66, -2.42), Vector3(0.14, 0.05, 0.34), red)
		"sar_helicopter", "helicopter":
			rod(p, Vector3(0.82, 1.68, 0.20), Vector3(1.26, 1.68, 0.20), 0.12, gray)
			attach.position = Vector3(1.26, 1.68, 0.20)
			rod(attach, Vector3.ZERO, Vector3(0, -1.12, 0), 0.06, ink)
			part(attach, Vector3(0, -1.26, 0), Vector3(0.68, 0.34, 0.88), sun)
			part(attach, Vector3(0, -1.10, 0), Vector3(0.72, 0.08, 0.92), white)
		"skycrane_helicopter":
			attach.position = Vector3(0, 1.75, -0.25)
			rod(attach, Vector3.ZERO, Vector3(0, -1.42, 0), 0.10, ink)
			part(attach, Vector3(0, -1.52, 0), Vector3(0.52, 0.52, 0.52), red, 1)

	# Spinning Main Rotor, Translucent Rotor Motion-Blur Disc & Tail Rotor
	var rotor_span := 5.5 if is_skycrane else 4.7
	part(p, Vector3(0, 2.30, 0.10), Vector3(0.24, 0.56, 0.24), ink, 2)
	var main_rotor := Node3D.new()
	main_rotor.name = "MainRotor"
	main_rotor.position = Vector3(0, 2.58, 0.10)
	p.add_child(main_rotor)
	part(main_rotor, Vector3.ZERO, Vector3(rotor_span, 0.08, 0.30), ink)
	part(main_rotor, Vector3.ZERO, Vector3(0.30, 0.08, rotor_span), ink)
	part(main_rotor, Vector3(rotor_span * 0.45, 0.01, 0), Vector3(0.36, 0.09, 0.32), trim_c)
	part(main_rotor, Vector3(-rotor_span * 0.45, 0.01, 0), Vector3(0.36, 0.09, 0.32), trim_c)
	part(main_rotor, Vector3.ZERO, Vector3(0.50, 0.18, 0.50), trim_c, 2)

	var blur := MeshInstance3D.new()
	blur.name = "RotorBlur"
	blur.set_meta("no_bevel", true)
	var disc := CylinderMesh.new()
	disc.top_radius = rotor_span * 0.49
	disc.bottom_radius = rotor_span * 0.49
	disc.height = 0.03
	disc.radial_segments = 24
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.85, 0.92, 0.98, 0.16)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = bmat
	blur.mesh = disc
	blur.position = Vector3(0, 2.57, 0.10)
	p.add_child(blur)

	var tail_rotor := Node3D.new()
	tail_rotor.name = "TailRotor"
	tail_rotor.position = Vector3(0.22, 1.98, -3.02)
	p.add_child(tail_rotor)
	part(tail_rotor, Vector3.ZERO, Vector3(0.08, 1.08, 0.18), trim_c)

func _build_boat_hull(p, hull_c: String, stripe_c: String, deck_c: String, width: float, length: float, bow_extra: float = 1.0) -> void:
	# Sculpted nautical V-hull: keel base + flared hull sides + pointed bow nose + anti-slip deck + port/starboard nav lamps!
	part(p, Vector3(0, 0.30, -0.15), Vector3(width * 0.86, 0.44, length * 0.84), hull_c)
	part(p, Vector3(0, 0.56, -0.10), Vector3(width, 0.44, length * 0.86), hull_c)
	part(p, Vector3(0, 0.62, -0.10), Vector3(width + 0.04, 0.12, length * 0.84), stripe_c)
	# Tapered sculpted bow sections (+Z forward!)
	var bz1: float = length * 0.42
	part(p, Vector3(0, 0.48, bz1), Vector3(width * 0.74, 0.54, 0.72 * bow_extra), hull_c)
	part(p, Vector3(0, 0.56, bz1 + 0.46 * bow_extra), Vector3(width * 0.46, 0.50, 0.62 * bow_extra), hull_c)
	var bow_tip: MeshInstance3D = part(p, Vector3(0, 0.58, bz1 + 0.78 * bow_extra), Vector3(width * 0.30, 0.48, 0.48 * bow_extra), hull_c, 1)
	bow_tip.set_meta("no_bevel", true)
	# Recessed deck & white rub-rail gunwale
	part(p, Vector3(0, 0.82, -0.12), Vector3(width * 0.88, 0.12, length * 0.82), deck_c)
	part(p, Vector3(0, 0.86, bz1), Vector3(width * 0.66, 0.10, 0.66 * bow_extra), deck_c)
	for side in [-1, 1]:
		part(p, Vector3(side * (width * 0.49), 0.86, -0.10), Vector3(0.11, 0.14, length * 0.85), white)
		# Authentic maritime navigation lights: Port (left, +X) = Red, Starboard (right, -X) = Green!
		var nav_l: MeshInstance3D = part(p, Vector3(side * (width * 0.48), 1.02, bz1 - 0.15), Vector3(0.14, 0.14, 0.14), "ff3935" if side > 0 else "22c55e", 1)
		nav_l.set_meta("finish", "emissive_lamp")

func _build_boat(p, t: String, skin: Dictionary = {}) -> void:
	var c_over: String = str(skin.get("body", ""))
	if t == "fire_boat":
		var hull: String = c_over if c_over != "" else "e6322e"
		_build_boat_hull(p, hull, "fff7db", "8d99ae", 2.15, 4.1, 1.05)
		# Bow rubber push fender
		var bf: MeshInstance3D = part(p, Vector3(0, 0.58, 2.68), Vector3(0.75, 0.34, 0.28), ink, 1)
		bf.set_meta("finish", "matte_rubber")
		# Crisp white pilothouse with red roof trim & panoramic tinted windows
		part(p, Vector3(0, 1.44, -0.25), Vector3(1.52, 1.15, 1.85), "fff7db")
		part(p, Vector3(0, 2.06, -0.25), Vector3(1.64, 0.16, 1.98), hull)
		part(p, Vector3(0, 1.56, 0.68), Vector3(1.28, 0.46, 0.10), glass)
		part(p, Vector3(0, 1.56, -0.25), Vector3(1.58, 0.44, 1.38), glass)
		# Forward Chrome Water Cannon (WaterCannon pivot) + Elevated Roof Monitor (FireMonitor pivot)!
		var wc := Node3D.new()
		wc.name = "WaterCannon"
		wc.position = Vector3(0, 1.02, 1.45)
		p.add_child(wc)
		part(wc, Vector3(0, 0.18, 0), Vector3(0.28, 0.36, 0.28), hull, 2)
		var wn1: MeshInstance3D = part(wc, Vector3(0, 0.38, 0.32), Vector3(0.18, 0.72, 0.18), gray, 2)
		wn1.rotation.x = PI * 0.42
		wn1.set_meta("finish", "chrome_metal")
		var fm := Node3D.new()
		fm.name = "FireMonitor"
		fm.position = Vector3(0, 2.26, 0.22)
		p.add_child(fm)
		part(fm, Vector3(0, 0.14, 0), Vector3(0.24, 0.30, 0.24), hull, 2)
		var wn2: MeshInstance3D = part(fm, Vector3(0, 0.32, 0.34), Vector3(0.16, 0.68, 0.16), gray, 2)
		wn2.rotation.x = PI * 0.42
		wn2.set_meta("finish", "chrome_metal")
		# Rear yellow hose reel + twin side orange life rings + red/white strobe mast!
		var reel: MeshInstance3D = part(p, Vector3(0, 1.18, -1.55), Vector3(0.62, 0.78, 0.62), sun, 2)
		reel.rotation.z = PI * 0.5
		for side in [-1, 1]:
			part(p, Vector3(side * 0.80, 1.24, -0.65), Vector3(0.12, 0.48, 0.48), "ff6b2b", 1)
		part(p, Vector3(0, 2.55, -0.58), Vector3(0.16, 0.92, 0.16), white, 2)
		var l1: MeshInstance3D = part(p, Vector3(-0.34, 2.94, -0.58), Vector3(0.32, 0.22, 0.26), red)
		var l2: MeshInstance3D = part(p, Vector3(0.34, 2.94, -0.58), Vector3(0.32, 0.22, 0.26), "fff59a")
		l1.set_meta("finish", "emissive_lamp"); l2.set_meta("finish", "emissive_lamp")

	elif t == "police_boat":
		var hull: String = c_over if c_over != "" else "163268"
		_build_boat_hull(p, hull, "ffffff", "cbd5e1", 1.98, 4.35, 1.25)
		# Crisp gold police side chevrons + sleek raked pursuit interceptor cabin!
		for side in [-1, 1]:
			part(p, Vector3(side * 1.01, 0.64, 0.95), Vector3(0.06, 0.24, 0.46), "ffd440")
			part(p, Vector3(side * 0.72, 1.04, 1.35), Vector3(0.08, 0.22, 0.95), gray)
		part(p, Vector3(0, 1.28, -0.10), Vector3(1.42, 0.82, 1.85), "ffffff")
		var ws: MeshInstance3D = part(p, Vector3(0, 1.34, 0.88), Vector3(1.26, 0.56, 0.48), glass)
		ws.rotation.x = -0.45
		part(p, Vector3(0, 1.38, -0.10), Vector3(1.48, 0.38, 1.35), glass)
		part(p, Vector3(0, 1.72, -0.18), Vector3(1.48, 0.14, 1.65), hull)
		# Swept radar arch + Red & Blue Emergency Lightbar + Spinning BoatRadar!
		for side in [-1, 1]:
			rod(p, Vector3(side * 0.76, 1.25, -0.95), Vector3(side * 0.62, 2.25, -1.25), 0.12, "ffffff")
		part(p, Vector3(0, 2.24, -1.25), Vector3(1.36, 0.14, 0.22), "ffffff")
		var pb_l: MeshInstance3D = part(p, Vector3(-0.36, 2.42, -1.25), Vector3(0.42, 0.22, 0.24), red)
		var pb_r: MeshInstance3D = part(p, Vector3(0.36, 2.42, -1.25), Vector3(0.42, 0.22, 0.24), blue)
		pb_l.set_meta("finish", "emissive_lamp"); pb_r.set_meta("finish", "emissive_lamp")
		var rad := Node3D.new()
		rad.name = "BoatRadar"
		rad.position = Vector3(0, 1.92, -0.35)
		p.add_child(rad)
		part(rad, Vector3(0, 0.10, 0), Vector3(0.65, 0.12, 0.16), "ffffff")
		# Twin high-thrust stern outboard motors + spinning chrome propellers!
		for side in [-1, 1]:
			part(p, Vector3(side * 0.48, 0.82, -2.18), Vector3(0.36, 0.86, 0.46), ink)
			part(p, Vector3(side * 0.48, 1.18, -2.18), Vector3(0.38, 0.18, 0.48), "ffffff")
			var pr := Node3D.new()
			pr.name = "PropL" if side < 0 else "PropR"
			pr.position = Vector3(side * 0.48, 0.36, -2.44)
			p.add_child(pr)
			var bl: MeshInstance3D = part(pr, Vector3.ZERO, Vector3(0.38, 0.10, 0.08), gray)
			bl.set_meta("finish", "chrome_metal")

	elif t == "coast_guard_boat":
		var hull: String = c_over if c_over != "" else "ff6422"
		_build_boat_hull(p, hull, "ffffff", "e2e8f0", 2.12, 4.25, 1.15)
		# Classic Coast Guard diagonal navy/white racing slash on hull sides
		for side in [-1, 1]:
			var sl1: MeshInstance3D = part(p, Vector3(side * 1.07, 0.62, 0.65), Vector3(0.06, 0.44, 0.26), "1d4ed8")
			sl1.rotation.x = 0.42
			var sl2: MeshInstance3D = part(p, Vector3(side * 1.07, 0.62, 1.02), Vector3(0.06, 0.44, 0.42), "ffffff")
			sl2.rotation.x = 0.42
			# Bow safety rails
			rod(p, Vector3(side * 0.72, 0.90, 0.85), Vector3(side * 0.42, 1.14, 2.25), 0.06, "ffffff")
		# Enclosed all-weather rescue bridge with forward-raked offshore windshield
		part(p, Vector3(0, 1.48, 0.05), Vector3(1.56, 1.18, 1.80), "ffffff")
		part(p, Vector3(0, 2.10, 0.05), Vector3(1.66, 0.16, 1.92), hull)
		var rws: MeshInstance3D = part(p, Vector3(0, 1.62, 0.98), Vector3(1.34, 0.50, 0.14), glass)
		rws.rotation.x = 0.22
		part(p, Vector3(0, 1.60, 0.05), Vector3(1.62, 0.44, 1.32), glass)
		# Aft rescue deck with stacked bright orange life-rings!
		var lrs := Node3D.new()
		lrs.name = "LifeRingStack"
		lrs.position = Vector3(0, 1.04, -1.45)
		p.add_child(lrs)
		for ri in 3:
			part(lrs, Vector3(0, float(ri) * 0.18, 0), Vector3(0.68, 0.15, 0.68), "ff5924", 2)
			part(lrs, Vector3(0, float(ri) * 0.18, 0), Vector3(0.32, 0.17, 0.32), "ffffff", 2)
		# Tall rescue mast with BoatRadar & red/white flashing rescue strobes
		part(p, Vector3(0, 2.52, -0.35), Vector3(0.18, 0.85, 0.18), "ffffff", 2)
		var cg_rad := Node3D.new()
		cg_rad.name = "BoatRadar"
		cg_rad.position = Vector3(0, 2.96, -0.35)
		p.add_child(cg_rad)
		part(cg_rad, Vector3(0, 0, 0), Vector3(0.86, 0.14, 0.18), "ffffff")
		var cl1: MeshInstance3D = part(p, Vector3(-0.42, 2.28, 0.55), Vector3(0.28, 0.20, 0.24), red)
		var cl2: MeshInstance3D = part(p, Vector3(0.42, 2.28, 0.55), Vector3(0.28, 0.20, 0.24), "fff59a")
		cl1.set_meta("finish", "emissive_lamp"); cl2.set_meta("finish", "emissive_lamp")

	elif t == "tug_boat":
		var hull: String = c_over if c_over != "" else "f4b41a"
		_build_boat_hull(p, hull, "1e3a5f", "64748b", 2.48, 3.65, 0.72)
		# Giant rounded black bow push-fender + 6 black rubber tire fenders along sides!
		var push_f: MeshInstance3D = part(p, Vector3(0, 0.62, 2.18), Vector3(1.22, 0.54, 0.48), ink, 1)
		push_f.set_meta("finish", "matte_rubber")
		for side in [-1, 1]:
			for fi in 3:
				var fz: float = -1.15 + float(fi) * 1.05
				var tire: MeshInstance3D = part(p, Vector3(side * 1.28, 0.62, fz), Vector3(0.46, 0.22, 0.46), ink, 2)
				tire.rotation.z = PI * 0.5
				tire.set_meta("finish", "matte_rubber")
		# Stout rounded Tugboat wheelhouse + brass portholes + tall twin smokestacks!
		part(p, Vector3(0, 1.56, 0.25), Vector3(1.64, 1.32, 1.60), "fff7db")
		part(p, Vector3(0, 2.26, 0.25), Vector3(1.78, 0.18, 1.72), "e63946")
		part(p, Vector3(0, 1.72, 1.06), Vector3(1.36, 0.48, 0.10), glass)
		part(p, Vector3(0, 1.72, 0.25), Vector3(1.70, 0.46, 1.05), glass)
		for side in [-1, 1]:
			var st: MeshInstance3D = part(p, Vector3(side * 0.42, 2.65, -0.58), Vector3(0.46, 1.38, 0.46), "e63946", 2)
			st.set_meta("no_bevel", true)
			part(p, Vector3(side * 0.42, 3.22, -0.58), Vector3(0.48, 0.28, 0.48), ink, 2)
			part(p, Vector3(side * 0.42, 2.86, -0.58), Vector3(0.48, 0.16, 0.48), "ffd440", 2)
		# Heavy rear golden Tow Winch & swinging Tow Hook!
		var winch := Node3D.new()
		winch.name = "TowWinch"
		winch.position = Vector3(0, 1.15, -1.35)
		p.add_child(winch)
		var drum: MeshInstance3D = part(winch, Vector3(0, 0.12, 0), Vector3(0.48, 0.84, 0.48), "ffd440", 2)
		drum.rotation.z = PI * 0.5
		part(winch, Vector3(0, 0.22, -0.38), Vector3(0.24, 0.24, 0.44), "e63946", 1)
		var bp := Node3D.new()
		bp.name = "BeaconPivot"
		bp.position = Vector3(0, 2.50, 0.55)
		p.add_child(bp)
		var amb: MeshInstance3D = part(bp, Vector3(0, 0.10, 0), Vector3(0.32, 0.28, 0.32), "ffb703", 2)
		amb.set_meta("finish", "emissive_lamp")

	elif t == "hovercraft":
		var hull: String = c_over if c_over != "" else "22c1c3"
		# Wide inflatable matte-rubber air-cushion skirt with rounded cushion lobes!
		var skirt: MeshInstance3D = part(p, Vector3(0, 0.34, 0.0), Vector3(2.58, 0.54, 4.15), "1f2937")
		skirt.set_meta("finish", "matte_rubber")
		for side in [-1, 1]:
			for li in 5:
				var lobe: MeshInstance3D = part(p, Vector3(side * 1.24, 0.30, -1.55 + float(li) * 0.78), Vector3(0.38, 0.48, 0.62), "111827", 1)
				lobe.set_meta("finish", "matte_rubber")
		var bow_sk: MeshInstance3D = part(p, Vector3(0, 0.32, 2.05), Vector3(2.22, 0.48, 0.58), "111827", 1)
		bow_sk.set_meta("finish", "matte_rubber")
		# Sleek Aqua & Sunny-Yellow Aerodynamic Deck & Bubble Cockpit!
		part(p, Vector3(0, 0.72, 0.05), Vector3(2.25, 0.28, 3.65), hull)
		part(p, Vector3(0, 0.88, 0.05), Vector3(2.30, 0.10, 3.50), "ffd440")
		part(p, Vector3(0, 1.28, 0.45), Vector3(1.56, 0.88, 1.95), "fff7db")
		part(p, Vector3(0, 1.38, 1.22), Vector3(1.38, 0.58, 0.72), glass, 1)
		part(p, Vector3(0, 1.38, 0.45), Vector3(1.62, 0.42, 1.25), glass)
		part(p, Vector3(0, 1.76, 0.32), Vector3(1.48, 0.14, 1.52), "ff6b2b")
		# Twin Giant Rear Ducted Propulsion Fans + Fast-Spinning Rotors + Steering Rudders!
		for side in [-1, 1]:
			var fx: float = side * 0.64
			var duct: MeshInstance3D = part(p, Vector3(fx, 1.56, -1.32), Vector3(1.16, 0.48, 1.16), "ffd440", 2)
			duct.rotation.x = PI * 0.5
			var inner: MeshInstance3D = part(p, Vector3(fx, 1.56, -1.32), Vector3(0.96, 0.52, 0.96), "1e293b", 2)
			inner.rotation.x = PI * 0.5
			var fan := Node3D.new()
			fan.name = "HoverFanL" if side < 0 else "HoverFanR"
			fan.position = Vector3(fx, 1.56, -1.32)
			p.add_child(fan)
			for bi in 2:
				var fb: MeshInstance3D = part(fan, Vector3.ZERO, Vector3(0.86, 0.16, 0.06), "e2e8f0")
				fb.rotation.z = float(bi) * PI * 0.5
				fb.set_meta("finish", "chrome_metal")
			# Twin vertical orange steering rudders behind each fan!
			part(p, Vector3(fx, 1.56, -1.78), Vector3(0.10, 0.92, 0.36), "ff6b2b")
		var hbp := Node3D.new()
		hbp.name = "BeaconPivot"
		hbp.position = Vector3(0, 1.98, 0.32)
		p.add_child(hbp)
		var hamb: MeshInstance3D = part(hbp, Vector3(0, 0.08, 0), Vector3(0.32, 0.24, 0.32), "ffb703", 2)
		hamb.set_meta("finish", "emissive_lamp")

	else: # mail_ferry
		var hull: String = c_over if c_over != "" else "1d4ed8"
		# Wide double-deck Island Mail Ferry with crisp white upper hull & red postal stripe!
		part(p, Vector3(0, 0.34, -0.10), Vector3(2.26, 0.48, 4.10), hull)
		part(p, Vector3(0, 0.64, -0.10), Vector3(2.38, 0.42, 4.20), "f7f9fc")
		part(p, Vector3(0, 0.58, -0.10), Vector3(2.42, 0.12, 4.18), "e63946")
		part(p, Vector3(0, 0.88, -0.10), Vector3(2.14, 0.12, 3.95), "cbd5e1")
		for side in [-1, 1]:
			part(p, Vector3(side * 1.14, 1.08, -0.10), Vector3(0.12, 0.32, 3.85), "f7f9fc")
			var ml_nav: MeshInstance3D = part(p, Vector3(side * 1.15, 1.32, 1.72), Vector3(0.14, 0.14, 0.14), "ff3935" if side > 0 else "22c55e", 1)
			ml_nav.set_meta("finish", "emissive_lamp")
		# Hinged Yellow Bow Loading Ramp (FerryRamp pivot lowers down on mail drop or honk!)
		var ramp := Node3D.new()
		ramp.name = "FerryRamp"
		ramp.position = Vector3(0, 0.84, 1.98)
		p.add_child(ramp)
		part(ramp, Vector3(0, 0.46, 0.14), Vector3(1.68, 0.92, 0.14), "ffb421")
		part(ramp, Vector3(0, 0.46, 0.22), Vector3(1.52, 0.14, 0.06), ink)
		# Open forward cargo deck loaded with colorful island mail parcels & classic blue mailbox!
		var parcel := Node3D.new()
		parcel.name = "MailParcel"
		parcel.position = Vector3(0.0, 1.09, 0.92)
		p.add_child(parcel)
		part(parcel, Vector3(-0.38, 0.14, 0.10), Vector3(0.56, 0.46, 0.54), "d4a373")
		part(parcel, Vector3(-0.38, 0.14, 0.10), Vector3(0.58, 0.10, 0.56), "e63946")
		part(parcel, Vector3(0.32, 0.12, 0.18), Vector3(0.48, 0.40, 0.48), "e9c46a")
		part(parcel, Vector3(0.32, 0.12, 0.18), Vector3(0.50, 0.09, 0.50), hull)
		# Blue postal collection box on deck
		part(p, Vector3(0.66, 1.24, -0.05), Vector3(0.46, 0.64, 0.42), hull)
		part(p, Vector3(0.66, 1.56, -0.05), Vector3(0.46, 0.26, 0.42), hull, 2)
		# Aft raised white bridge deckhouse + postal envelope emblem + spinning amber BeaconPivot!
		part(p, Vector3(0, 1.58, -1.05), Vector3(1.72, 1.28, 1.48), "f7f9fc")
		part(p, Vector3(0, 2.26, -1.05), Vector3(1.84, 0.16, 1.62), hull)
		part(p, Vector3(0, 1.78, -0.30), Vector3(1.48, 0.46, 0.10), glass)
		part(p, Vector3(0, 1.78, -1.05), Vector3(1.78, 0.44, 1.02), glass)
		var fbp := Node3D.new()
		fbp.name = "BeaconPivot"
		fbp.position = Vector3(0, 2.48, -1.05)
		p.add_child(fbp)
		var famb: MeshInstance3D = part(fbp, Vector3(0, 0.08, 0), Vector3(0.30, 0.24, 0.30), "ffb703", 2)
		famb.set_meta("finish", "emissive_lamp")

func decorate(p,t):
	var drv=Sprite3D.new()
	drv.name="Driver"
	var drv_emoji="👦" if GameManager.slot=="Ezra" else ("🧒" if GameManager.slot=="Liam" else "⭐")
	drv.texture=load("res://art/"+str(drv_emoji.unicode_at(0))+".svg")
	drv.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	drv.pixel_size=0.0036
	drv.render_priority=3
	p.add_child(drv)
	if t.ends_with("helicopter"):
		drv.position=Vector3(0,1.52,1.15)
	elif is_boat_type(t):
		drv.position=Vector3(0,1.76 if t=="mail_ferry" else (1.55 if t=="police_boat" else 1.68),-0.85 if t=="mail_ferry" else 0.18)
	elif t=="mail_truck":
		drv.position=Vector3(0,1.62,1.12)
	else:
		var cop=t=="police_car"
		drv.position=Vector3(0,1.32 if cop else 1.68,0.85 if cop else 1.52)

	var d_idx=int(GameManager.item(t).get("decal",0))
	if d_idx>0 and d_idx<GameManager.DECALS.size() and GameManager.unlocked(GameManager.DECALS[d_idx]):
		var d_icon=GameManager.DECALS[d_idx].icon
		var d_tex=load("res://art/"+str(d_icon.unicode_at(0))+".svg")
		for side in [-1,1]:
			var dec=Sprite3D.new()
			dec.name="Decal_"+str(side)
			dec.texture=d_tex
			dec.pixel_size=0.0044
			dec.rotation.y=side*PI/2
			p.add_child(dec)
			if t.ends_with("helicopter"):
				dec.position=Vector3(side*0.95,1.25,-0.25)
			elif is_boat_type(t):
				dec.position=Vector3(side*1.12,0.72,0.15)
			else:
				dec.position=Vector3(side*1.04,1.02 if t=="police_car" else 1.28,-0.85)

	var i=int(GameManager.item(t).topper)
	if i<=0 or not GameManager.unlocked(GameManager.toppers[i]):return
	var icon=GameManager.toppers[i].icon
	var n=Sprite3D.new()
	n.name="Topper"
	n.texture=load("res://art/"+str(icon.unicode_at(0))+".svg")
	n.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	n.pixel_size=0.0067
	n.no_depth_test=true
	n.render_priority=5
	p.add_child(n)
	n.position=Vector3(0,3.18,0.5) if t.ends_with("helicopter") else (Vector3(0,3.05,-0.25) if is_boat_type(t) else (Vector3(0,3.15,0.55) if t=="mail_truck" else Vector3(0,2.84 if t!="police_car" else 2.38,0.72)))
func _build_space_vehicle(p: Node3D, t: String, skin: Dictionary = {}) -> void:
	var c_over: String = str(skin.get("body", skin.get("color", "")))
	if t == "moon_rover":
		var body_c: String = c_over if c_over != "" else "f8fafc"
		var foil_c: String = "ffd440"
		# Gold-foil scientific lunar chassis + pressurized bubble cab + solar wing arrays!
		part(p, Vector3(0, 0.72, 0.0), Vector3(1.88, 0.56, 3.65), foil_c)
		part(p, Vector3(0, 1.06, -0.35), Vector3(1.76, 0.52, 2.25), body_c)
		part(p, Vector3(0, 1.56, 0.72), Vector3(1.52, 0.94, 1.48), "1e293b", 1)
		part(p, Vector3(0, 1.62, 1.24), Vector3(1.36, 0.62, 0.54), "72e1ff", 1) # Panoramic space visor!
		# Dual Blue Solar Wing Panels flanking the rover!
		for s in [-1, 1]:
			part(p, Vector3(s * 1.46, 1.32, -0.85), Vector3(1.12, 0.08, 1.52), "2563eb")
			part(p, Vector3(s * 1.46, 1.37, -0.85), Vector3(1.02, 0.04, 1.42), "38bdf8")
			var hl: MeshInstance3D = part(p, Vector3(s * 0.62, 0.86, 1.86), Vector3(0.34, 0.34, 0.14), "6df3c8", 1)
			hl.set_meta("headlight", true)
			hl.set_meta("hl_base", Vector3(0.34, 0.34, 0.14))
			hl.set_meta("finish", "emissive_lamp")
		# Rotating Lunar Satellite Radar Dish!
		var dish := Node3D.new()
		dish.name = "MoonDish"
		dish.position = Vector3(0, 1.92, -0.95)
		p.add_child(dish)
		part(dish, Vector3(0, 0.25, 0), Vector3(0.18, 0.65, 0.18), gray, 2)
		part(dish, Vector3(0, 0.65, 0.18), Vector3(1.15, 0.24, 1.15), "e2e8f0", 2).rotation.x = 0.65
		var tip: MeshInstance3D = part(dish, Vector3(0, 0.82, 0.42), Vector3(0.24, 0.24, 0.24), "ff66b2", 1)
		tip.set_meta("finish", "emissive_lamp")
		# 6 Oversized Gold-Rimmed Lunar Mesh Wheels!
		for az in [-1.36, 0.0, 1.36]:
			wheel(p, 1.14, az, 0.54, foil_c, az > 0.5)
	else: # space_shuttle
		var hull_c: String = c_over if c_over != "" else "f8fafc"
		# Iconic Rescue Space Shuttle Orbiter with Delta Wings, Tail Fin & Twin Plasma Thrusters!
		part(p, Vector3(0, 0.92, 0.15), Vector3(1.68, 1.18, 3.85), hull_c, 1)
		part(p, Vector3(0, 0.52, 0.15), Vector3(1.56, 0.34, 3.65), "1e293b") # Thermal belly tiles
		part(p, Vector3(0, 0.88, 2.15), Vector3(1.12, 0.84, 1.25), "1e293b", 1) # Heat-shield nosecone
		part(p, Vector3(0, 1.36, 1.12), Vector3(1.24, 0.48, 0.92), "72e1ff", 1) # Orbital flight deck windows
		# Wide Swept Delta Wings with Red Rescue Stripes!
		part(p, Vector3(0, 0.72, -0.55), Vector3(4.85, 0.20, 2.25), hull_c)
		part(p, Vector3(0, 0.84, -0.75), Vector3(4.55, 0.08, 0.52), "ff424b")
		for s in [-1, 1]:
			part(p, Vector3(s * 2.42, 0.98, -1.15), Vector3(0.16, 0.64, 0.95), "2563eb") # Wingtip winglets
		# Tall Vertical Rescue Tail Stabilizer
		part(p, Vector3(0, 2.12, -1.42), Vector3(0.26, 1.85, 1.35), "ff424b")
		part(p, Vector3(0, 2.22, -1.35), Vector3(0.30, 0.45, 0.95), "ffd440")
		# Glowing Twin Plasma Engine Nozzles!
		var fl_r := Node3D.new()
		fl_r.name = "ShuttleFlames"
		fl_r.position = Vector3(0, 0.92, -1.92)
		p.add_child(fl_r)
		for s in [-0.46, 0.46]:
			part(p, Vector3(s, 0.92, -1.85), Vector3(0.58, 0.58, 0.65), "334155", 2).rotation.x = PI * 0.5
			var pl: MeshInstance3D = part(fl_r, Vector3(s, 0.0, -0.68), Vector3(0.46, 0.46, 1.35), "38bdf8", 4)
			pl.rotation.x = -PI * 0.5
			pl.set_meta("finish", "emissive_lamp")
			var cr: MeshInstance3D = part(fl_r, Vector3(s, 0.0, -0.45), Vector3(0.28, 0.28, 0.82), "ffd440", 4)
			cr.rotation.x = -PI * 0.5
			cr.set_meta("finish", "emissive_lamp")


func _build_safari_jeep(p: Node3D, skin: Dictionary = {}) -> void:
	var c_over: String = str(skin.get("body", skin.get("color", "")))
	var body_c: String = c_over if c_over != "" else "d4a359" # Classic Khaki Safari Explorer!
	var stripe_c: String = "22c55e"
	# Lifted 4x4 Safari Jeep Body + Bold Green Jungle Stripes + Front Brush Guard!
	part(p, Vector3(0, 0.78, 0.0), Vector3(1.92, 0.68, 3.72), body_c)
	part(p, Vector3(0, 0.88, 0.0), Vector3(1.98, 0.24, 3.55), stripe_c)
	part(p, Vector3(0, 1.18, 1.15), Vector3(1.74, 0.36, 1.35), body_c) # Hood
	# Open-Air Roll Cage + Canvas Canopy Roof + Roof Expedition Rack!
	part(p, Vector3(0, 1.56, 0.56), Vector3(1.58, 0.62, 0.08), glass) # Windshield
	for s in [-0.78, 0.78]:
		rod(p, Vector3(s, 1.12, 0.54), Vector3(s, 2.04, 0.42), 0.11, ink)
		rod(p, Vector3(s, 1.12, -1.55), Vector3(s, 2.04, -1.55), 0.11, ink)
		rod(p, Vector3(s, 2.04, 0.42), Vector3(s, 2.04, -1.55), 0.11, ink)
	part(p, Vector3(0, 2.12, -0.56), Vector3(1.78, 0.18, 2.14), "fff7db") # Safari canvas top!
	# Roof Cargo Rack + Yellow Expedition Pack + Twin Amber Spotlights!
	part(p, Vector3(-0.32, 2.38, -0.78), Vector3(0.76, 0.38, 0.72), "ff832a")
	part(p, Vector3(0.42, 2.34, -0.82), Vector3(0.58, 0.30, 0.62), "38bdf8")
	for s in [-0.52, 0.52]:
		var sl: MeshInstance3D = part(p, Vector3(s, 2.26, 0.52), Vector3(0.28, 0.24, 0.22), "ffd440", 1)
		sl.set_meta("finish", "emissive_lamp")
	# Heavy Front Brush Guard + Round Glowing Headlights!
	part(p, Vector3(0, 0.68, 1.98), Vector3(1.96, 0.24, 0.24), ink)
	for s in [-0.54, 0.54]:
		part(p, Vector3(s, 0.92, 2.02), Vector3(0.12, 0.58, 0.12), ink)
		var hl: MeshInstance3D = part(p, Vector3(s * 1.18, 0.96, 1.92), Vector3(0.36, 0.36, 0.14), "fff5b3", 1)
		hl.set_meta("headlight", true)
		hl.set_meta("hl_base", Vector3(0.36, 0.36, 0.14))
		hl.set_meta("finish", "emissive_lamp")
	# Spare Off-Road Tire mounted on rear tailgate!
	var sp_t: MeshInstance3D = part(p, Vector3(0, 1.12, -1.96), Vector3(0.95, 0.34, 0.95), "222c3c", 2)
	sp_t.rotation.x = PI * 0.5
	sp_t.set_meta("finish", "matte_rubber")
	var sp_r: MeshInstance3D = part(p, Vector3(0, 1.12, -2.02), Vector3(0.52, 0.36, 0.52), "ffd440", 2)
	sp_r.rotation.x = PI * 0.5
	# 4 Big Off-Road Knobby Tires!
	for az in [-1.22, 1.22]:
		wheel(p, 1.08, az, 0.58, "ffd440", az > 0.0)


func animate(p,dt,state:Dictionary={}):
	if p.has_node("CustomBody"):
		custom_builder.animate_custom(p,dt,state)
	var t_ms:float=Time.get_ticks_msec()*0.001
	if p.has_node("MoonDish"):
		p.get_node("MoonDish").rotation.y+=dt*2.4
	if p.has_node("ShuttleFlames"):
		var sf:Node3D=p.get_node("ShuttleFlames")
		var boost_s:float=1.35+sin(t_ms*28.0)*0.25 if float(state.get("speed",0.0))>2.5 else 0.72+sin(t_ms*11.0)*0.12
		sf.scale=Vector3(1.0,1.0,boost_s)
	var is_landed:bool=bool(state.get("landed",false))
	var spd:float=float(state.get("speed",0.0))
	if p.has_node("MainRotor"):
		var r_spd:float=3.5 if is_landed else 19.0
		p.get_node("MainRotor").rotation.y+=dt*r_spd
		p.get_node("TailRotor").rotation.x+=dt*(r_spd*1.35)
		if p.has_node("RotorBlur"):
			p.get_node("RotorBlur").visible=not is_landed
	if p.has_node("AttachPivot"):
		var att=p.get_node("AttachPivot")
		var swing_amp:float=0.04 if is_landed else clampf(0.08+spd*0.018,0.08,0.28)
		att.rotation.z=sin(t_ms*3.4)*swing_amp
		att.rotation.x=-clampf(spd*0.02,0.0,0.24) if not is_landed else 0.0
	if p.has_node("SearchlightPivot"):
		p.get_node("SearchlightPivot").rotation.y=sin(t_ms*1.9)*0.55
	if p.has_node("Topper"):
		p.get_node("Topper").offset.y=sin(t_ms*4.0)*10
	if p.has_node("BeaconPivot"):
		var b_rate:float=9.0 if bool(state.get("siren",false)) else 3.2
		p.get_node("BeaconPivot").rotation.y+=dt*b_rate
	if p.has_node("BoatRadar"):
		p.get_node("BoatRadar").rotation.y+=dt*(5.5 if bool(state.get("siren",false)) else 2.6)
	if p.has_node("HoverFanL") and p.has_node("HoverFanR"):
		var f_spd:float=14.0+spd*1.8
		p.get_node("HoverFanL").rotation.z+=dt*f_spd
		p.get_node("HoverFanR").rotation.z-=dt*f_spd
	if p.has_node("PropL") and p.has_node("PropR"):
		var p_spd:float=8.0+spd*2.2
		p.get_node("PropL").rotation.z+=dt*p_spd
		p.get_node("PropR").rotation.z-=dt*p_spd
	if p.has_node("WaterCannon"):
		var spraying_b:bool=bool(state.get("spray",false))
		var wc=p.get_node("WaterCannon")
		wc.rotation.y=lerpf(wc.rotation.y,sin(t_ms*3.4)*0.36 if spraying_b else 0.0,minf(1.0,dt*8.0))
		wc.rotation.x=lerpf(wc.rotation.x,-0.25 if spraying_b else 0.0,minf(1.0,dt*8.0))
	if p.has_node("FireMonitor"):
		var spraying_m:bool=bool(state.get("spray",false))
		var fm=p.get_node("FireMonitor")
		fm.rotation.y=lerpf(fm.rotation.y,-sin(t_ms*3.4)*0.32 if spraying_m else 0.0,minf(1.0,dt*8.0))
	if p.has_node("FerryRamp"):
		var ramp_t:float=float(state.get("mail",0.0))
		var drop_a:float=sin(clampf(ramp_t,0.0,1.0)*PI)*1.28
		var fr=p.get_node("FerryRamp")
		fr.rotation.x=lerpf(fr.rotation.x,drop_a,minf(1.0,dt*10.0))
	if p.has_node("TowWinch"):
		var tw_n=p.get_node("TowWinch")
		tw_n.rotation.y=sin(t_ms*2.8)*(0.26 if bool(state.get("towing",false)) else 0.05)
	if p.has_node("MailDoorPivot"):
		var mt:float=float(state.get("mail",0.0))
		var open_a:float=sin(clampf(mt,0.0,1.0)*PI)
		var md=p.get_node("MailDoorPivot")
		md.position.y=lerpf(md.position.y,1.44+open_a*0.58,minf(1.0,dt*12.0))
		md.scale.y=lerpf(md.scale.y,maxf(0.18,1.0-open_a*0.78),minf(1.0,dt*12.0))
		if p.has_node("MailParcel"):
			var mp=p.get_node("MailParcel")
			mp.position.z=lerpf(mp.position.z,-1.36-open_a*0.72,minf(1.0,dt*12.0))
			mp.position.y=lerpf(mp.position.y,1.09+open_a*0.18,minf(1.0,dt*12.0))
	if p.has_node("RearDoorPivotL") and p.has_node("RearDoorPivotR"):
		var s_open:bool=bool(state.get("stretcher",false))
		var dl=p.get_node("RearDoorPivotL")
		var dr=p.get_node("RearDoorPivotR")
		dl.rotation.y=lerpf(dl.rotation.y,-1.95 if s_open else 0.0,minf(1.0,dt*8.0))
		dr.rotation.y=lerpf(dr.rotation.y,1.95 if s_open else 0.0,minf(1.0,dt*8.0))
	if p.has_node("BoomPivot"):
		var bp=p.get_node("BoomPivot")
		var towing:bool=bool(state.get("towing",false))
		bp.rotation.x=lerpf(bp.rotation.x,-0.24 if towing else 0.0,minf(1.0,dt*6.0))
		if bp.has_node("HookSwing"):
			var hk=bp.get_node("HookSwing")
			hk.rotation.z=sin(t_ms*3.8)*(0.18 if towing else (0.05+minf(0.14,spd*0.012)))
	if p.has_node("LadderPivot"):
		var lp=p.get_node("LadderPivot")
		var spraying:bool=bool(state.get("spray",false))
		var target_x:float=-0.46+sin(t_ms*5.0)*0.06 if spraying else 0.0
		var target_y:float=sin(t_ms*2.2)*0.24 if spraying else 0.0
		lp.rotation.x=lerpf(lp.rotation.x,target_x,minf(1.0,dt*6.0))
		lp.rotation.y=lerpf(lp.rotation.y,target_y,minf(1.0,dt*6.0))
	if p.has_node("BedPivot"):
		var bp=p.get_node("BedPivot")
		var dumped:bool=bool(state.get("dumped",false))
		bp.rotation.x=lerpf(bp.rotation.x,-0.55 if dumped else 0.0,minf(1.0,dt*6.0))
		if bp.has_node("DirtLoad"):
			bp.get_node("DirtLoad").visible=not dumped
	if p.has_node("ArmPivot"):
		var ap=p.get_node("ArmPivot")
		var dig_t:float=float(state.get("dig",0.0))
		var target_a:float=sin(dig_t*PI)*0.48 if dig_t>0.0 else 0.0
		ap.rotation.x=lerpf(ap.rotation.x,target_a,minf(1.0,dt*10.0))
		if ap.has_node("BucketPivot"):
			var bkt=ap.get_node("BucketPivot")
			bkt.rotation.x=lerpf(bkt.rotation.x,-sin(dig_t*PI)*0.75 if dig_t>0.0 else 0.0,minf(1.0,dt*12.0))
	if p.has_node("BladePivot"):
		var bl=p.get_node("BladePivot")
		var shove_t:float=float(state.get("shove",0.0))
		var target_z:float=sin(shove_t*PI)*0.42 if shove_t>0.0 else 0.0
		bl.position.z=lerpf(bl.position.z,2.0+target_z,minf(1.0,dt*12.0))
		bl.rotation.x=lerpf(bl.rotation.x,-target_z*0.35,minf(1.0,dt*12.0))
	# Playful subtle headlight blink when parked or in showcase (preserves round 1:1 headlights!)
	var blink:bool=fposmod(t_ms,4.5)<0.16
	for child in p.get_children():
		if child is MeshInstance3D and child.has_meta("headlight"):
			var h_base:Vector3=child.get_meta("hl_base",Vector3(0.36,0.23,0.09))
			child.scale=h_base*1.18 if (bool(state.get("idle",false)) and blink) else h_base

# A small rounded edge catches light on the toy cabins. Share meshes by size.
static var beveled={}
func rounded_block(size):
	if beveled.has(size):return beveled[size]
	var radius=minf(.095,size[size.min_axis_index()]*.23)
	var core=size*.5-Vector3.ONE*radius
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u=(axis+1)%3
		var v=(axis+2)%3
		for side in [-1,1]:
			var xs=[-size[u]*.5,-core[u],core[u],size[u]*.5]
			var ys=[-size[v]*.5,-core[v],core[v],size[v]*.5]
			for j in 3:
				for k in 3:
					for index in ([0,2,1,2,3,1] if side==1 else [0,1,2,2,1,3]):
						var pos=Vector3.ZERO
						pos[axis]=side*size[axis]*.5
						pos[u]=xs[j+index%2]
						pos[v]=ys[k+index/2]
						var inner=pos.clamp(-core,core)
						var normal=(pos-inner).normalized()
						surface.set_normal(normal)
						surface.add_vertex(inner+radius*normal)
	surface.index()
	beveled[size]=surface.commit()
	return beveled[size]
