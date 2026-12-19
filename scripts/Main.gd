extends Node3D
var toys=preload("res://scripts/Toys.gd").new()
var car=preload("res://scripts/VehicleController.gd").new()
var cam=Camera3D.new()
var ui=Control.new()
var beacon
var target=Vector3.ZERO
var mode=0
var stage="garage"
var s={}
var message=""
var cards={}
var progress=0.0
var holding=false
var action
var clock=0.0
var cheer=0.0
var cache={}
const ink="123557"
const yellow="ffcf44"
const cream="fff8de"
const mint="6df3c8"
func _ready():
	light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-50,-28,0)
	light.light_energy=0.74
	light.shadow_enabled=true
	add_child(light)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff5ed")
	env.ambient_light_energy=0.35
	cam.environment=env
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=20
	cam.rotation_degrees.x=-50
	add_child(car)
	world()
	add_child(ui)
	ui.size=Vector2(1280,720)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(paint)
	setup_town()
	add_child(burst)
	burst.volume_db=-11
	garage(0)
func world():
	toys.part(self,Vector3(0,-0.22,0),Vector3(140,0.36,140),"79cf82")
	for i in [-22,0,22]:
		for axis in [0,1]:
			var root=Node3D.new()
			add_child(root)
			root.rotation.y=axis*PI/2
			toys.part(root,Vector3(i,0.01+axis*0.015,0),Vector3(7,0.04,85),"546982")
			for z in range(-40,41,4):
				if abs(z)>3 and abs(abs(z)-22)>3:
					toys.part(root,Vector3(i,0.05,z),Vector3(0.15,0.02,2),cream)
			for z in [-5,5]:
				for x in 7:
					toys.part(root,Vector3(i-2.7+0.9*x,0.06,z),Vector3(0.49,0.02,1.36),cream)
	for j in 4:
		var row=Node3D.new()
		add_child(row)
		row.rotation.y=j*PI/2
		for i in range(-30,31,10):
			toys.part(row,Vector3(i,2,46),Vector3(8,4,5),["ff866b","6cc0ef","ffc347","b697ed"][(i/10+j+4)%4])
			toys.part(row,Vector3(i,4.2,46),Vector3(8.6,0.55,5.6),cream)
			toys.part(row,Vector3(i,1,43.48),Vector3(1.45,2,0.1),ink)
			for dx in [-2.4,2.4]:
				toys.part(row,Vector3(i+dx,2,43.47),Vector3(1.75,1.8,0.1),"c2f2ff")
		for x in [-27,-16,-7,7,16,27]:
			toys.part(row,Vector3(x,0.95,43.2),Vector3(0.6,2,0.6),"915839")
			toys.part(row,Vector3(x,2.7,43.2),Vector3(3.2,3.9,3.2),"26a263",1)
		for k in 16:
			toys.part(row,Vector3(6+(k*7)%12,0.04,6+(k*3+k/4)%12),Vector3(0.54,0.04,0.42),["acf385","52be71","fff2a1"][k%3],2)
	beacon=toys.part(self,Vector3.ZERO,Vector3(6,0.08,6),yellow,2)
	toys.part(beacon,Vector3(0,0.6,0),Vector3(0.8,0.2,0.8),cream,2)
func art(key):
	if not cache.has(key):
		var file=str(key.unicode_at(0))+".svg" if key.length()==1 else key+".png"
		cache[key]=load("res://art/"+file)
	return cache[key]
func pic(key,x,y,w,h=0):
	if h==0:h=w
	ui.draw_texture_rect(art(key),Rect2(x-w/2,y-h/2,w,h),false)
func box(x,y,w,h,c,r=24):
	var b=StyleBoxFlat.new()
	b.bg_color=Color(c)
	b.set_corner_radius_all(r)
	ui.draw_style_box(b,Rect2(x,y,w,h))
func label(words,x,y,w,size,c=cream):
	ui.draw_string(ThemeDB.fallback_font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_CENTER,w,size,Color(c))
