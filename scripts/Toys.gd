extends RefCounted
const ink="203354"
const white="fff7db"
const sun="ffb421"
const red="ff3935"
const glass="72e1ff"
const blue="2375ee"
const gray="99b7cc"
var mats={}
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
		mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode=BaseMaterial3D.SPECULAR_TOON
		mat.roughness=0.48
		mat.metallic=0.06
		mat.rim_enabled=true
		mat.rim=0.35
		mat.rim_tint=0.55
		mats[c]=mat
	return mats[c]
func part(parent,pos,size,c,roundness=0):
	var n=MeshInstance3D.new()
	n.mesh=_get_shared_mesh(roundness)
	n.scale=size
	n.material_override=get_mat(c)
	parent.add_child(n)
	n.position=pos
	return n
func rod(p,a,b,w,c):
	var d=b-a
	var n=part(p,(a+b)/2,Vector3(w,d.length(),w),c)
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


func truck(p,t,skin: Dictionary = {}):
	_build_truck(p,t,skin)
	if not t.ends_with("helicopter"):
		for side in [-1,1]:
			part(p,Vector3(side*.69,.79,-1.93),Vector3(.34,.21,.1),"fa454c")
			part(p,Vector3(side*.94,1.33,1.39),Vector3(.18,.28,.22),ink)
			part(p,Vector3(side*.95,1.36,1.41),Vector3(.19,.15,.21),gray)
			part(p,Vector3(side*.87,1.44 if t!="police_car" else 1.2,.8 if t!="police_car" else .12),Vector3(.09,.55,.08),ink)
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
		if mesh.mesh is BoxMesh and mesh.scale[mesh.scale.min_axis_index()]>.18:
			mesh.mesh=rounded_block(mesh.scale)
			mesh.scale=Vector3.ONE
		mesh.set_meta("paint_id",str(i))
		if colors.has(str(i)):
			paint_piece(mesh,colors[str(i)])
		elif fill_val!="":
			paint_piece(mesh,fill_val)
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
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode=BaseMaterial3D.SPECULAR_TOON
	mat.roughness=0.45
	mat.metallic=0.08
	mat.rim_enabled=true
	mat.rim=0.38
	mat.rim_tint=0.55
	var s:=str(color)
	if s.begins_with("pat:"):
		mat.albedo_texture=get_pattern_texture(s.substr(4))
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3(0.42,0.42,0.42)
		mat.albedo_color=Color.WHITE
	else:
		mat.albedo_color=Color(s)
	mesh.material_override=mat