func btn(x,y,w,h,icon,title,fn,color=cream):
	var b=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	for state in ["normal","hover","pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color(mint if state=="pressed" else color)
		style.set_corner_radius_all(26)
		style.shadow_color=Color("09294770")
		style.shadow_offset=Vector2(0,6)
		style.shadow_size=2
		b.add_theme_stylebox_override(state,style)
	b.draw.connect(func():
		if icon=="":
			b.draw_string(ThemeDB.fallback_font,Vector2(0,h/2+8),title,HORIZONTAL_ALIGNMENT_CENTER,w,22,Color(ink))
		elif icon.length()>1:
			var width=minf(w-10,(h-36)*1.35)
			b.draw_texture_rect(art(icon),Rect2((w-width)/2,maxf(0,(h-width/1.35-36)/2),width,width/1.35),false)
			b.draw_string(ThemeDB.fallback_font,Vector2(0,h-17),title,HORIZONTAL_ALIGNMENT_CENTER,w,20 if w<210 else 25,Color(ink))
		else:
			var side=minf(h-22,76)
			var left=18 if title else (w-side)/2
			b.draw_texture_rect(art(icon),Rect2(left,(h-side)/2,side,side),false)
			if title:b.draw_string(ThemeDB.fallback_font,Vector2(side+20,h/2+10),title,HORIZONTAL_ALIGNMENT_CENTER,w-side-32,22,Color(ink))
	)
	b.pressed.connect(fn)
	ui.add_child(b)
	return b
var gm=GameManager
var light
var preview
var selected=""
var draft={}
var zone="body"
var tab=0
var page=0
var turn=0.93
var brush=Color("ff424b")
var hue=0.0
var sat=0.72
var brightness=1.0
var wheel_texture:Texture2D
var paint_target:MeshInstance3D
var paint_drag=0
var last_painted=""
const WHEEL_CENTER=Vector2(722,331)
const WHEEL_RADIUS=142.0
const BRIGHT_RECT=Rect2(898,183,55,296)
var parent_time=0.0
var secret=false
var swaps=[]
var action_time=0.0
var crowd=[]
var hits=[]
var total=3
var last_hit=-1
var burst=AudioStreamPlayer.new()
var flash=0.0
var dragging=false
var step=0
const paint_colors=["ff424b","ff832a","ffd440","9bdd43","1fc7a3","27b3ff","3e58ed","a65cef","f66ec3","ffffff","283853","ad6b42"]
const faces="👦🧒👩👨👵👴👧👱👲👳👷👮👸🧑👶🧔"
func wipe():
	for b in ui.get_children():
		b.hide()
		b.queue_free()
	cards.clear()
	secret=false
	dragging=false
	holding=false
func clear():
	stage="idle"
	VoiceManager.stop()
	wipe()
	if is_instance_valid(preview):preview.hide();preview.queue_free()
	if is_instance_valid(buddy):buddy.queue_free()
	buddy=null
	clear_event()
	car.enabled=false
	car.steering=false
	car.velocity=Vector3.ZERO
	if car.siren_active:car.toggle_siren()
	car.horn.stop()
	car.headlights.hide()
	car.audio_player.volume_db=-80
	car.hide()
	town.visible=false
	set_weather(0)
func garage(m):
	clear()
	stage="garage"
	mode=m
	gm.current_mode="construction" if m==1 else "emergency"
	if m==2:message="Free drive! {kid}, pick any vehicle and explore the town!"
	elif m==3:message="Choose a vehicle to paint, {kid}!"
	else:
		s=gm.pick_next_scenario()
		message="Calling {kid}! "+s.dispatch_script
	repeat_call()
	btn(32,18,312,76,"👥",gm.kid,switch_kid,mint if gm.slot=="Ezra" else "85cfff")
	btn(1158,18,86,76,"⚙","",settings)
	for i in 4:
		btn(32+273*i,111,261,80,["🚨","🚧","🛞","🎨"][i],["Rescue","Build","Free drive","Paint"][i],garage.bind(i),yellow if mode==i else cream)
	btn(1134,111,110,80,"🔊","",repeat_call,mint)
	grid(gm.get_mode_vehicles() if m<2 else gm.VEHICLE_CATALOG.keys(),pick,315 if m<2 else 212,365 if m<2 else 464)
func grid(fleet,callback,y,h):
	var cols=7 if fleet.size()>10 else 5
	var rows=ceili(float(fleet.size())/cols)
	var width=floori(1220.0/cols)
	var height=floori(float(h)/rows)
	for i in fleet.size():
		var t=fleet[i]
		var cnt=min(cols,fleet.size()-i/cols*cols)
		var x=640-cnt*width/2+i%cols*width
		var color=["ffe2db","d4ecff","cffae7","fff2b9","efe6ff"][i%5]
		var b=btn(x+5,y+height*(i/cols),width-11,height-15,t,gm.VEHICLE_CATALOG[t].name,callback.bind(t),mint if stage=="swap" and t==car.vehicle_type else color)
		cards[t]=b
		if stage=="swap":swaps.append(b)
func repeat_call():
	VoiceManager.named(message)
var name_entry:LineEdit
func switch_kid():
	clear()
	stage="players"
	btn(26,18,104,86,"🏡","",garage.bind(mode))
	btn(183,172,436,123,"👦","Ezra",choose_player.bind("Ezra"),mint)
	btn(661,172,436,123,"🧒","Liam",choose_player.bind("Liam"),"85cfff")
	if gm.custom_name.is_empty():
		btn(183,346,914,127,"⭐","Add your name",enter_name,yellow)
	else:
		btn(183,346,611,127,"⭐",gm.custom_name,choose_player.bind("Custom"),yellow)
		btn(820,346,277,127,"","Rename",enter_name)
func choose_player(id):
	gm.choose(id)
	garage(mode)
func enter_name():
	wipe()
	stage="name"
	btn(25,20,101,82,"⬅","",switch_kid)
	name_entry=LineEdit.new()
	name_entry.position=Vector2(175,134)
	name_entry.size=Vector2(630,102)
	name_entry.max_length=12
	name_entry.virtual_keyboard_enabled=true
	name_entry.placeholder_text="Your first name"
	name_entry.add_theme_font_size_override("font_size",37)
	name_entry.text=gm.custom_name
	name_entry.text_submitted.connect(submit_name)
	ui.add_child(name_entry)
	btn(834,134,270,102,"✅","Play",submit_name.bind(""),mint)
	name_entry.grab_focus()
	name_entry.select_all()
func submit_name(_value):
	if stage!="name":return
	if gm.set_custom(name_entry.text):
		name_entry.release_focus()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):DisplayServer.virtual_keyboard_hide()
		garage(mode)
	else:
		name_entry.clear()
		name_entry.grab_focus()
func settings():
	clear()
	stage="settings"
	btn(28,22,94,86,"🏡","",garage.bind(mode))
	btn(292,160,696,94,"👆","Hold to help" if gm.profile.hold else "Tap and drag",toggle_setting.bind("hold"),mint)
	btn(292,286,696,94,"🔊","Phone voice" if gm.profile.system else "Offline voice",toggle_setting.bind("system"))
	var b=btn(292,444,696,94,"🔓" if gm.profile.all else "🔒","Hold 3 seconds • "+("Use star unlocks" if gm.profile.all else "Unlock all"),func():pass,yellow)
	b.button_down.connect(func():secret=true;parent_time=0)
	b.button_up.connect(func():secret=false)
func toggle_setting(key):
	gm.profile[key]=not gm.profile[key]
	gm.save_profile()
	settings()
	if key=="system":VoiceManager.named("Welcome, {kid}!")
func pick(t):
	if stage!="garage":return
	if mode==3:
		selected=t
		draft=gm.skin(t)
		turn=0.93
		tab=0
		page=0
		shop()
		return
	if mode<2 and t!=s.vehicle_type:
		VoiceManager.speak(s.wrong_vehicle_hint+" Try the "+gm.VEHICLE_CATALOG[s.vehicle_type].name+"!")
		var correct=cards[s.vehicle_type]
		correct.pivot_offset=correct.size/2
		var tw=correct.create_tween().set_loops(3)
		tw.tween_property(correct,"scale",Vector2.ONE*1.06,0.2)
		tw.tween_property(correct,"scale",Vector2.ONE,0.2)
		return
	clear()
	town.show()
	car.position=Vector3.ZERO
	car.rotation.y=0
	start_drive(t)
	if mode<2:
		target=Vector3(s.target_zone[0],0.14,s.target_zone[2])
		if target.length()<5:target.x=12
		beacon.position=target
		beacon.show()
		VoiceManager.named("Roll out, {kid}! Follow the arrow to the yellow circle!")
	else:VoiceManager.named("Have fun, {kid}! Touch the grass or road to drive.")