func _build_truck(p, t, skin: Dictionary = {}):
	if t.ends_with("helicopter"):
		_build_helicopter(p,t,skin)
		return
	var work = t in ["bulldozer", "excavator", "dump_truck", "crane"]
	var defaults = {
		"fire_truck": red, "ambulance": white, "police_car": blue, "mail_truck": white,
		"tow_truck": "04ac9e", "excavator": sun, "bulldozer": "ff7925",
		"dump_truck": "80bc32", "crane": "ffc424"
	}
	var c: String = skin.get("body", defaults[t])
	var trim: String = skin.get("trim", "") # Empty = use original accent colors
	var rim: String = skin.get("wheels", gray)

	var accent_sun: String = trim if trim != "" else sun
	var accent_white: String = trim if trim != "" else white

	var cop = t == "police_car"
	var z = 0.26 if cop else 0.94
	var top = 1.58 if cop else 2.02

	part(p, Vector3(0, 0.66, 0), Vector3(1.85, 0.64, 3.8), c)
	part(p, Vector3(0, 0.46, 1.95), Vector3(1.92, 0.23, 0.18), gray)
	part(p, Vector3(0, 0.75, 1.93), Vector3(0.83, 0.25, 0.06), ink)
	part(p, Vector3(0, (top + 0.9) / 2, z), Vector3(1.68, top - 0.9, 1.68), ink)
	part(p, Vector3(0, top - 0.4, z + 0.85), Vector3(1.48, 0.54, 0.05), glass)
	part(p, Vector3(0, top, z), Vector3(1.86, 0.14, 1.85), accent_white if cop else c)

	for s in [-1, 1]:
		var hl = part(p, Vector3(s * 0.67, 0.78, 1.93), Vector3(0.36, 0.23, 0.09), "fff59a")
		hl.set_meta("headlight", true)
		part(p, Vector3(s * 0.85, top - 0.4, z), Vector3(0.05, 0.52, 1.45), glass)
		part(p, Vector3(s * 0.95, 0.75, -1.24), Vector3(0.12, 0.2, 1.14), accent_white)
		if cop:
			part(p, Vector3(s * 0.93, 0.86, 0.15), Vector3(0.08, 0.56, 1.38), accent_white)
			part(p, Vector3(s, 0.89, 0.15), Vector3(0.06, 0.41, 0.41), accent_sun).rotation.x = 0.785
		if work:
			part(p, Vector3(s * 0.59, top + 0.2, z), Vector3(0.28, 0.32, 0.28), accent_sun, 2)
		else:
			part(p, Vector3(s * 0.39, top + 0.18, z), Vector3(0.74, 0.25, 0.35), red if s == 1 else blue)

	for a in [-1.21, 1.21]:
		wheel(p, 0.92, a, 0.48, rim, a > 0.0 and not (t in ["excavator", "bulldozer"]))
	if t in ["excavator", "bulldozer"]:
		for s in [-1, 1]:
			part(p, Vector3(s * 0.92, 0.44, 0), Vector3(0.35, 0.85, 2.48), ink)
		wheel(p, 0.92, 0, 0.44, rim)

	match t:
		"ambulance", "fire_truck", "mail_truck":
			part(p, Vector3(0, 1.48, -1), Vector3(1.95, 1.31, 1.98), c)
			for s in [-1, 1]:
				if t == "mail_truck":
					part(p, Vector3(s, 1.5, -1), Vector3(.07,.22,1.92), "2357c9")
					part(p, Vector3(s, 1.25, -1), Vector3(.07,.14,1.92), "e63946")
					if s == 1:part(p, Vector3(0, 2.25, -0.2), Vector3(.55,.28,.55), "ffd440")
				elif t == "ambulance":
					for size in [Vector3(0.08, 0.88, 0.29), Vector3(0.09, 0.29, 0.88)]:
						part(p, Vector3(s, 1.58, -1), size, trim if trim != "" else red)
				else:
					for i in 4:
						part(p, Vector3(s, 1.15 + i * 0.2, -1), Vector3(0.04, 0.15, 1.48), gray)
			if t == "fire_truck":
				var ladder := Node3D.new()
				ladder.name = "LadderPivot"
				ladder.position = Vector3(0, 2.42, -1.5)
				p.add_child(ladder)
				for s in [-1, 1]:
					part(ladder, Vector3(s * 0.52, 0.0, 1.5), Vector3(0.13, 0.16, 4.55), accent_white)
				for i in 10:
					part(ladder, Vector3(0, 0.01, -0.5 + i * 0.45), Vector3(1, 0.1, 0.1), accent_white)
		"tow_truck", "crane":
			var a = Vector3(0, 1, -0.36)
			var b = Vector3(0, 3.25, -2.7) if work else Vector3(0, 2.36, -2.34)
			rod(p, a, b, 0.33, accent_sun)
			rod(p, Vector3(0, 1, -1.7), a.lerp(b, 0.6), 0.15, ink)
			rod(p, b, Vector3(0, 1.34, b.z), 0.08, ink)
			part(p, Vector3(0, 1.25, b.z), Vector3(0.42, 0.42, 0.42), red, 1)
			if work:
				part(p, Vector3(0, 1.31, -0.79), Vector3(1.85, 0.68, 1.63), ink)
				for i in 4:
					part(p, Vector3(0, 1.32, -0.22 - i * 0.38), Vector3(1.89, 0.53, 0.18), accent_sun).rotation.x = 0.4
		"excavator":
			part(p, Vector3(0, 1.34, -1), Vector3(1.8, 0.76, 1.72), c)
			var arm := Node3D.new()
			arm.name = "ArmPivot"
			arm.position = Vector3(0.8, 1.0, 1.0)
			p.add_child(arm)
			rod(arm, Vector3.ZERO, Vector3(0, 2.05, 1.28), 0.32, accent_sun)
			rod(arm, Vector3(0, 2.05, 1.28), Vector3(0, 0.18, 2.1), 0.31, accent_sun)
			part(arm, Vector3(0, 0.0, 2.05), Vector3(1.28, 0.8, 0.84), ink).rotation.x = 0.45
		"dump_truck":
			var bed := Node3D.new()
			bed.name = "BedPivot"
			bed.position = Vector3(0, 1.0, -2.0)
			p.add_child(bed)
			for s in [-1, 1]:
				part(bed, Vector3(s * 0.96, 0.62, 0.82), Vector3(0.18, 1.24, 2.36), accent_sun)
				for i in 4:
					part(bed, Vector3(s * 1.07, 0.62, 1.7 - i * 0.54), Vector3(0.1, 1, 0.11), "e17b15")
			part(bed, Vector3(0, 0.56, -0.28), Vector3(2, 1.23, 0.17), accent_sun)
			var dirt = part(bed, Vector3(0, 0.7, 0.9), Vector3(1.95, 1.55, 2.26), "ab663d", 1)
			dirt.name = "DirtLoad"
		"bulldozer":
			part(p, Vector3(0, 1.25, -1), Vector3(1.81, 0.72, 1.7), c)
			var blade := Node3D.new()
			blade.name = "BladePivot"
			blade.position = Vector3(0, 0.5, 2.0)
			p.add_child(blade)
			part(blade, Vector3(0, 0.21, 0.38), Vector3(2.94, 1.26, 0.36), accent_sun).rotation.x = -0.18
			part(blade, Vector3(0, -0.31, 0.56), Vector3(2.95, 0.23, 0.23), gray)