func start_drive(t):
	clear_event()
	wipe()
	if car.siren_active:car.toggle_siren()
	car.show()
	car.configure_vehicle(t)
	car.enabled=true
	car.steering=false
	car.audio_player.volume_db=-14
	stage="drive"
	follow()
	btn(22,20,88,82,"🏡","",garage.bind(mode))
	btn(28,580,136,106,"🚨","",car.toggle_siren,"ffccbf")
	btn(1116,580,136,106,"📣","",car.play_horn,yellow)
	if not car.flight:
		pattern_button=btn(182,592,166,86,"",car.pattern_name(),cycle_siren,mint)
	if mode==2:
		btn(126,20,94,82,"🔁","",open_swap,yellow)
		weather_button()
		btn(1150,20,104,82,"🚓","",convoy,mint)
		event_button=btn(411,573,458,110,EVENTS[t][1],EVENTS[t][2] if gm.slot=="Liam" else "",do_event,mint)
		event_button.hide()
		if t=="police_car":
			for i in 6:spawn_person(i==0)
		set_weather(weather)
var pattern_button
func cycle_siren():
	car.next_signal()
	var b=pattern_button
	b.hide()
	ui.remove_child(b)
	b.queue_free()
	pattern_button=btn(182,592,166,86,"",car.pattern_name(),cycle_siren,mint)
func follow():
	cam.position=car.position+Vector3(0,23.835+(1.3 if car.flight else 0.0),20)
func open_swap():
	if stage!="drive" or jail_time>0:return
	stage="swap"
	car.enabled=false
	car.steering=false
	car.velocity=Vector3.ZERO
	for b in ui.get_children():b.hide()
	swaps=[]
	grid(gm.VEHICLE_CATALOG.keys(),swap_to,132,546)
	swaps.append(btn(28,18,96,82,"❌","",swap_to.bind(car.vehicle_type)))
func swap_to(t):
	if t==car.vehicle_type:
		for b in swaps:b.hide();b.queue_free()
		for b in ui.get_children():
			if not swaps.has(b):b.show()
		event_button.hide()
		car.enabled=true
		stage="drive"
	else:
		start_drive(t)
		car.play_horn()
	swaps.clear()
func shop():
	clear()
	stage="shop"
	paint_target=null
	paint_drag=0
	preview=Node3D.new()
	add_child(preview)
	preview.position=Vector3(-10.65,1.6 if selected=="fire_helicopter" else 0.84,0)
	preview.rotation.y=turn
	preview.scale=Vector3.ONE*1.94
	toys.truck(preview,selected,draft)
	toys.decorate(preview,selected)
	cam.position=Vector3(0,14.35,28)
	cam.rotation_degrees.x=-22
	btn(26,20,95,84,"🏡","",leave_shop)
	for i in 3:
		btn(540+i*238,25,224,78,["🎨","📣","👑"][i],["Paint","Horn","Top"][i],set_tab.bind(i),yellow if i==tab else cream)
	var item=gm.item(selected)
	if tab==0:
		if wheel_texture==null:
			var img=Image.create(288,288,false,Image.FORMAT_RGBA8)
			for y in 288:
				for x in 288:
					var d=Vector2(x-143.5,y-143.5)/143.5
					var radius=d.length()
					if radius<=1:img.set_pixel(x,y,Color.from_hsv(fposmod(d.angle()/TAU,1),radius,1.0))
			wheel_texture=ImageTexture.create_from_image(img)
		btn(35,483,96,74,"⬅","",rotate_preview.bind(-1))
		btn(399,483,96,74,"➡","",rotate_preview.bind(1))
		for i in paint_colors.size():
			var color=paint_colors[i]
			btn(1002+i%3*80,177+i/3*73,68,61,"","",brush_color.bind(color),color)
		btn(545,509,330,70,"💾","Save",save_skin,mint)
		btn(893,509,346,70,"⭐","Original",equip.bind(-1),cream)
		for i in item.looks.size():
			var look=item.looks[i]
			var swatch=look.get("body","e0eeff")
			if look.has("parts") and not look.parts.is_empty():swatch=look.parts.values()[0]
			btn(546+i*115,610,97,69,"","★" if item.active==i else str(i+1),equip.bind(i),swatch)
	else:
		var data=gm.horns if tab==1 else gm.toppers
		for i in 10:
			var idx=i+page*10
			if idx>=data.size():break
			var entry=data[idx]
			var unlocked=gm.unlocked(entry)
			var active=item.horn if tab==1 else item.topper
			var b=btn(540+i%5*141,155+i/5*149,126,131,entry.icon,"",select_extra.bind(idx),mint if active==idx else (cream if unlocked else "98aabc"))
			if not unlocked:
				b.draw.connect(func():b.draw_string(ThemeDB.fallback_font,Vector2(0,122),"★ "+str(int(entry.stars)),HORIZONTAL_ALIGNMENT_CENTER,126,19,Color(ink)))
		btn(544,483,140,84,"⬅","",change_page.bind(-1))
		btn(1090,483,140,84,"➡","",change_page.bind(1))
		if tab==1:btn(706,483,362,84,"📣","Factory horn",select_extra.bind(-1))
	btn(65,587,396,88,"🏁","Drive!",drive_painted,yellow)
func leave_shop():
	cam.rotation_degrees.x=-50
	garage(3)
func drive_painted():
	if draft!=gm.skin(selected):gm.save_look(selected,draft)
	cam.rotation_degrees.x=-50
	mode=2
	stage="garage"
	pick(selected)
func set_tab(i):
	tab=i
	page=0
	shop()
func choose_zone(key):
	zone=key
	shop()
func change_page(d):
	page=posmod(page+d,ceili(gm.horns.size()/10.0) if tab==1 else 5)
	shop()
func repaint(color):
	brush_color(color)
func rotate_preview(dir):
	turn+=dir*PI/2
	preview.rotation.y=turn
	paint_target=null
func brush_color(color):
	brush=Color(color)
	hue=brush.h
	sat=brush.s
	brightness=brush.v
	if is_instance_valid(paint_target):paint_mesh(paint_target)
func paint_mesh(mesh):
	paint_target=mesh
	if not draft.has("parts"):draft["parts"]={}
	draft.parts[str(mesh.get_meta("paint_id"))]=brush.to_html(false)
	toys.paint_piece(mesh,brush.to_html(false))
func paint_pick(pos):
	var origin=cam.project_ray_origin(pos)
	var direction=cam.project_ray_normal(pos)
	var best=INF
	var chosen:MeshInstance3D
	for mesh in toys.paint_parts(preview):
		var inv=mesh.global_transform.affine_inverse()
		var o=inv*origin
		var d=inv.basis*direction
		if mesh.get_aabb().intersects_ray(o,d)==null:continue
		var vertices=mesh.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var hit=Geometry3D.ray_intersects_triangle(o,d,vertices[i],vertices[i+1],vertices[i+2])
			if hit!=null:
				var dist=origin.distance_to(mesh.global_transform*hit)
				if dist<best:
					best=dist
					chosen=mesh
	if chosen:paint_mesh(chosen)
func wheel_at(pos):
	if paint_drag==1:
		var d=pos-WHEEL_CENTER
		hue=fposmod(d.angle()/TAU,1.0)
		sat=clampf(d.length()/WHEEL_RADIUS,0,1)
	elif paint_drag==2:
		brightness=1-clampf((pos.y-BRIGHT_RECT.position.y)/BRIGHT_RECT.size.y,0,1)
	elif paint_drag==3:
		paint_pick(pos)
		return
	brush=Color.from_hsv(hue,sat,brightness)
	if is_instance_valid(paint_target):paint_mesh(paint_target)
func paint_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if not e.pressed:
			paint_drag=0
			return
		var pos=e.position
		if pos.distance_to(WHEEL_CENTER)<=WHEEL_RADIUS+10:paint_drag=1
		elif BRIGHT_RECT.grow(12).has_point(pos):paint_drag=2
		elif Rect2(20,110,485,369).has_point(pos):paint_drag=3
		else:paint_drag=0
		if paint_drag:wheel_at(pos)
	elif e is InputEventMouseMotion and paint_drag:
		wheel_at(e.position)
func paint_wheel():
	box(22,117,461,47,ink,17)
	label("Tap any piece to paint it",22,149,461,27)
	box(135,487,259,62,ink,17)
	label("Turn when you want",135,526,259,19,cream)
	label("Choose your color",540,151,418,27)
	ui.draw_texture_rect(wheel_texture,Rect2(WHEEL_CENTER-Vector2.ONE*WHEEL_RADIUS,Vector2.ONE*2*WHEEL_RADIUS),false,Color(brightness,brightness,brightness))
	for i in 100:
		ui.draw_rect(Rect2(BRIGHT_RECT.position+Vector2(0,i*2.96),Vector2(55,3.2)),Color.from_hsv(hue,sat,1-i/99.0))
	var wheel_pos=WHEEL_CENTER+Vector2.RIGHT.rotated(hue*TAU)*sat*WHEEL_RADIUS
	ui.draw_arc(wheel_pos,10,0,TAU,32,Color.BLACK,5,true)
	ui.draw_arc(wheel_pos,10,0,TAU,32,Color.WHITE,2,true)
	var by=BRIGHT_RECT.position.y+(1-brightness)*BRIGHT_RECT.size.y
	ui.draw_rect(Rect2(891,by-4,69,8),Color.WHITE)
	box(1001,475,238,24,brush.to_html(false),9)
	if is_instance_valid(paint_target):
		var pt=cam.unproject_position(paint_target.global_position)
		if pt.x<505 and pt.y>110 and pt.y<480:
			ui.draw_arc(pt,18,0,TAU,32,Color.WHITE,3,true)

func save_skin():
	if not draft.is_empty():gm.save_look(selected,draft)
	shop()
func equip(i):
	gm.item(selected).active=i
	gm.save_profile()
	draft=gm.skin(selected)
	shop()
func select_extra(idx):
	var item=gm.item(selected)
	var data=gm.horns if tab==1 else gm.toppers
	if idx>=0 and not gm.unlocked(data[idx]):return
	item["horn" if tab==1 else "topper"]=idx
	gm.save_profile()
	shop()
	if tab==1:
		car.configure_vehicle(selected)
		car.play_horn()

const EVENTS={
	"fire_truck":["🔥","💧","Spray!"],
	"ambulance":["🩹","❤","Help!"],
	"tow_truck":["🚗","🪝","Tow!"],
	"excavator":["🕳","⛏","Dig!"],
	"bulldozer":["🪨","🚜","Push!"],
	"dump_truck":["🏖","⬇","Dump!"],
	"crane":["📦","⬆","Lift!"],
	"police_car":["🚔","🚓","Pick up!"],
	"helicopter":["🧸","🧺","Airlift!"],
	"fire_helicopter":["🔥","💧","Drop water!"],
	"police_helicopter":["🐶","🔦","Spotlight!"],
	"medevac_helicopter":["🩹","❤","Air heal!"],
	"sar_helicopter":["⛵","🧺","Hoist!"],
	"skycrane_helicopter":["📦","🏗","Air lift!"]
}
var town=Node3D.new()
var buddy
var train=Node3D.new()
var rollers=[]
var weather=0
var wash=Vector3(-22,0,12)
var mud=[Vector3(-22,0,-9),Vector3(0,0,16),Vector3(11,0,-22)]
var ramps=[Vector3(0,0,-12),Vector3(13,0,0),Vector3(22,0,16)]
var dirty=false
var foam=0.0
var cooldown=0.0
var event_button
var active=false
var fx=0.0
var people=[]
var passengers=[]
var jail_time=0.0
var respawn=0.0
var nearby=-1
const JAIL=Vector3(22,0.14,-29)
func setup_town():
	add_child(town)
	town.add_child(train)
	for i in 4:
		var z=4.2*i
		toys.part(train,Vector3(z,1,0),Vector3(3.6,1.6,1.85),["f04446","ffc344","21b3c7","8255ee"][i])
		toys.part(train,Vector3(z,1.44,0),Vector3(3.1,0.6,1.94),"baffff")
		for x in [-1,1]:toys.part(train,Vector3(z+x,0.45,0),Vector3(0.88,2.1,0.88),ink,2).rotation.x=PI/2
	toys.part(train,Vector3(-1,2,0),Vector3(0.65,1.5,0.65),ink,2)
	for k in [-1,1]:
		toys.part(town,Vector3(0,0.05,31+k),Vector3(90,0.08,0.11),ink)
		var n=toys.part(town,wash+Vector3(k*2,2,0),Vector3(1.56,4,1.56),"12b6ed",2)
		rollers.append(n)
		for i in 5:toys.part(n,Vector3(0,-0.4+i*0.2,0),Vector3(1.04,0.08,1.04),cream,2)
		toys.part(n,Vector3(0.5,0,0),Vector3(0.16,1,0.19),mint)
	toys.part(town,wash+Vector3(0,4.1,0),Vector3(6,0.9,2),yellow)
	for pos in mud:
		toys.part(town,pos+Vector3.UP*0.1,Vector3(5.2,0.08,4.2),"915334",2)
	for pos in ramps:
		var ramp=toys.part(town,pos+Vector3.UP*0.46,Vector3(4.4,0.21,4),yellow)
		ramp.rotation.x=0.22
		if pos.x==13:ramp.rotation.y=PI/2
		for i in [-1,1]:toys.part(ramp,Vector3(0,0.6,i*0.25),Vector3(0.74,0.2,0.08),cream)
	for i in 8:
		var root=Node3D.new()
		town.add_child(root)
		root.position=Vector3(-35+(i%4)*22,0,38 if i<4 else -38)
		toys.part(root,Vector3(0,1.42,0),Vector3(7,2.85,4),["ef624f","478bdf","fbfded","f9cb46"][i%4])
		toys.part(root,Vector3(0,3.05,0),Vector3(7.4,0.44,4.35),cream)
		toys.part(root,Vector3(0,1.08,0),Vector3(3.4,2.25,4.05),ink)
		var sign=Sprite3D.new()
		root.add_child(sign)
		sign.texture=art("🚒🚓🏥✈🏗🏡🛝🏫"[i])
		sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sign.position.y=4.2
		sign.pixel_size=0.018
	toys.part(town,Vector3(32,0.1,10),Vector3(12,0.1,14),"38bbec",2)