func _build_helicopter(p, t: String, skin: Dictionary = {}) -> void:
	var defaults := {
		"helicopter": ["00b6ab",white],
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

	# Fuselage (Skycrane has a slim open-frame spine; others have a chunky rescue cabin)
	if is_skycrane:
		part(p, Vector3(0, 1.55, 1.05), Vector3(1.5, 1.15, 1.45), body_c) # Front cockpit
		part(p, Vector3(0, 1.65, 1.75), Vector3(1.35, 0.75, 0.2), glass)
		part(p, Vector3(0, 1.95, -0.55), Vector3(0.65, 0.45, 3.6), trim_c) # Open heavy spine
	else:
		part(p, Vector3(0, 1.35, 0.1), Vector3(1.75, 1.35, 2.75), body_c, 1)
		part(p, Vector3(0, 1.48, 0.95), Vector3(1.52, 0.92, 1.25), glass, 1)
		part(p, Vector3(0, 1.25, 0.05), Vector3(1.82, 0.24, 2.15), trim_c)

	# Tail boom & vertical fin
	part(p, Vector3(0, 1.55, -2.05), Vector3(0.42, 0.42, 2.2), body_c)
	part(p, Vector3(0, 1.95, -2.95), Vector3(0.18, 0.95, 0.65), trim_c)

	# Landing skids (extra tall on Skycrane for carrying big loads)
	var skid_x := 1.05 if is_skycrane else 0.82
	for s in [-1, 1]:
		part(p, Vector3(s * skid_x, 0.25, 0.1), Vector3(0.16, 0.14, 2.95), skid_c)
		rod(p, Vector3(s * 0.55, 1.05, 0.8), Vector3(s * skid_x, 0.28, 0.8), 0.11, ink)
		rod(p, Vector3(s * 0.55, 1.05, -0.6), Vector3(s * skid_x, 0.28, -0.6), 0.11, ink)

	# Unique realistic attachment per helicopter
	match t:
		"fire_helicopter":
			# Hanging orange Bambi water bucket under belly
			rod(p, Vector3(0, 0.75, 0.1), Vector3(0, -0.45, 0.1), 0.07, ink)
			part(p, Vector3(0, -0.65, 0.1), Vector3(0.95, 0.75, 0.95), "ff6a1a", 2)
			part(p, Vector3(0, -0.32, 0.1), Vector3(0.85, 0.12, 0.85), glass, 2)
		"police_helicopter":
			# Bright nose searchlight + red/blue side flashers
			part(p, Vector3(0, 0.88, 1.48), Vector3(0.42, 0.42, 0.42), ink, 1)
			part(p, Vector3(0, 0.88, 1.66), Vector3(0.32, 0.32, 0.12), "fff59a", 2)
			part(p, Vector3(-0.78, 1.82, 0.2), Vector3(0.28, 0.22, 0.38), blue)
			part(p, Vector3(0.78, 1.82, 0.2), Vector3(0.28, 0.22, 0.38), red)
		"medevac_helicopter":
			# Red medical cross on both cabin sides
			for s in [-1, 1]:
				part(p, Vector3(s * 0.90, 1.38, -0.15), Vector3(0.08, 0.68, 0.22), red)
				part(p, Vector3(s * 0.90, 1.38, -0.15), Vector3(0.08, 0.22, 0.68), red)
		"sar_helicopter","helicopter":
			# Side rescue hoist boom + dangling rescue basket
			rod(p, Vector3(0.82, 1.68, 0.2), Vector3(1.25, 1.68, 0.2), 0.12, gray)
			rod(p, Vector3(1.25, 1.68, 0.2), Vector3(1.25, 0.55, 0.2), 0.06, ink)
			part(p, Vector3(1.25, 0.42, 0.2), Vector3(0.65, 0.32, 0.85), sun)
		"skycrane_helicopter":
			# Heavy-lift belly cable & red crane hook
			rod(p, Vector3(0, 1.75, -0.25), Vector3(0, 0.35, -0.25), 0.10, ink)
			part(p, Vector3(0, 0.25, -0.25), Vector3(0.48, 0.48, 0.48), red, 1)

	# Spinning Main Rotor & Tail Rotor
	var rotor_span := 5.4 if is_skycrane else 4.6
	part(p, Vector3(0, 2.28, 0.1), Vector3(0.24, 0.55, 0.24), ink, 2)
	var main_rotor := Node3D.new()
	main_rotor.name = "MainRotor"
	main_rotor.position = Vector3(0, 2.55, 0.1)
	p.add_child(main_rotor)
	part(main_rotor, Vector3.ZERO, Vector3(rotor_span, 0.08, 0.32), ink)
	part(main_rotor, Vector3.ZERO, Vector3(0.32, 0.08, rotor_span), ink)
	part(main_rotor, Vector3.ZERO, Vector3(0.48, 0.18, 0.48), trim_c, 2)

	var tail_rotor := Node3D.new()
	tail_rotor.name = "TailRotor"
	tail_rotor.position = Vector3(0.22, 1.95, -3.0)
	p.add_child(tail_rotor)
	part(tail_rotor, Vector3.ZERO, Vector3(0.08, 1.05, 0.18), trim_c)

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
			else:
				dec.position=Vector3(side*1.02,1.02 if t=="police_car" else 1.28,-0.85)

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
	n.position=Vector3(0,3.18,0.5) if t.ends_with("helicopter") else Vector3(0,2.84 if t!="police_car" else 2.38,0.72)
func animate(p,dt,state:Dictionary={}):
	var t_ms:float=Time.get_ticks_msec()*0.001
	if p.has_node("MainRotor"):
		p.get_node("MainRotor").rotation.y+=dt*17
		p.get_node("TailRotor").rotation.x+=dt*22
	if p.has_node("Topper"):
		p.get_node("Topper").offset.y=sin(t_ms*4.0)*10
	if p.has_node("LadderPivot"):
		var lp=p.get_node("LadderPivot")
		var target_x:float=-0.46+sin(t_ms*5.0)*0.06 if bool(state.get("spray",false)) else 0.0
		lp.rotation.x=lerpf(lp.rotation.x,target_x,minf(1.0,dt*6.0))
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
	if p.has_node("BladePivot"):
		var bl=p.get_node("BladePivot")
		var shove_t:float=float(state.get("shove",0.0))
		var target_z:float=sin(shove_t*PI)*0.42 if shove_t>0.0 else 0.0
		bl.position.z=lerpf(bl.position.z,2.0+target_z,minf(1.0,dt*12.0))
		bl.rotation.x=lerpf(bl.rotation.x,-target_z*0.35,minf(1.0,dt*12.0))
	# Playful subtle headlight blink when parked or in showcase
	var blink:bool=fposmod(t_ms,4.5)<0.16
	for child in p.get_children():
		if child is MeshInstance3D and child.has_meta("headlight"):
			child.scale=Vector3(0.42,0.28,0.12) if (bool(state.get("idle",false)) and blink) else Vector3(0.36,0.23,0.09)

# A small rounded edge catches light on the toy cabins. Share meshes by size.
var beveled={}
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