func set_weather(i):
	weather=i
	light.light_energy=[0.74,0.46,0.68,0.08][i]
	cam.environment.ambient_light_energy=[0.35,0.33,0.54,0.17][i]
	cam.environment.ambient_light_color=Color("768aff" if i==3 else "fff5ed")
	car.headlights.visible=i==3
var sky_button
func weather_button():
	sky_button=btn(1044,20,92,82,"🌞🌧❄🌙"[weather],"",cycle_weather)
func cycle_weather():
	set_weather((weather+1)%4)
	sky_button.hide()
	sky_button.queue_free()
	weather_button()
func convoy():
	if is_instance_valid(buddy):
		buddy.queue_free()
		buddy=null
	else:
		buddy=Node3D.new()
		town.add_child(buddy)
		toys.truck(buddy,"fire_truck" if car.vehicle_type=="police_car" else "police_car")
		buddy.position=car.position-car.transform.basis.z*5
		for i in [-1,1]:
			var lamp=OmniLight3D.new()
			lamp.light_color=Color("ff3030" if i<0 else "227aff")
			lamp.position=Vector3(i*0.4,2,0)
			lamp.omni_range=6
			buddy.add_child(lamp)
func clear_event():
	people.clear()
	passengers.clear()
	nearby=-1
	jail_time=0
	respawn=0
	fx=0
	active=false
	cooldown=1.5
	beacon.hide()
	dirty=false
	foam=0
func spawn_person(first=false):
	var pos=Vector3.ZERO
	for i in 60:
		pos=Vector3(randf_range(-37,37),0.14,randf_range(-34,34))
		if randi()%2:pos.x=[-18,4,18].pick_random()
		else:pos.z=[-18,4,18].pick_random()
		if pos.distance_to(car.position)>23 and pos.distance_to(JAIL)>7:break
	if first:pos=Vector3(clampf(car.position.x,-28,28)+6,0,car.position.z)
	people.append([pos,faces[randi()%faces.length()]])
func spawn_event():
	var t=car.vehicle_type
	for i in 20:
		target=Vector3(randf_range(-29,29),0.14,randf_range(-28,28))
		if t in ["fire_truck","fire_helicopter","helicopter"]:
			target=Vector3(10*randi_range(-3,3),0.14,40).rotated(Vector3.UP,PI/2*(randi()%4))
		if t=="sar_helicopter":target=Vector3(32,0.14,10)
		if t in ["bulldozer","tow_truck"]:target.x=[-22,0,22].pick_random()
		if target.distance_to(car.position)>14:break
	active=true
	beacon.position=target
	beacon.show()
func do_event():
	if stage!="drive" or not event_button.visible:return
	if car.vehicle_type=="police_car":
		if nearby<0:return
		passengers.append(people.pop_at(nearby)[1])
		nearby=-1
		if respawn<=0:respawn=2.5
		VoiceManager.named("Nice pickup, {kid}! Follow the bars to the jail.")
		target=JAIL
		active=true
		beacon.position=target
		beacon.show()
	else:
		if not active:return
		active=false
		cooldown=10
		fx=1.65
		beacon.hide()
		reward()
	event_button.hide()
func pop_sound(t):
	var kind="splash" if t.begins_with("fire") else ("clank" if t in ["crane","tow_truck","dump_truck","skycrane_helicopter"] else "pop")
	burst.stream=load("res://audio/"+kind+".wav")
	burst.play()
func reward():
	pop_sound(car.vehicle_type)
	gm.total_stars+=1
	gm.save_profile()
	VoiceManager.named("Great work, {kid}!")
func drive_tick(dt):
	train.position=Vector3(55-fmod(clock*7,142),0,31)
	for roll in rollers:roll.rotation.y+=dt*5
	if mode!=2:return
	if is_instance_valid(buddy):
		var d=car.position-buddy.position
		if d.length()>5:
			buddy.position+=d.normalized()*minf(d.length()-5,dt*16)
			buddy.rotation.y=atan2(d.x,d.z)
		for lamp in buddy.get_children():
			if lamp is OmniLight3D:lamp.light_energy=4.0 if sin(clock*11)*lamp.position.x>0 else 0.0
	foam=maxf(0,foam-dt)
	if not car.flight:
		for pos in mud:
			if car.position.distance_to(pos)<2.7:dirty=true
		if car.position.distance_to(wash)<3:
			dirty=false
			foam=1.3
		for pos in ramps:
			if car.position.distance_to(pos)<2.3 and car.jumping<=0 and car.velocity.length()>3:
				car.jumping=1
				car.sound("08_boing_spring.wav")
	fx=maxf(0,fx-dt)
	if car.vehicle_type=="police_car":
		if people.size()<6:
			respawn-=dt
			if respawn<=0:spawn_person();respawn=2.5
		nearby=-1
		var best=4.8
		for i in people.size():
			var d=people[i][0].distance_to(car.position)
			if d<best:nearby=i;best=d
		if jail_time>0:
			jail_time=maxf(0,jail_time-dt)
			if jail_time==0:
				passengers.clear()
				car.enabled=true
		elif active and car.position.distance_to(JAIL)<5:
			active=false
			beacon.hide()
			gm.profile.jail+=passengers.size()
			jail_time=2.0
			car.enabled=false
			car.steering=false
			reward()
		event_button.visible=nearby>=0 and jail_time<=0
	else:
		if not active:
			cooldown-=dt
			if cooldown<=0:spawn_event()
		event_button.visible=active and car.position.distance_to(target)<5.5
func paint_free():
	if weather in [1,2]:
		for i in 85:
			var a=Vector2(fposmod(i*143-clock*50,1280),fposmod(i*89+clock*(496 if weather==1 else 104),720))
			if weather==1:ui.draw_line(a,a+Vector2(-3,18),Color("b2e6ffee"),3)
			else:ui.draw_circle(a,4,Color.WHITE)
	if dirty or foam>0:
		for i in 12:
			ui.draw_circle(Vector2(640+sin(i*37)*31,342+cos(i*5)*42)-(Vector2.UP*foam*35 if foam>0 else Vector2.ZERO),9,Color("defaffdd" if foam>0 else "834420de"))
	if car.jumping>0:confetti(Vector2(640,380),1-car.jumping)
	var pt=cam.unproject_position(wash+Vector3.UP*4)
	pic("🚿",pt.x,pt.y,64)
	if car.vehicle_type=="police_car":
		if not active and people.size()>0 and nearby<0:
			var nearest=people[0][0]
			for person in people:
				if person[0].distance_to(car.position)<nearest.distance_to(car.position):nearest=person[0]
			var delta_pos=cam.unproject_position(nearest)-Vector2(640,360)
			if delta_pos.length()>270:
				var tip=Vector2(640,360)+delta_pos.normalized()*200
				ui.draw_circle(tip,38,Color(yellow))
				pic("👥",tip.x,tip.y,54)
		for p in people:
			var a=cam.unproject_position(p[0])
			pic(p[1],a.x,a.y-30+sin(clock*4+a.x)*5,73)
		label("Riders  %d     Jail  %d"%[passengers.size(),gm.profile.jail],390,74,500,27)
		if jail_time>0:
			box(358,169,564,302,ink)
			label("JAIL",358,221,564,36,yellow)
			for i in mini(passengers.size(),6):pic(passengers[i],440+i*79+maxf(0,jail_time-1)*470,345,84)
			for i in 11:box(386+i*49,242,14,202,"93b0c5",6)
	else:label("Free drive     ★ "+str(gm.total_stars),390,74,500,27)
	if fx>0:
		var p=1-fx/1.65
		var a=cam.unproject_position(target)
		var t=car.vehicle_type
		var icon=EVENTS[t][0]
		var dest=a
		if t in ["crane","skycrane_helicopter","helicopter","sar_helicopter"]:dest.y-=p*160
		if t=="tow_truck":dest=dest.lerp(Vector2(640,396),p)
		if t=="bulldozer":dest.x+=170*p
		if t=="police_helicopter":ui.draw_circle(a,108,Color("fff17998"))
		if t in ["excavator","dump_truck"]:ui.draw_circle(a,86*p,Color("48b7ec" if t=="excavator" else "efb431"))
		if t in ["crane","skycrane_helicopter","sar_helicopter","helicopter","tow_truck"]:
			ui.draw_line(Vector2(640,290),dest,Color(ink),5,true)
		if t=="dump_truck":
			for j in 14:
				var q=clampf(p*2-j*0.074,0,1)
				var spot=Vector2(640,330).lerp(a+Vector2(j*8-56,20-j%4*8),q)-Vector2.UP*(-95*sin(PI*q))
				ui.draw_circle(spot,10,Color("edb345"))
		pic(icon,dest.x,dest.y,116*(1-p)+2)
		for j in 8:
			var f=clampf(p*2-j*0.09,0,1)
			var b=Vector2(640,307).lerp(dest,f)+Vector2((j-4)*9,-sin(f*PI)*86)
			if f>0 and f<1:pic(EVENTS[t][1],b.x,b.y,38)
		confetti(a,p)
func confetti(at,p):
	for i in 20:
		var a=at+Vector2.RIGHT.rotated(i*2.39)*(30+130*p)+Vector2.DOWN*(p*p*110)
		ui.draw_circle(a,7*(1-p),Color(paint_colors[i%12]))
func arrive():
	clear()
	stage="action"
	progress=0.0
	step=0
	action_time=0
	flash=0
	crowd=[]
	for i in randi_range(3,5):
		crowd.append([Vector2.RIGHT.rotated(randf()*TAU),randf_range(120,260),randf_range(0.15,0.7),faces[randi()%faces.length()]])
	total=4 if s.vehicle_type in ["tow_truck","fire_truck"] else (2 if s.vehicle_type in ["crane","skycrane_helicopter"] else 3)
	hits=[]
	action_ui()
func action_ui():
	wipe()
	btn(26,20,96,86,"🏡","",garage.bind(mode))
	btn(1148,20,104,86,"🎯" if gm.profile.hold else "👆","",toggle_action,yellow)
	var prompt=s.action_prompt.replace("TAP ","HOLD ")
	if gm.profile.hold:
		action=btn(268,560,741,110,"👆",prompt if gm.slot=="Liam" else "",func():pass,mint)
		action.button_down.connect(start_action)
		action.button_up.connect(stop_action)
	else:
		prompt=prompt.replace("HOLD TO ","Tap the bright circles to ")
	VoiceManager.speak(prompt.to_lower())
func toggle_action():
	gm.profile.hold=not gm.profile.hold
	gm.save_profile()
	step=floori(progress*total)
	hits=[]
	for i in step:hits.append(i)
	action_ui()
func start_action():
	holding=true
func stop_action():
	holding=false
func hit_pos(i):
	match s.vehicle_type:
		"tow_truck":return Vector2(901,363) if i==0 else Vector2(350,349)
		"dump_truck":return Vector2(386,306)
		"crane","skycrane_helicopter":return Vector2(650,377) if i==0 else Vector2(923,242)
	return Vector2(548+i*157,269+(i%2)*102)
func _unhandled_input(e):
	if stage=="shop" and tab==0:
		paint_input(e)
		return
	if stage!="action" or gm.profile.hold:return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		dragging=e.pressed
		if dragging:tap_at(e.position,false)
	elif e is InputEventMouseMotion and dragging:tap_at(e.position,true)
func sequential():
	return s.vehicle_type in ["tow_truck","crane","skycrane_helicopter","dump_truck"]
func tap_at(point,drag):
	if point.y<120 or stage!="action":return
	var dst=9999.0
	var chosen=-1
	for i in total:
		if i in hits or (sequential() and i!=step):continue
		var d=hit_pos(i).distance_to(point)
		if d<dst:dst=d;chosen=i
	if chosen<0 or (drag and (dst>86 or sequential())):return
	hits.append(chosen)
	pop_sound(s.vehicle_type)
	step+=1
	last_hit=chosen
	flash=0.42
	progress=maxf(progress,float(step)/total)
	if step==total:win()
func win():
	stage="win"
	wipe()
	if gm.profile.hold:pop_sound(s.vehicle_type)
	gm.complete_current_mission()
	VoiceManager.named("You did it, {kid}! "+s.celebration_line)
	cheer=0
	btn(460,563,360,100,"⭐","Next call",garage.bind(mode),mint)
	btn(28,24,106,98,"🏡","",garage.bind(mode))
func _process(delta):
	clock+=delta
	if stage=="drive":
		follow()
		drive_tick(delta)
		if mode<2 and car.position.distance_to(target)<3.6:arrive()
	elif stage=="action":
		action_time+=delta
		flash=maxf(0,flash-delta)
		if holding:
			progress=minf(1,progress+delta/2.5)
			if progress>=1:win()
	elif stage=="win":
		cheer+=delta
		if cheer>10:garage(mode)
	
	elif stage=="settings" and secret:
		parent_time+=delta
		if parent_time>=3:toggle_setting("all")
	ui.queue_redraw()
func panel():
	box(0,0,1280,720,"103255",0)
	ui.draw_circle(Vector2(1230,710),470,Color("164367"))
	ui.draw_circle(Vector2(52,0),340,Color("134067"))
func paint():
	if stage=="garage":
		panel()
		label("RESCUE CITY",288,73,612,49)
		label("★ "+str(gm.total_stars),902,69,228,35,yellow)
		if mode<2:
			pic(s.pic,99,252,84)
			ui.draw_multiline_string(ThemeDB.fallback_font,Vector2(173,244),s.dispatch_script,HORIZONTAL_ALIGNMENT_LEFT,1052,26,3,Color(cream))
		label("Twemoji  •  CC BY 4.0",0,708,1280,15,"acc6de")
	elif stage=="players":
		panel()
		label("Who’s playing?",0,99,1280,49)
		label("Each player keeps their own stars and paint jobs.",0,573,1280,28)
	elif stage=="name":
		panel()
		label("What’s your name?",0,85,1280,43)
		label("Use a first name or nickname, up to 12 characters.",0,296,1280,26)
		label("Phone voice reads your name. Offline voice calls you Captain.",0,355,1280,23,mint)
	elif stage=="settings":
		panel()
		label(gm.kid+"’s settings",0,85,1280,44)
		label("Family controls",0,426,1280,24)
		if secret:box(292,565,696*parent_time/3,14,mint,7)
	elif stage=="swap":
		box(0,0,1280,720,"103255ed",0)
		label("Switch vehicles",0,76,1280,43)
	elif stage=="shop":
		box(505,0,775,720,ink,0)
		box(147,20,334,84,ink)
		label(gm.VEHICLE_CATALOG[selected].name,147,72,334,30)
		if tab==0:paint_wheel()
		else:
			var data=gm.horns if tab==1 else gm.toppers
			var idx=int(gm.item(selected).horn if tab==1 else gm.item(selected).topper)
			label(data[idx].name if idx>=0 else "Factory horn",530,620,715,31,yellow)
			label("%d / %d     •     ★ %d"%[page+1,ceili(data.size()/10.0),gm.total_stars],530,681,715,25)
	elif stage=="drive":
		box(388,24,504,76,ink)
		if mode==2:paint_free()
		else:label(gm.kid+" to the rescue!",390,74,500,30)
		if car.siren_active:ui.draw_circle(Vector2(94,552),12,Color("ff5353" if sin(clock*13)>0 else "3b80ff"))
		if mode==2 and not active:return
		var pt=cam.unproject_position(target)
		var d=(pt-Vector2(640,360)).normalized()
		var center=Vector2(640,360)+d*(130+sin(clock*5)*8)
		if pt.distance_to(Vector2(640,360))>132:
			for size in [45,35]:
				var points=PackedVector2Array()
				for v in [Vector2(1,0),Vector2(-0.7,-0.88),Vector2(-0.36,0),Vector2(-0.7,0.88)]:
					points.append(center+v.rotated(d.angle())*size)
				ui.draw_colored_polygon(points,Color(ink if size==45 else yellow))
		var a=pt.clamp(Vector2(65,162),Vector2(1215,505))
		if a!=pt:ui.draw_circle(a,52,Color(yellow))
		if mode==2 and car.vehicle_type=="police_car":
			box(a.x-52,a.y-48,104,96,ink)
			label("JAIL",a.x-51,a.y-14,102,22,yellow)
			for k in 5:box(a.x-34+k*16,a.y-4,5,41,cream,2)
		else:pic(s.pic if mode<2 else EVENTS[car.vehicle_type][0],a.x,a.y+sin(clock*4)*6,85)
	else:rescue()
func rescue():
	var p=progress
	var id=int(s.id)
	var bounce=sin(p*PI)
	box(0,0,1280,720,ink,0)
	label(s.title if stage=="action" else "You did it, "+gm.kid+"!",154,83,980,43,yellow)
	box(110,143,1060,364,"abe7fc",38)
	for x in [256,516,890]:
		for dx in [-45,0,45]:
			ui.draw_circle(Vector2(x+dx,215+abs(dx)*0.36),42,Color("e8faff"))
	box(110,407,1060,100,"79cf82",34)
	box(110,400,1060,55,"79cf82",0)
	var tx=365.0
	if id in [44,45]:tx+=230*p
	ui.draw_circle(Vector2(tx,432),35,Color("53bc76"))
	if id in [46,47]:ui.draw_set_transform(Vector2(tx,344),-p*0.56)
	if id in [46,47]:
		pic(s.vehicle_type,0,0,370,274)
		ui.draw_set_transform(Vector2.ZERO)
	else:pic(s.vehicle_type,tx,344,370,274)
	var icon=s.pic
	if id>50:
		var x=915-250*p
		var y=399-164*p
		if id in [51,52,53,71]:
			pic("🔥" if id!=53 else "🐘",871,365,175*(1-p*0.9) if id!=53 else 175)
			for j in 10:
				var q=clampf(p*2-j*0.1,0,1)
				if q>0 and q<1:pic("💧",426+q*436,349-sin(q*PI)*129+j*4,47)
		elif id<=56:
			ui.draw_circle(Vector2(818+sin(p*TAU)*122,352),106,Color("fff985b0"))
			pic(icon,818,352,142)
		elif id<=59:
			pic("🧒",877,367,166)
			pic("🩹",440+p*364,350-bounce*72,90)
		elif id==75:
			confetti(Vector2(800,276),p)
			pic(icon,790,311,170)
		else:
			ui.draw_line(Vector2(440,297),Vector2(x,y),Color(ink),6,true)
			pic("🥾" if id==66 else icon,x,y,128)
			pic("🧺" if not id in [63,64,65] else "🪝",x,y+36,89)
	elif id in [1,2,3,10,19]:
		pic("🌳" if id!=2 else "🏡",934,319,268)
		var a=Vector2(460,307)
		var b=Vector2(855,225)
		var end=a.lerp(b,clampf(p*2,0.02,1))
		for off in [-16,16]:
			ui.draw_line(a+Vector2(0,off),end+Vector2(0,off),Color(ink),10,true)
		for i in 12:
			var u=a.lerp(end,i/12.0)
			ui.draw_line(u-Vector2(0,15),u+Vector2(0,15),Color(ink),6,true)
		var at=b.lerp(Vector2(604,402),smoothstep(0.48,1.0,p))
		pic(icon,at.x,at.y,112)
	elif id<=8:
		pic(icon,883,362,184*(1-0.97*p if id==4 else 1.0))
		for i in 18:
			var q=p*2-i/18.0
			if q>0 and q<1:pic("💧",475+q*405,315-110*sin(PI*q)+57*q+(i%3)*12,38)
	elif id<=20:
		pic("🛑" if id!=9 else "🪝",612,275-bounce*45,114)
		for i in (3 if id in [9,11,13,15] else 1):
			pic(icon,745+105*i+110*p,409-150*p-abs(sin(p*PI*4))*30,100)
	elif id<=30:
		pic(icon,900,355-bounce*22,195)
		var tool=["🩹","🧊","🩺","☀","💧","💧","🩹","🩹","🩺","💧"][id-21]
		pic(tool,490+303*p,345-117*bounce,112)
		if p>0.65:pic("❤",1000,295-(p-0.65)*200,83)
	elif id<=40:
		var x=947-266*smoothstep(0.28,1,p)
		ui.draw_line(Vector2(470,389),Vector2(x-70,389),Color(ink),10,true)
		pic(icon,x,374-35*p,178)
		pic("⚡" if id==32 else "🪝",x-86,370-45*bounce,73)
	elif id<=45:
		if id==41:pic("🌊",881,409,143)
		if id!=45:pic(icon,888,380-73*p,168*p+1)
		for i in 6:
			pic("❄" if id==45 else "🟤",795+i*33+(140*p if id>=44 else -260*p),407-43*(i%2)-bounce*128,105*(1-p)+1)
	elif id<=47:
		for i in 18:
			var q=clampf(2*p-i/18.0,0,1)
			if q>0:pic("🟤" if id==46 else "🪨",444+q*(295+i*13),303-90*sin(q*PI)+q*(129-i%4*15),47)
		pic(icon,870,319,142*p+1)
	else:
		var y=225+167*p if id==49 else 399-172*p
		var x=626+280*p
		ui.draw_line(Vector2(300,253),Vector2(x,181),Color(ink),13,true)
		ui.draw_line(Vector2(x,181),Vector2(x,y),Color(ink),5,true)
		pic(icon,x,y,144)
	if stage=="win":
		for i in 16:
			pic("⭐",145+i*66,149+fmod(i*73+cheer*105,337),39)
	else:
		box(264,518,752,17,"436383",8)
		if p>0:box(264,518,752*p,17,mint,8)
	if stage!="action":return
	if s.vehicle_type=="ambulance" and not gm.profile.hold:
		for h in hits:
			var q=hit_pos(h)
			pic("🩹",q.x,q.y,67)
	for by in crowd:
		var elapsed=maxf(0,action_time-by[2])
		var loc=Vector2(640,340)+by[0]*(by[1]+elapsed*465)
		loc.y-=abs(sin(elapsed*13))*16
		if loc.x>0 and loc.x<1280 and loc.y>130 and loc.y<512:
			ui.draw_set_transform(loc,0.15*sin(elapsed*14))
			pic(by[3],0,0,74)
			ui.draw_set_transform(Vector2.ZERO)
	if gm.profile.hold:
		var at=Vector2(1088,615)
		ui.draw_arc(at,54,0,TAU,48,Color("496684"),12)
		for i in 60:
			if i>=progress*60:break
			ui.draw_arc(at,54,i*TAU/60-PI/2,(i+1.15)*TAU/60-PI/2,3,Color.from_hsv(i/60.0,0.65,1),12)
	else:
		var glyph=EVENTS[s.vehicle_type][1]
		match s.vehicle_type:
			"fire_truck":glyph="🔥" if int(s.id) in [4,5,7] else ("💧" if s.id in [6,8] else "🪜")
			"ambulance":glyph="🩹"
			"police_car":glyph="🚨"
			"tow_truck":glyph="🪝" if step==0 else "🚛"
			"bulldozer","excavator":glyph="🪨"
			"crane":glyph="🪝" if step==0 else "🎯"
		for i in total:
			var pos=hit_pos(i)
			if i in hits or (sequential() and i!=step):continue
			var r=60+4*sin(clock*5+i)
			ui.draw_circle(pos,r+4,Color(ink))
			ui.draw_circle(pos,r,Color(yellow))
			pic(glyph,pos.x,pos.y,r*1.35)
		if flash>0:
			var at=hit_pos(last_hit)
			confetti(at,1-flash/0.42)
			if s.vehicle_type.begins_with("fire"):
				for j in 6:
					var q=clampf(1.5-flash*3.5-j*0.1,0,1)
					var loc=Vector2(405,311).lerp(at,q)-Vector2(0,105*sin(q*PI))
					pic("💧",loc.x,loc.y,39)
			if s.vehicle_type=="police_car":
				for j in [-1,1]:ui.draw_circle(Vector2(345+43*j,270),39,Color("ff3434ac" if j==1 else "4087ffac"))
			pic("❤" if s.vehicle_type=="ambulance" else "⭐",at.x,at.y-70+flash*120,77)
		label(s.action_prompt.replace("HOLD TO","TAP TO"),0,621,1280,31)
		for i in total:pic("⭐" if i<step else "👆",640+(i-(total-1)*0.5)*65,674,44)
