extends Node3D
const ModelKit = preload("res://scripts/ModelKit.gd")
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
	light.light_color=Color("fff2d6")
	light.light_energy=0.54
	light.shadow_enabled=true
	light.shadow_bias=0.06
	light.shadow_normal_bias=1.2
	light.shadow_blur=2.0
	light.directional_shadow_max_distance=95.0
	add_child(light)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("66b3eb")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b8d5f0")
	env.ambient_light_energy=0.26
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=0.86
	env.adjustment_enabled=true
	env.adjustment_brightness=0.96
	env.adjustment_saturation=1.12
	env.adjustment_contrast=1.08
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=46.0
	env.fog_depth_end=128.0
	env.fog_depth_curve=1.5
	env.fog_light_color=Color("a8d1f0")
	env.fog_light_energy=0.7
	cam.environment=env
	add_child(cam)
	cam.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=20
	cam.rotation_degrees.x=-50
	add_child(car)
	car.horn_honked.connect(_on_vehicle_horn)
	world()
	add_child(ui)
	ui.size=Vector2(1280,720)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(paint)
	_build_overlay()
	setup_town()
	town.add_child(district)
	district.build(self)
	_build_ring_colliders()
	district.traffic_init()
	town.add_child(toybox)
	toybox.setup(self,car)
	town.add_child(stations)
	stations.setup(self,car)
	town.add_child(zones)
	zones.setup(self,car)
	car.terrain_provider=zones
	town.add_child(streetscape)
	streetscape.setup(self,district,zones)
	add_child(harbor_world)
	harbor_world.setup(self,car)
	add_child(moon_world)
	moon_world.setup(self,car)
	add_child(dino_world)
	dino_world.setup(self,car)
	add_child(soundscape)
	soundscape.setup()
	add_child(gp)
	gp.setup(self,car)
	district.roads()
	train.sync_to_physics=true
	train.collision_layer=4
	train.collision_mask=0
	var train_col=CollisionShape3D.new()
	var train_box=BoxShape3D.new()
	train_box.size=Vector3(16.3,2,2.1)
	train_col.shape=train_box
	train_col.position=Vector3(6.3,1,0)
	train.add_child(train_col)
	train.position=Vector3(train_x,0,31)
	train.reset_physics_interpolation()
	add_child(job_voice)
	town.add_child(train_jobs)
	train_jobs.setup(self,toys)
	town.add_child(props)
	props.hide()
	town.add_child(crossings)
	crossings.build(toys)
	build_walkers()
	town_anims=town.find_children("*","AnimationPlayer",true,false)
	town.visibility_changed.connect(_rest_town_anims)
	combine_static()
	add_child(burst)
	burst.volume_db=-11
	for kind in ["pop","splash","clank"]:
		burst_cache[kind]=load("res://audio/"+kind+".wav")
	get_tree().quit_on_go_back=false
	_queue_warm_up()
	open_title()
func collect_static(node,groups):
	for child in node.get_children():
		if child==car or child==beacon or child==town or child==harbor_world or child==moon_world or child==dino_world or child==gp or child==toybox.fx_root or child.has_meta("glb_model"):continue
		if child is MeshInstance3D:
			if not (child.material_override is StandardMaterial3D):continue
			var key=child.mesh.get_class()
			if not groups.has(key):groups[key]=[]
			groups[key].append([child.global_transform,child.material_override.albedo_color,child.mesh])
			child.queue_free()
		elif child is Node3D:collect_static(child,groups)
func combine_static():
	var groups={}
	collect_static(self,groups)
	for key in groups:
		var group=groups[key]
		if group.is_empty():continue
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=group[0][2]
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=0.8
		static_road_mats.append(mat)
		mm.mesh.material=mat
		mm.instance_count=group.size()
		for k in group.size():
			mm.set_instance_transform(k,group[k][0])
			mm.set_instance_color(k,group[k][1])
		node.multimesh=mm
		add_child(node)
func _build_ring_colliders():
	for j in 4:
		var ang=j*PI/2
		var rot=Basis(Vector3.UP,ang)
		var swap=(j%2==1)
		var b_size=Vector3(5,4.4,8) if swap else Vector3(8,4.4,5)
		for i in range(-30,31,10):
			if i==0:continue
			district.solid_building(rot*Vector3(i,2.2,46),b_size,0.85)
		for x in [-27,-16,-7,7,16,27]:
			district.solid_cyl(rot*Vector3(x,1,42.9),0.45,2.0)
func world():
	toys.part(self,Vector3(0,-0.22,0),Vector3(90,0.36,90),"79cf82")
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
	var ring_models:Array=["sub_a.glb","comm_a.glb","sub_b.glb","comm_c.glb","sub_c.glb","comm_e.glb","sub_e.glb","comm_h.glb"]
	for j in 4:
		var row=Node3D.new()
		add_child(row)
		row.rotation.y=j*PI/2
		for i in range(-30,31,10):
			if i==0:continue
			var ci:int=posmod(int(i/10)+j+6,ring_models.size())
			if ModelKit.place(row,ring_models[ci],Vector3(i,0.0,46),Vector3(7.9,7.0,4.9),PI,true)==null:
				toys.part(row,Vector3(i,2.0,46),Vector3(7.9,4.0,4.9),"e76f51")
		for x in [-27,-16,-7,7,16,27]:
			var tf:String="tree_oak.glb" if (abs(x)%2==0) else "tree_detailed.glb"
			if ModelKit.place(row,tf,Vector3(x,0.0,42.9),Vector3(3.4,4.8,3.4),float(x)*0.4,true)==null:
				toys.part(row,Vector3(x,0.95,42.9),Vector3(0.6,2,0.6),"915839")
				toys.part(row,Vector3(x,2.7,42.9),Vector3(3.2,3.9,3.2),"26a263",1)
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
var box_cache:Dictionary={}
var pill_style:StyleBoxFlat=null
var burst_cache:Dictionary={}
var static_road_mats:Array=[]
func box(x,y,w,h,c,r=24):
	var key:String=str(c)+":"+str(r)
	var b:StyleBoxFlat=box_cache.get(key)
	if b==null:
		b=StyleBoxFlat.new()
		b.bg_color=Color(c)
		b.set_corner_radius_all(r)
		box_cache[key]=b
	ui.draw_style_box(b,Rect2(x,y,w,h))
var fit_cache:Dictionary={}
# Largest font size up to `size` that fits `words` in width w, so text shrinks instead of being cut off.
func fit_size(words:String,w:float,size:int,smallest:int=12)->int:
	var key:=words+"|"+str(int(w))+"|"+str(size)
	if fit_cache.has(key):return fit_cache[key]
	if fit_cache.size()>600:fit_cache.clear()
	var fitted:=size
	while fitted>smallest and ThemeDB.fallback_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted).x>w:fitted-=1
	fit_cache[key]=fitted
	return fitted
func label(words,x,y,w,size,c=cream):
	ui.draw_string(ThemeDB.fallback_font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_CENTER,w,fit_size(str(words),w,int(size)),Color(c))
func btn(x,y,w,h,icon,title,fn,color=cream):
	var b=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	for state in ["normal","hover","pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color(mint if state=="pressed" else color)
		style.set_corner_radius_all(22)
		style.border_width_bottom=5
		style.border_color=style.bg_color.darkened(.14)
		style.anti_aliasing=true
		style.shadow_color=Color("09294770")
		style.shadow_offset=Vector2(0,6)
		style.shadow_size=2
		b.add_theme_stylebox_override(state,style)
	b.draw.connect(func():
		if icon=="":
			b.draw_string(ThemeDB.fallback_font,Vector2(0,h/2+8),title,HORIZONTAL_ALIGNMENT_CENTER,w,fit_size(title,w-12,22),Color(ink))
		elif icon.length()>1:
			var width=minf(w-10,(h-36)*1.35)
			var top_offset=maxf(0,(h-width/1.35-36)/2)
			b.draw_set_transform(Vector2(w/2,top_offset+width*.61),0,Vector2(1,.17))
			b.draw_circle(Vector2.ZERO,width*.32,Color("28456320"))
			b.draw_set_transform(Vector2.ZERO)
			b.draw_texture_rect(art(icon),Rect2((w-width)/2,top_offset,width,width/1.35),false)
			b.draw_string(ThemeDB.fallback_font,Vector2(0,h-17),title,HORIZONTAL_ALIGNMENT_CENTER,w,fit_size(title,w-10,20 if w<210 else 25),Color(ink))
		else:
			var side=minf(h-22,76)
			if title and (h>=130 or (h>=64 and (w<130 or fit_size(title,w-side-32,22)<20))):
				# No room beside the icon: put the words underneath it.
				var text_size:=fit_size(title,w-12,22 if h>=130 else 16)
				side=minf(h-text_size-(44 if h>=130 else 18),84)
				var top:float=(h-side-text_size-8)/2-1
				b.draw_texture_rect(art(icon),Rect2((w-side)/2,top,side,side),false)
				b.draw_string(ThemeDB.fallback_font,Vector2(0,top+side+text_size+3),title,HORIZONTAL_ALIGNMENT_CENTER,w,text_size,Color(ink))
				return
			var left=18 if title else (w-side)/2
			b.draw_texture_rect(art(icon),Rect2(left,(h-side)/2,side,side),false)
			if title:b.draw_string(ThemeDB.fallback_font,Vector2(side+20,h/2+10),title,HORIZONTAL_ALIGNMENT_CENTER,w-side-32,fit_size(title,w-side-32,22),Color(ink))
	)
	b.pivot_offset=b.size/2
	b.button_down.connect(func():b.create_tween().tween_property(b,"scale",Vector2.ONE*0.92,0.05))
	b.button_up.connect(func():b.create_tween().tween_property(b,"scale",Vector2.ONE,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.pressed.connect(fn)
	ui.add_child(b)
	return b
var district=preload("res://scripts/District.gd").new()
var toybox=preload("res://scripts/ToyBox.gd").new()
var stations=preload("res://scripts/Stations.gd").new()
var zones=preload("res://scripts/WorldZones.gd").new()
var streetscape=preload("res://scripts/Streetscape.gd").new()
var harbor_world=preload("res://scripts/HarborWorld.gd").new()
var moon_world=preload("res://scripts/MoonWorld.gd").new()
var dino_world=preload("res://scripts/DinoWorld.gd").new()
var soundscape=preload("res://scripts/Soundscape.gd").new()
var gp=preload("res://scripts/GrandPrixMode.gd").new()
var gp_boats_tab:bool=false
var gp_hover_v:String="fire_truck"
var gp_item_btn:Button=null
var gp_item_btn_key:String=""
var paint_boats_tab:bool=false
var builder_tab:int=0
var builder_test_t:float=0.0
var train_throttle:float=0.0
var train_speed:float=0.0
var train_jobs=preload("res://scripts/TrainJobs.gd").new()
var train_btn_key:String=""
var train_rescues:int=0
var train_bell_cd:float=0.0
const TRAIN_STATIONS:Array=[
	{"name":"West Market Station","x":-34.0},
	{"name":"Central Park Station","x":-8.0},
	{"name":"Harbor Depot Station","x":34.0},
]
var train_action_btn:Button=null
var brush_pattern:String=""
var toy_btn
var gm=GameManager
var train_x=50.0
var walkers=[]
var walker_rigs=[]
var walker_root=Node3D.new()
var camera_focus=Vector3.ZERO
var cam_lead=Vector3.ZERO
var album_tex:ImageTexture
var shot_busy=false
var photo_note=0.0
var props=preload("res://scripts/JobProps.gd").new()
var crossings=preload("res://scripts/Crossings.gd").new()
const QuestKit=preload("res://scripts/QuestKit.gd")
const Walker=preload("res://scripts/Sidewalk.gd")
const Walker3D=preload("res://scripts/Walker3D.gd")
var trail=[]
var ball_node
var ball_pos=Vector3(5.0,1.1,5.0)
var ball_vel=Vector3.ZERO
var cone_nodes=[]
var mission_page=0
var album_photos=[]
var album_idx=0
var hud_retract=0.0
var steer_hold_t=0.0
var steer_release_t=0.0
var retract_nodes=[]
var shop_bounce=0.0
var shop_bay:Node3D=null
var shop_turntable:Node3D=null
var shop_crew:Array=[]
var mud_splash_cd=0.0
var wash_splash_cd=0.0
var step_pulse=0.0
var action_pops=[]
var turntable_spin=true

var voice_btn
var music_btn
func voice_control():
	for b in [voice_btn,music_btn]:
		if is_instance_valid(b):
			b.hide()
			b.queue_free()
	voice_btn=btn(836,12,165,88,"","Voice OFF" if VoiceManager.muted else "Voice ON",mute_voice,"ffbd9a" if VoiceManager.muted else mint)
	music_btn=btn(1011,12,139,88,"","Music ON" if MusicManager.enabled else "Music OFF",toggle_music,mint if MusicManager.enabled else "ffbd9a")
func toggle_music():
	MusicManager.toggle_music()
	gm.haptic(15)
	if stage=="settings":settings()
	else:voice_control()
func mute_voice():
	VoiceManager.toggle_mute()
	voice_control()
	if not VoiceManager.muted and stage=="garage":repeat_call()
func patrol():
	mode=2
	stage="garage"
	pick("police_car")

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
	ui.queue_redraw()
	for b in ui.get_children():
		b.hide()
		b.queue_free()
	cards.clear()
	secret=false
	dragging=false
	holding=false
func clear():
	crossings.whistle.stop()
	crossings.bell.stop()
	zones.stop_ambience()
	hud_retract=0.0
	steer_hold_t=0.0
	steer_release_t=0.0
	retract_nodes.clear()
	stage="idle"
	job_voice.clear()
	job_wait=0.0
	_set_town_hazards(true)
	train_jobs.clear()
	VoiceManager.stop()
	wipe()
	cam.rotation_degrees.y=0.0
	if is_instance_valid(preview):preview.hide();preview.queue_free()
	if is_instance_valid(shop_bay):shop_bay.hide();shop_bay.queue_free()
	shop_bay=null
	shop_turntable=null
	shop_crew.clear()
	if is_instance_valid(buddy):buddy.queue_free()
	buddy=null
	clear_event()
	toybox.reset_vehicle_state()
	toybox.clear_ephemeral()
	car.enabled=false
	car.steering=false
	car.reset_sticks()
	car.velocity=Vector3.ZERO
	if car.siren_active:car.toggle_siren()
	car.horn.stop()
	car.headlights.hide()
	car.audio_player.volume_db=-80
	car.hide()
	town.visible=false
	harbor_world.deactivate()
	moon_world.deactivate()
	dino_world.deactivate()
	gp.deactivate()
	soundscape.set_silent()
	set_weather(0)
# Drawn above every button: screen fades and the sticker pop
var overlay:=Control.new()
var veil:float=0.0
var seen_scene:String=""
var pop_icon:String=""
var pop_t:float=0.0
const POP_TIME:=2.6
func _build_overlay():
	var layer:=CanvasLayer.new()
	layer.layer=5
	add_child(layer)
	layer.add_child(overlay)
	overlay.size=Vector2(1280,720)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_paint_overlay)
func _scene_group()->String:
	if stage in ["drive","swap"]:return "drive"+str(mode)
	if stage in ["action","win"]:return "action"
	if stage in ["settings","transfer","players","name","album","missions","stickers","garage","title"]:return "menu"
	return stage
func _overlay_tick(dt:float):
	var now:=_scene_group()
	if now!=seen_scene:
		if seen_scene!="":veil=1.0
		seen_scene=now
	var busy:bool=veil>0.0 or pop_t>0.0
	veil=maxf(0.0,veil-dt*3.6)
	pop_t=maxf(0.0,pop_t-dt)
	if busy:overlay.queue_redraw()
func _paint_overlay():
	if veil>0.0:overlay.draw_rect(Rect2(-200,-200,1680,1120),Color(0.07,0.2,0.34,smoothstep(0.0,1.0,veil)))
	if pop_t<=0.0:return
	var t:=POP_TIME-pop_t
	var grow:=clampf(t/0.35,0.0,1.0)
	var size:=1.0+sin(grow*PI)*0.35 if grow<1.0 else 1.0+sin(t*6.0)*0.03
	size*=smoothstep(0.0,1.0,minf(grow*1.6,1.0))
	var fly:=smoothstep(0.0,1.0,clampf((t-1.9)/0.7,0.0,1.0))
	var at:=Vector2(640,300).lerp(Vector2(640,-120),fly)
	overlay.draw_set_transform(at,sin(t*3.0)*0.08,Vector2.ONE*size)
	for i in 12:
		var ray:=Vector2.RIGHT.rotated(i*TAU/12+t*0.7)
		overlay.draw_line(ray*120,ray*172,Color("ffcf44"),12,true)
	overlay.draw_circle(Vector2(0,6),122,Color("0d274588"))
	overlay.draw_circle(Vector2.ZERO,120,Color.WHITE)
	overlay.draw_circle(Vector2.ZERO,106,Color("6df3c8"))
	var tex:Texture2D=art(pop_icon)
	var box_size:=Vector2(150,150)
	if pop_icon.length()>1:box_size=Vector2(176,130)
	overlay.draw_texture_rect(tex,Rect2(-box_size/2,box_size),false)
	overlay.draw_set_transform(Vector2.ZERO)

const BOOK:=[["town","🚨"],["dino","🦖"],["moon","🚀"],["bay","⛵"],["train","🚂"]]
func book_total()->int:
	var n:=0
	for b in BOOK:n+=book_ids(b[0]).size()
	return n
func book_ids(world:String)->Array:
	QuestKit.info(world,"")
	return QuestKit._catalog.get(world,{}).keys()
func sticker_icon(world:String,id:String)->String:
	return id if world=="town" else str(QuestKit.info(world,id)["icon"])
# True when this finished game earned a new sticker
func give_sticker(world:String,id:String)->bool:
	if not book_ids(world).has(id) or not gm.add_sticker(world,id):return false
	pop_icon=sticker_icon(world,id)
	pop_t=POP_TIME
	if gm.sticker_count(world)>=book_ids(world).size():
		gm.total_stars+=5
		gm.save_profile()
		book_done=world
	return true
var book_done:String=""
# Every mini-game ends here: praise, plus a sticker the first time
func finish_minigame(world:String,id:String):
	if give_sticker(world,id):
		VoiceManager.speak(str(QuestKit.info("stickers","page" if book_done==world else "new")["say"]))
		if book_done==world:car.sound("07_party_kazoo.wav")
		book_done=""
	else:VoiceManager.named("Great work, {kid}!")
var book_page:String="town"
func open_stickers(page_id:String=""):
	var arriving:bool=stage!="stickers"
	clear()
	stage="stickers"
	if page_id!="":book_page=page_id
	btn(26,18,96,82,"🏡","",open_title)
	for i in BOOK.size():
		btn(26,126+i*114,140,102,BOOK[i][1],"%d/%d"%[gm.sticker_count(BOOK[i][0]),book_ids(BOOK[i][0]).size()],open_stickers.bind(BOOK[i][0]),yellow if book_page==BOOK[i][0] else cream)
	var ids:=book_ids(book_page)
	var cols:int=7 if ids.size()>8 else 4
	var rows:int=ceili(float(ids.size())/cols)
	var w:float=1060.0/cols
	var h:float=minf(570.0/rows,250.0)
	for i in ids.size():
		var id:String=ids[i]
		var got:bool=gm.has_sticker(book_page,id)
		var b:Button=btn(190+(i%cols)*w,126+(i/cols)*h,w-12,h-14,sticker_icon(book_page,id),"" if book_page!="town" else str(gm.get_vehicle_info(id).get("name",id)),play_sticker.bind(book_page,id),mint if got else "7f97b3")
		if not got:b.modulate=Color(1,1,1,0.8)
	if arriving:VoiceManager.speak(str(QuestKit.info("stickers","book")["say"]))
# Tapping a picture plays that game
func play_sticker(world:String,id:String):
	gm.haptic(18)
	match world:
		"moon":
			garage(7)
			pick("moon_rover")
			moon_world.play_now(id)
		"dino":
			garage(8)
			pick("safari_jeep")
			dino_world.play_now(id)
		"bay":
			garage(4)
			var b_pick:String="fire_boat"
			match id:
				"tow":b_pick="tug_boat"
				"mail":b_pick="mail_ferry"
				"ring":b_pick="coast_guard_boat"
				"slalom":b_pick="police_boat"
				"cleanup","treasure":b_pick="hovercraft"
			pick(b_pick)
			harbor_world.play_now(id)
		"train":
			start_train_mode()
			train_jobs.start(id,1.6)
		_:
			garage(2)
			pick(id)
			jobs_said.erase(id)

# Get slow first-time loads out of the way on the title screen, a little each frame
var warm_list:Array=[]
func _warm_tick():
	if warm_list.is_empty():return
	var job=warm_list.pop_back()
	if job[0]=="art":art(job[1])
	elif job[0]=="horn":
		if not car.horn_cache.has(job[1]):car.horn_cache[job[1]]=load("res://audio/horns/"+job[1])
	elif job[0]=="wheel":_make_color_wheel()
	elif job[0]=="truck":
		var probe:=Node3D.new()
		toys.truck(probe,job[1],{})
		probe.free()
func _queue_warm_up():
	warm_list.append(["wheel",""])
	for t in gm.VEHICLE_CATALOG.keys()+gm.get_boat_vehicles()+["custom_truck","safari_jeep","moon_rover","space_shuttle"]:
		warm_list.append(["truck",t])
	for f in ["07_party_kazoo.wav","13_dino_roar.wav","15_slide_whistle_up.wav","05_duck_quack.wav","03_awooga.wav","16_tuba_oompah.wav"]:warm_list.append(["horn",f])
	for t in gm.VEHICLE_CATALOG.keys()+gm.get_boat_vehicles()+["custom_truck","safari_jeep","moon_rover","space_shuttle"]:warm_list.append(["art",t])

# Android's back swipe used to close the game mid-drive. Now it steps back through menus and is ignored while driving.
var quit_ask_t:float=0.0
func _notification(what):
	if what!=NOTIFICATION_WM_GO_BACK_REQUEST or not is_inside_tree():return
	match stage:
		"title":
			if quit_ask_t>0.0:get_tree().quit()
			else:quit_ask_t=2.5
		"drive","swap","action","train","gp_race","gp_draft","handoff":pass
		"garage","stickers","builder","gp_pick":open_title()
		"gp_museum":open_gp_pick(false)
		"transfer":settings()
		"name":switch_kid()
		"shop":leave_shop()
		"album":garage(3)
		_:garage(mode)
func open_title():
	MusicManager.set_carnival_proximity(0.0,1.0)
	harbor_world.deactivate()
	gp.deactivate()
	soundscape.set_silent()
	apply_power()
	zones.restore_stars()
	clear()
	stage="title"
	town.show()
	cam.size=22.0
	cam.rotation_degrees.x=-38
	btn(32,18,312,76,"👥",gm.kid,switch_kid,mint if gm.slot=="Ezra" else "85cfff")
	voice_control()
	btn(1158,18,86,76,"⚙","",settings)
	btn(390,468,500,118,"⭐","PLAY SIREN CITY!",garage.bind(0),yellow)
	btn(140,478,226,98,"🌟","Stickers",open_stickers.bind(""),"ffdfef")
	btn(914,478,226,98,"🎨","Paint",garage.bind(3),"ffdfef")
	var row:=[["🛞","Free Drive",garage.bind(2),mint],["🦖","Dinos",garage.bind(8),"a6df95"],["🚀","Moon",garage.bind(7),"c9a7ff"],["⛵","Boats",garage.bind(4),"72e1ff"],["🚂","Drive Train",start_train_mode,"ff832a"],["🛠","Build Truck",open_truck_builder.bind(0),"ffd440"],["🏁","Grand Prix",open_gp_pick,"ff9ebb"]]
	for i in row.size():btn(26+i*176,596,170,100,row[i][0],row[i][1],row[i][2],row[i][3])
	VoiceManager.named("Welcome, {kid}!")

func open_gp_pick(speak_intro:bool=true):
	MusicManager.set_carnival_proximity(0.0,1.0)
	harbor_world.deactivate()
	gp.deactivate()
	soundscape.set_silent()
	clear()
	mode=6
	stage="gp_pick"
	town.show()
	cam.size=22.0
	cam.rotation_degrees.x=-40
	btn(26,18,82,78,"🏡","",garage.bind(0))
	var ast_lbl:String="⭐ Toddler Assist" if gp.assist_mode else "⚡ Pro Cup"
	btn(118,18,224,78,"⭐" if gp.assist_mode else "⚡",ast_lbl,func():gp.assist_mode=not gp.assist_mode;gm.haptic(16);open_gp_pick(false),mint if gp.assist_mode else "ff832a")
	var ctrl_lbl:String="🛞 Twin-Stick" if gm.is_twin_stick() else "👆 1-Finger"
	btn(350,18,196,78,"🛞" if gm.is_twin_stick() else "👆",ctrl_lbl,func():gm.toggle_twin_stick();car.twin_stick=gm.is_twin_stick();gm.haptic(16);open_gp_pick(false),"72e1ff" if gm.is_twin_stick() else cream)
	var flt_lbl:String="🚨 Trucks" if gp_boats_tab else "⛵ Boats"
	btn(554,18,166,78,"🚨" if gp_boats_tab else "⛵",flt_lbl,func():gp_boats_tab=not gp_boats_tab;gm.haptic(16);open_gp_pick(false),"72e1ff" if not gp_boats_tab else yellow)
	var tr_icon:String="🏆"
	var tr_lbl:String="8-Cup"
	if gp.selected_track_idx>=0 and gp.selected_track_idx<gp.tracks.size():
		var trd:Dictionary=gp.tracks[gp.selected_track_idx]
		tr_icon=str(trd.get("icon","🏁"))
		tr_lbl=str(gp.selected_track_idx+1)+". "+str(trd.get("short_name","Track"))
	btn(728,18,186,78,tr_icon,tr_lbl,func():
		gp.selected_track_idx+=1
		if gp.selected_track_idx>=gp.tracks.size():
			gp.selected_track_idx=-1
		gm.haptic(16)
		open_gp_pick(false)
	,"ffcf44" if gp.selected_track_idx<0 else "ff9ebb")
	var wx_lbl:String="Chaos" if gp.chaos_weather_enabled else "Clear"
	btn(922,18,136,78,"🌈" if gp.chaos_weather_enabled else "🌞",wx_lbl,func():gp.chaos_weather_enabled=not gp.chaos_weather_enabled;gm.haptic(16);open_gp_pick(false),"c084fc" if gp.chaos_weather_enabled else cream)
	btn(1066,18,92,78,"🏆","",open_gp_museum,"ffd440")
	btn(1166,18,80,78,"⚙","",settings)
	var fleet:Array=gm.get_boat_vehicles() if gp_boats_tab else (["custom_truck","safari_jeep","moon_rover","space_shuttle"]+gm.VEHICLE_CATALOG.keys())
	if not fleet.has(gp_hover_v):
		gp_hover_v=str(fleet[0])
	grid(fleet,start_gp_cup,118,452)
	for vt in cards.keys():
		var cb:Button=cards[vt]
		cb.mouse_entered.connect(func():gp_hover_v=str(vt);ui.queue_redraw())
	if speak_intro:
		VoiceManager.named("Welcome to Siren Grand Prix, {kid}! Pick your favorite racer!")

func open_gp_museum():
	wipe()
	stage="gp_museum"
	btn(26,18,96,78,"⬅","",open_gp_pick.bind(false),yellow)
	btn(1020,18,224,78,"🏁","Back to Race!",open_gp_pick.bind(false),mint)

func start_gp_cup(v_type:String):
	gp.cup_race_num=1 if gp.selected_track_idx<0 else (gp.selected_track_idx+1)
	gp.cup_start_race=gp.cup_race_num
	gp.cup_points=0
	gp.cup_trophy_tier=""
	gp.endless_mode=false
	gp.picked_upgrades.clear()
	gp.rerolls_left=1
	start_gp_race(v_type,gp.selected_track_idx)

func start_gp_race(v_type:String,track_i:int=-1):
	MusicManager.set_carnival_proximity(0.0,1.0)
	harbor_world.deactivate()
	clear()
	mode=6
	stage="gp_race"
	car.twin_stick=gm.is_twin_stick()
	car.reset_sticks()
	var ti:int=track_i if track_i>=0 else posmod(gp.cup_race_num-1,maxi(1,gp.tracks.size()))
	gp.start_race(v_type,ti)
	car.audio_player.volume_db=-14
	follow()
	hud_retract=0.0
	steer_hold_t=0.0
	steer_release_t=0.0
	retract_nodes.clear()
	_register_retract(btn(22,20,88,82,"🏡","",open_gp_pick),Vector2(-150,-110))
	btn(28,580,136,106,"🚨","",car.toggle_siren,"ffccbf")
	btn(1116,580,136,106,"📣","",car.play_horn,yellow)
	gp_item_btn=null
	gp_item_btn_key=""
	_update_gp_item_button(true)
	weather_button()
	set_weather(int(gp.active_forecast.get("weather_idx",weather)))
	_set_town_hazards(gp.is_water_track or gp.is_moon_track or gp.is_dino_track)

# The train and traffic only move in the driving modes. Left parked on a race circuit they were solid walls.
func _set_town_hazards(on:bool):
	train.visible=on
	train.collision_layer=4 if on else 0
	for a in district.traffic:
		a[0].visible=on
		a[0].collision_layer=4 if on else 0
	if not on:crossings.tick(10.0,-200.0,clock,car)

func _update_gp_item_button(force:bool=false):
	if stage!="gp_race" or gp.state=="finished":return
	var cur_id:String=str(gp.player_items[0]) if not gp.player_items.is_empty() else ""
	var rolling:bool=gp.roulette_t>0.0
	var key:String=("roll" if rolling else cur_id)+":"+str(gp.player_items.size())
	if not force and key==gp_item_btn_key and is_instance_valid(gp_item_btn):
		return
	gp_item_btn_key=key
	if is_instance_valid(gp_item_btn):
		gp_item_btn.hide()
		gp_item_btn.queue_free()
		gp_item_btn=null
	if rolling:
		gp_item_btn=btn(420,572,440,112,"✨","Rolling Item...",func():gp.use_player_item();_update_gp_item_button(true),yellow)
	elif cur_id!="":
		var info:Dictionary=gp.get_item_info(cur_id)
		var lbl_t:String=str(info["name"])+(" (+1)" if gp.player_items.size()>1 else "!")
		gp_item_btn=btn(420,572,440,112,str(info["icon"]),lbl_t,func():gp.use_player_item();_update_gp_item_button(true),str(info["color"]))
	else:
		gp_item_btn=btn(420,584,440,94,"⭐","Hit ? Cubes for Items!",func():car.play_horn(),"1c4b7a")

func on_gp_race_finished():
	wipe()
	btn(22,20,88,82,"🏡","",garage.bind(0))
	if gp.cup_race_num<gp.cup_total_races or gp.endless_mode:
		btn(210,566,430,108,"✨","Pick Upgrade -> Race "+str(gp.cup_race_num+1)+"!",open_gp_draft,yellow)
		btn(662,566,240,108,"🏎","New Cup",open_gp_pick,mint)
		if gm.turn_taking:
			btn(924,566,304,108,"🔁","Pass to "+gm.next_turn_name()+"!",open_turn_handoff.bind(true),"ff832a")
		else:
			btn(924,566,240,108,"🏡","Garage",garage.bind(0),cream)
	else:
		btn(90,566,340,106,"⚡","Endless Gauntlet (R9+)",func():gp.endless_mode=true;open_gp_draft(true),"c084fc")
		btn(450,566,246,106,"🏆","Trophy Room",open_gp_museum,yellow)
		btn(716,566,246,106,"🏁","New Cup!",open_gp_pick,mint)
		btn(982,566,210,106,"🏡","Garage",garage.bind(0),cream)

func open_gp_draft(roll_fresh:bool=true):
	wipe()
	stage="gp_draft"
	if roll_fresh or gp.draft_choices.is_empty():
		gp.open_draft()
		if roll_fresh:
			VoiceManager.named("Awesome race, {kid}! Pick a super upgrade for your racer!")
	btn(26,18,96,78,"🏡","",garage.bind(0))
	if gp.rerolls_left>0:
		btn(920,18,324,78,"✨","Reroll Cards ("+str(gp.rerolls_left)+")",func():gp.reroll_draft();car.sound("08_boing_spring.wav");gm.haptic(18);open_gp_draft(false),yellow)
	for i in gp.draft_choices.size():
		var u:Dictionary=gp.draft_choices[i]
		var uid:int=int(u["id"])
		var col:String=gp.upg_engine.rarity_color(str(u.get("rarity","common")))
		var cx:int=68+i*394
		var b:Button=btn(cx,162,356,374,str(u["icon"]),str(u["name"]),func():
			gm.haptic(28)
			car.sound("20_trumpet_charge.wav")
			gp.pick_upgrade(uid,false)
			start_gp_race(gp.player_vehicle)
		,col)
		b.pivot_offset=b.size/2
		b.mouse_entered.connect(func():
			var tw=b.create_tween()
			tw.tween_property(b,"scale",Vector2.ONE*1.04,0.1)
		)
		b.mouse_exited.connect(func():
			var tw=b.create_tween()
			tw.tween_property(b,"scale",Vector2.ONE,0.1)
		)

func start_train_mode():
	MusicManager.set_carnival_proximity(0.0,1.0)
	harbor_world.deactivate()
	clear()
	mode=5
	stage="train"
	town.show()
	car.hide()
	car.enabled=false
	car.steering=false
	car.audio_player.volume_db=-80
	train_throttle=1.0
	train_speed=5.5
	train_x=clampf(train_x,-44.0,44.0)
	train.position=Vector3(train_x,0,31)
	train.reset_physics_interpolation()
	beacon.show()
	train_jobs.start("passengers",1.6)
	beacon.position=Vector3(train_jobs.target_x(),0.18,31.0)
	cam.size=20.0
	cam.rotation_degrees.x=-44
	btn(22,20,88,82,"🏡","",garage.bind(0))
	if gm.turn_taking:
		btn(910,20,122,82,"🔁",gm.next_turn_name(),open_turn_handoff.bind(true),yellow)
	weather_button()
	set_weather(weather)
	btn(28,582,168,104,"⬅","Back",func():train_throttle=-1.0;gm.haptic(16),"ffbd9a")
	btn(210,582,158,104,"🛑","Stop",func():train_throttle=0.0;gm.haptic(16),cream)
	btn(382,582,172,104,"➡","Chug!",func():train_throttle=1.0;gm.haptic(16),mint)
	btn(568,582,178,104,"⚡","Fast!",func():train_throttle=1.8;gm.haptic(18),yellow)
	train_btn_key=""
	_update_train_button()
	btn(1036,582,216,104,"🔔","Whistle!",train_blast_whistle,"ffcf44")
	train_blast_whistle()

func train_blast_whistle():
	soundscape.play_whistle()
	train_jobs.whistle()
	gm.haptic(26)
	toybox.spawn_splash(Vector3(train_x-3.0,3.8,31.0),"ffffff",9)
	zones.on_horn_honked(Vector3(train_x,0,31))

func train_pickup_station():
	if not train_jobs.act():
		train_blast_whistle()
	_update_train_button()

func _update_train_button():
	var face:Array=train_jobs.button()
	var key:=str(face[0])+str(face[1])
	if key!=train_btn_key or not is_instance_valid(train_action_btn):
		train_btn_key=key
		if is_instance_valid(train_action_btn):
			train_action_btn.hide()
			train_action_btn.queue_free()
		train_action_btn=btn(766,582,254,104,face[0],face[1],train_pickup_station,mint)
	train_action_btn.modulate=Color("fff2a1") if face[2] else Color("cfe3f8")

func garage(m):
	if m==5:
		start_train_mode()
		return
	if m==6:
		open_gp_pick()
		return
	MusicManager.set_carnival_proximity(0.0,1.0)
	harbor_world.deactivate()
	gp.deactivate()
	soundscape.set_silent()
	apply_power()
	zones.restore_stars()
	clear()
	stage="garage"
	mode=m
	town.show()
	cam.size=22.0
	cam.rotation_degrees.x=-40
	gm.current_mode="construction" if m==1 else "emergency"
	if m==2:message="Free drive! {kid}, pick any vehicle and explore the town!"
	elif m==3:message="Choose a vehicle to paint, {kid}!"
	elif m==4:message="Ahoy, {kid}! Pick a rescue boat and sail Siren Bay!"
	elif m==7:message="Have fun, {kid}! Touch the grass or road to drive."
	elif m==8:message="Have fun, {kid}! Touch the grass or road to drive."
	else:
		s=gm.pick_next_scenario()
		message="Calling {kid}! "+s.dispatch_script
	repeat_call()
	btn(32,18,312,76,"👥",gm.kid,switch_kid,mint if gm.slot=="Ezra" else "85cfff")
	voice_control()
	btn(1158,18,86,76,"⚙","",settings)
	btn(700,16,124,82,"🌟","★ "+str(gm.total_stars),open_stickers.bind(""),"ffdfef")
	for i in 9:
		btn(26+122*i,111,116,80,["🚨","🚧","🛞","🎨","⛵","🚂","🏁","🚀","🦖"][i],["Rescue","Build","Free","Paint","Boats","Train","Race","Moon","Dinos"][i],garage.bind(i),yellow if mode==i else cream)
	btn(1134,111,110,80,"🚓","",patrol,yellow)
	if mode<2:
		btn(22,209,105,86,"🔊","",repeat_call,mint)
		btn(1134,209,110,86,"🎯","",open_missions,yellow)
	elif mode==3:
		btn(76,605,356,88,"🏆","My truck photos",open_album,mint)
		btn(462,605,356,88,"🛠","Build Super-Truck!",open_truck_builder.bind(0),yellow)
		var b_lbl:String="🚨 Paint Trucks (18)" if paint_boats_tab else "⛵ Paint Boats (6)"
		btn(848,605,356,88,"⛵" if not paint_boats_tab else "🚨",b_lbl,func():paint_boats_tab=not paint_boats_tab;gm.haptic(16);garage(3),"72e1ff" if not paint_boats_tab else yellow)
	var fleet_list:Array=gm.get_dino_vehicles() if m==8 else (gm.get_space_vehicles() if m==7 else (gm.get_boat_vehicles() if (m==4 or (m==3 and paint_boats_tab)) else (gm.get_mode_vehicles() if m<2 else (["custom_truck","safari_jeep","moon_rover","space_shuttle"]+gm.VEHICLE_CATALOG.keys() if m==2 else ["safari_jeep","moon_rover","space_shuttle"]+gm.VEHICLE_CATALOG.keys()))))
	grid(fleet_list,pick,315 if m<2 else 212,365 if m<2 else (380 if m==3 else 464))
func grid(fleet,callback,y,h):
	var cols=8 if fleet.size()>14 else (7 if fleet.size()>10 else (3 if fleet.size()==6 else 5))
	var rows=ceili(float(fleet.size())/cols)
	var width=floori(1220.0/cols)
	var height=floori(float(h)/rows)
	for i in fleet.size():
		var t=fleet[i]
		var cnt=min(cols,fleet.size()-i/cols*cols)
		var x=640-cnt*width/2+i%cols*width
		var color=["ffe2db","d4ecff","cffae7","fff2b9","efe6ff"][i%5]
		var b=btn(x+5,y+height*(i/cols),width-11,height-15,t,gm.get_vehicle_info(t).name,callback.bind(t),mint if stage=="swap" and t==car.vehicle_type else color)
		b.pivot_offset=b.size/2
		b.mouse_entered.connect(func():
			var tw=b.create_tween()
			tw.tween_property(b,"scale",Vector2.ONE*1.045,0.1)
		)
		b.mouse_exited.connect(func():
			var tw=b.create_tween()
			tw.tween_property(b,"scale",Vector2.ONE,0.1)
		)
		cards[t]=b
		if stage=="swap":swaps.append(b)
func repeat_call():
	VoiceManager.named(message)
var handoff_from_free:bool=false
var handoff_prev_kid:String=""
var handoff_timer:float=0.0
var name_entry:LineEdit
func switch_kid():
	clear()
	stage="players"
	btn(26,18,104,86,"🏡","",garage.bind(mode))
	btn(183,152,436,118,"👦","Ezra",choose_player.bind("Ezra"),mint)
	btn(661,152,436,118,"🧒","Liam",choose_player.bind("Liam"),"85cfff")
	if gm.custom_name.is_empty():
		btn(183,300,914,112,"⭐","Add your name",enter_name,yellow)
	else:
		btn(183,300,611,112,"⭐",gm.custom_name,choose_player.bind("Custom"),yellow)
		btn(820,300,277,112,"","Rename",enter_name)
	var t_lbl:String="Turn-Taking: ON ("+gm.kid+" / "+gm.next_turn_name()+")" if gm.turn_taking else "Turn-Taking: OFF (Tap to take turns!)"
	btn(183,440,914,104,"🔁",t_lbl,func():gm.toggle_turn_taking();gm.haptic(18);switch_kid(),mint if gm.turn_taking else cream)
func open_turn_handoff(from_free:bool=false):
	MusicManager.set_carnival_proximity(0.0,1.0)
	handoff_from_free=from_free
	handoff_prev_kid=gm.kid
	var saved_v:String=car.vehicle_type if is_instance_valid(car) else "fire_truck"
	clear()
	gm.advance_turn()
	zones.restore_stars()
	apply_power()
	stage="handoff"
	handoff_timer=0.0
	gm.haptic(28)
	car.sound("20_trumpet_charge.wav")
	VoiceManager.named("Pass the phone to {kid}!")
	btn(26,18,104,86,"🏡","",garage.bind(mode))
	btn(330,545,620,118,"⭐","I'm Ready, "+gm.kid+"!",func():
		gm.haptic(22)
		if handoff_from_free:
			if mode==6:
				start_gp_race(saved_v)
			elif mode==5:
				start_train_mode()
			elif mode==4:
				town.hide()
				harbor_world.activate(saved_v)
				start_drive(saved_v)
			elif mode==7 or mode==8:
				stage="garage"
				pick(saved_v)
			else:
				town.show()
				start_drive(saved_v)
		else:
			garage(mode)
	,mint)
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
func apply_power():
	var low=gm.profile.get("eco",false)
	Engine.max_fps=30 if low else 60
	light.shadow_enabled=not low
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
func settings():
	MusicManager.set_carnival_proximity(0.0,1.0)
	clear()
	stage="settings"
	voice_control()
	btn(28,22,94,86,"🏡","",garage.bind(mode))
	btn(120,136,500,82,"👆","Hold to help" if gm.profile.hold else "Tap and drag",toggle_setting.bind("hold"),mint)
	btn(660,136,500,82,"🔊","Play welcome",func():VoiceManager.named("Welcome, {kid}!"))
	btn(120,236,500,82,"🎵","Music: "+("ON" if MusicManager.enabled else "OFF"),func():MusicManager.toggle_music();settings(),mint if MusicManager.enabled else "ffbd9a")
	btn(660,236,500,82,"🎶","Song: "+MusicManager.current_name(),func():MusicManager.next_track();settings(),yellow)
	btn(120,336,244,82,"⚡","Buzz: "+("ON" if gm.profile.get("haptics",true) else "OFF"),toggle_setting.bind("haptics"),mint if gm.profile.get("haptics",true) else cream)
	btn(378,336,244,82,"🔍","Map: "+("ON" if gm.profile.get("minimap",true) else "OFF"),toggle_setting.bind("minimap"),mint if gm.profile.get("minimap",true) else cream)
	btn(636,336,244,82,"🔁","Turns: "+("ON" if gm.turn_taking else "OFF"),func():gm.toggle_turn_taking();gm.haptic(18);settings(),mint if gm.turn_taking else cream)
	btn(894,336,266,82,"🛞" if gm.is_twin_stick() else "👆","Twin-Stick" if gm.is_twin_stick() else "1-Finger",func():gm.toggle_twin_stick();car.twin_stick=gm.is_twin_stick();gm.haptic(18);settings(),"72e1ff" if gm.is_twin_stick() else mint)
	btn(294,600,338,85,"⚡","Battery saver "+("ON" if gm.profile.get("eco",false) else "OFF"),toggle_setting.bind("eco"),mint if gm.profile.get("eco",false) else cream)
	btn(648,600,338,85,"💾","Move progress",open_transfer,"72e1ff")
	var b=btn(292,472,696,88,"🔓" if gm.profile.all else "🔒","Hold 3 seconds • "+("Use star unlocks" if gm.profile.all else "Unlock all"),func():pass,yellow)
	b.button_down.connect(func():secret=true;parent_time=0)
	b.button_up.connect(func():secret=false)
var transfer_note:String=""
var transfer_bundle:Dictionary={}
# Grown-up screen: copy every player's progress as a text code, or paste one from another device
func open_transfer(note:String=""):
	clear()
	stage="transfer"
	transfer_note=note
	btn(28,22,94,86,"⬅","",settings)
	if transfer_bundle.is_empty():
		btn(120,170,1040,110,"📤","Copy my progress code",func():
			DisplayServer.clipboard_set(gm.export_code())
			gm.haptic(20)
			open_transfer("Copied! Paste it into a message or note, then open that on the other device.")
		,mint)
		btn(120,310,1040,110,"📥","Paste a progress code",func():
			transfer_bundle=gm.read_code(DisplayServer.clipboard_get())
			open_transfer("That doesn't look like a whole Siren City code. Copy the entire message and try again." if transfer_bundle.is_empty() else "")
		,yellow)
		if gm.can_undo_import():
			btn(120,450,1040,90,"🔄","Undo the last paste",func():
				var ok:bool=gm.undo_import()
				apply_power()
				open_transfer("Back to how it was before." if ok else "Couldn't undo. Nothing was changed.")
			,cream)
	else:
		btn(120,520,500,110,"❌","Keep what's here",func():transfer_bundle={};open_transfer(),cream)
		var b=btn(660,520,500,110,"✅","Hold 3 seconds to replace",func():pass,yellow)
		b.button_down.connect(func():secret=true;parent_time=0)
		b.button_up.connect(func():secret=false)
func finish_transfer():
	secret=false
	parent_time=0
	var ok:bool=gm.import_bundle(transfer_bundle)
	transfer_bundle={}
	apply_power()
	open_transfer("Done! Progress moved to this device." if ok else "Something went wrong saving. Please try again.")
func toggle_setting(key):
	gm.profile[key]=not gm.profile.get(key,false)
	apply_power()
	gm.save_profile()
	gm.haptic(18)
	settings()
func pick(t):
	if stage!="garage":return
	if mode==3:
		selected=t
		draft=gm.skin(t)
		turn=0.93
		turntable_spin=true
		tab=0
		page=0
		paint_undo.clear()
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
	if mode==4:
		town.hide()
		car.position=harbor_world.SPAWN_POS
		car.rotation.y=0.0
		harbor_world.activate(t)
		start_drive(t)
		VoiceManager.named("Set sail, {kid}! Touch the water to steer your boat!")
		return
	if mode==7:
		town.hide()
		harbor_world.deactivate()
		dino_world.deactivate()
		car.position=moon_world.SPAWN_POS
		car.rotation.y=PI
		moon_world.activate(t)
		start_drive(t)
		_apply_moon_lighting()
		VoiceManager.named("Have fun, {kid}! Touch the grass or road to drive.")
		return
	if mode==8:
		town.hide()
		harbor_world.deactivate()
		moon_world.deactivate()
		car.position=dino_world.SPAWN_POS
		car.rotation.y=PI
		dino_world.activate(t)
		start_drive(t)
		VoiceManager.named("Have fun, {kid}! Touch the grass or road to drive.")
		return
	harbor_world.deactivate()
	moon_world.deactivate()
	dino_world.deactivate()
	car.terrain_provider=zones
	town.show()
	car.position=Vector3.ZERO
	car.rotation.y=0
	start_drive(t)
	if mode<2:
		target=Vector3(s.target_zone[0],0.14,s.target_zone[2])
		if target.length()<5:target.x=12
		target=district.safe(target,2.6)
		beacon.position=Vector3(target.x,target.y+zones.get_ground_height(target.x,target.z),target.z)
		beacon.show()
		VoiceManager.named("Roll out, {kid}! Follow the arrow to the yellow circle!")
	else:VoiceManager.named("Have fun, {kid}! Touch the grass or road to drive.")
func start_drive(t):
	clear_event()
	wipe()
	car.twin_stick=gm.is_twin_stick()
	car.reset_sticks()
	if car.siren_active:car.toggle_siren()
	car.show()
	car.configure_vehicle(t)
	if mode==7:
		car.low_gravity=true
		car.moon_bounds=true
		car.terrain_provider=moon_world
		moon_world._attach_space_helmet()
	elif mode==8:
		car.dino_bounds=true
		car.terrain_provider=dino_world
	if mode!=4 and mode!=7 and mode!=8 and not car.flight:car.position=district.safe(car.position)
	trail.clear()
	car.enabled=true
	car.steering=false
	car.audio_player.volume_db=-14
	stage="drive"
	follow()
	hud_retract=0.0
	steer_hold_t=0.0
	steer_release_t=0.0
	retract_nodes.clear()
	_register_retract(btn(22,20,88,82,"🏡","",garage.bind(mode)),Vector2(-150,-110))
	btn(28,580,136,106,"🚨","",car.toggle_siren,"ffccbf")
	btn(1116,580,136,106,"📣","",car.play_horn,yellow)
	weather_button()
	set_weather(weather)
	if not car.flight:
		pattern_button=btn(182,592,166,86,"",car.pattern_name(),cycle_siren,mint)
	if gm.profile.get("coop",false):
		_register_retract(btn(326,20,60,82,"🎶","",func():MusicManager.next_track();gm.haptic(15),mint),Vector2(0,-120))
	if mode==4 or mode==7 or mode==8:
		action_btn_mode=""
		_register_retract(btn(126,20,94,82,"🔁","",open_swap,yellow),Vector2(-150,-110))
		if gm.turn_taking:
			_register_retract(btn(910,20,122,82,"🔁",gm.next_turn_name(),open_turn_handoff.bind(true),yellow),Vector2(240,-60))
		update_unified_action_button(true)
		if mode==7:_apply_moon_lighting()
		else:set_weather(weather)
	elif mode==2:
		toybox.reset_vehicle_state()
		hospital_time=0.0
		action_btn_mode=""
		_register_retract(btn(126,20,94,82,"🔁","",open_swap,yellow),Vector2(-150,-110))
		_register_retract(btn(230,20,90,82,"✨","",toybox.reset_all_toys,cream),Vector2(-150,-110))
		if gm.turn_taking:
			_register_retract(btn(910,20,122,82,"🔁",gm.next_turn_name(),open_turn_handoff.bind(true),yellow),Vector2(240,-60))
		_register_retract(btn(1150,20,104,82,"🚓","",convoy,mint),Vector2(240,-60))
		if t in ["police_car","ambulance"]:
			for i in 8:spawn_person(i==0)
			say_town_job(4.4)
		update_unified_action_button(true)
		set_weather(weather)
func _register_retract(b:Button,offset:Vector2)->Button:
	retract_nodes.append([b,b.position,offset])
	return b
func _on_vehicle_horn():
	if stage=="gp_race":
		gp.on_player_horn()
		return
	if stage!="drive":return
	if mode==4:
		harbor_world.on_horn_honked(car.position)
		return
	if mode==7:
		moon_world.on_horn_honked(car.position)
		return
	if mode==8:
		dino_world.on_horn_honked(car.position)
		return
	zones.on_horn_honked(car.position)
	if mode==2:
		toybox.on_horn_honked()
var pattern_button
func cycle_siren():
	car.next_signal()
	var b=pattern_button
	b.hide()
	ui.remove_child(b)
	b.queue_free()
	pattern_button=btn(182,592,166,86,"",car.pattern_name(),cycle_siren,mint)
func get_heli_hq_target(v_type:String)->Vector3:
	if v_type=="police_helicopter":return JAIL
	if v_type=="medevac_helicopter":return HOSPITAL
	return Vector3(-11,0.14,-16.8)

func is_job_ready()->bool:
	if car.vehicle_type in ["police_car","ambulance"]:
		return nearby>=0 and jail_time<=0 and hospital_time<=0
	return active and car.position.distance_to(target)<5.5

func update_unified_action_button(force:bool=false):
	if stage!="drive" or (mode!=2 and mode!=4 and mode!=7 and mode!=8):return
	if mode==8:
		var dkey:String="dino:"+car.vehicle_type+":"+dino_world.mission_type
		if not force and dkey==action_btn_mode and is_instance_valid(event_button):
			return
		action_btn_mode=dkey
		if is_instance_valid(event_button):
			event_button.hide()
			event_button.queue_free()
		event_button=btn(411,573,458,110,"🦖","DINO ROAR!",on_unified_action,"22c55e")
		return
	if mode==7:
		var mkey:String="moon:"+car.vehicle_type+":"+moon_world.mission_type
		if not force and mkey==action_btn_mode and is_instance_valid(event_button):
			return
		action_btn_mode=mkey
		if is_instance_valid(event_button):
			event_button.hide()
			event_button.queue_free()
		event_button=btn(411,573,458,110,"🚀","MOON HOP!",on_unified_action,"c084fc")
		return
	if mode==4:
		var ready_b:bool=harbor_world.is_action_ready()
		var meta:Dictionary=harbor_world.get_action_meta()
		var bkey:String="boat:"+car.vehicle_type+":"+harbor_world.mission_type+":"+str(ready_b)+":"+str(harbor_world.tow_hooked)
		if not force and bkey==action_btn_mode and is_instance_valid(event_button):
			return
		action_btn_mode=bkey
		if is_instance_valid(event_button):
			event_button.hide()
			event_button.queue_free()
		event_button=btn(411,573,458,110,str(meta["icon"]),str(meta["label"]),on_unified_action,yellow if ready_b else str(meta["col"]))
		return
	var job=is_job_ready()
	var in_hq=stations.is_in_station()
	var key=("job:" if job else ("hq:"+str(stations.active_station_idx) if in_hq else "toy:"))+car.vehicle_type+":"+str(toybox.equip_active)+":"+str(not toybox.attached_prop.is_empty())+":"+str(toybox.stretcher_out)+":"+str(toybox.dump_loaded)+":"+str(toybox.heli_landed)
	if not force and key==action_btn_mode and is_instance_valid(event_button):
		event_button.visible=(jail_time<=0 and hospital_time<=0)
		return
	action_btn_mode=key
	if is_instance_valid(event_button):
		event_button.hide()
		event_button.queue_free()
	var icon=""
	var title=""
	var col=mint
	if job:
		icon=EVENTS[car.vehicle_type][1]
		title="Rescue!" if car.vehicle_type=="ambulance" else EVENTS[car.vehicle_type][2]
		col=yellow
	elif in_hq:
		var hq_lbl=stations.current_station_label()
		icon=hq_lbl[0]
		title=hq_lbl[1]
		col="ff785e"
	else:
		var lbl=toybox.equip_label(car.vehicle_type)
		icon=lbl[0]
		title=lbl[1]
		col=yellow if (toybox.equip_active or not toybox.attached_prop.is_empty()) else mint
	event_button=btn(411,573,458,110,icon,title,on_unified_action,col)
	event_button.visible=(jail_time<=0 and hospital_time<=0)

func on_unified_action():
	if mode==8:
		dino_world.trigger_dino_action()
		return
	if mode==7:
		moon_world.trigger_moon_action()
		return
	if mode==4:
		harbor_world.trigger_boat_action()
		update_unified_action_button(true)
		return
	if is_job_ready():
		do_event()
	elif stations.is_in_station():
		stations.trigger_station_alarm()
	else:
		toybox.trigger_equipment()
	update_unified_action_button(true)
func follow(dt=0.0):
	cam.rotation_degrees=Vector3(-50,0,0)
	cam.size=23 if car.flight else 18.8
	var anchor=car.get_global_transform_interpolated().origin if dt>0 else car.position
	if dt==0 or camera_focus.distance_to(anchor)>9:
		camera_focus=car.position
		cam_lead=Vector3.ZERO
		car.reset_physics_interpolation()
	else:
		cam_lead=cam_lead.lerp(car.velocity*0.05,1.0-exp(-dt*6.0))
		camera_focus=camera_focus.lerp(anchor+cam_lead,1.0-exp(-dt*11.0))
	cam.position=camera_focus+Vector3(0,23.835+car.terrain_y*0.65+(1.3 if car.flight else 0.0),20)
	var launch:float=smoothstep(0.0,1.0,moon_world.launch_view())
	if launch>0.0:
		cam.size=lerpf(cam.size,46.0,launch)
		cam.position=cam.position.lerp(Vector3(-40.0,52.0,-312.0),launch)
func open_swap():
	if stage!="drive" or jail_time>0 or hospital_time>0:return
	hud_retract=0.0
	steer_hold_t=0.0
	_update_hud_retract(1.0)
	stage="swap"
	car.enabled=false
	car.steering=false
	car.reset_sticks()
	car.velocity=Vector3.ZERO
	for b in ui.get_children():b.hide()
	swaps=[]
	grid(gm.get_dino_vehicles() if mode==8 else (gm.get_space_vehicles() if mode==7 else (gm.get_boat_vehicles() if mode==4 else (["custom_truck","safari_jeep","moon_rover","space_shuttle"]+gm.VEHICLE_CATALOG.keys()))),swap_to,132,546)
	swaps.append(btn(28,18,96,82,"❌","",swap_to.bind(car.vehicle_type)))
func swap_to(t):
	if t==car.vehicle_type:
		for b in swaps:b.hide();b.queue_free()
		for b in ui.get_children():
			if not swaps.has(b):b.show()
		car.enabled=true
		stage="drive"
		update_unified_action_button(true)
	else:
		start_drive(t)
		if mode==7:
			_apply_moon_lighting()
		car.play_horn()
	swaps.clear()
func _build_shop_garage_bay()->void:
	if is_instance_valid(shop_bay):
		shop_bay.queue_free()
	shop_crew.clear()
	shop_bay=Node3D.new()
	shop_bay.name="ShopGarageBay"
	shop_bay.position=Vector3(-10.65,0.0,0.0)
	add_child(shop_bay)
	# Checkered Paint Shop Floor Tiles (or Shimmering Turquoise Floating Drydock for Boats!)
	var is_boat_shop:bool=gm.is_boat(selected)
	if is_boat_shop:
		toys.part(shop_bay,Vector3(0.0,-0.14,0.0),Vector3(24.0,0.24,24.0),"19a7d8")
		toys.part(shop_bay,Vector3(0.0,0.02,-5.6),Vector3(18.0,0.42,2.8),"b07d4f")
	else:
		for gx in range(-4,5):
			for gz in range(-4,5):
				var fc:String="e2e8f0" if (gx+gz)%2==0 else "334155"
				toys.part(shop_bay,Vector3(float(gx)*2.2,-0.12,float(gz)*2.2),Vector3(2.18,0.24,2.18),fc)
	# Raised Circular Hydraulic Turntable Pedestal + Golden Ring Trim!
	shop_turntable=Node3D.new()
	shop_turntable.name="TurntablePedestal"
	shop_turntable.position=Vector3(0.0,0.42,0.0)
	shop_bay.add_child(shop_turntable)
	toys.part(shop_turntable,Vector3(0,0.0,0),Vector3(10.6,0.72,10.6),"475569",2)
	toys.part(shop_turntable,Vector3(0,0.34,0),Vector3(11.0,0.14,11.0),"ffcf44",2)
	for ri in 8:
		var ang:float=float(ri)*TAU/8.0
		toys.part(shop_turntable,Vector3(cos(ang)*4.6,0.38,sin(ang)*4.6),Vector3(0.45,0.10,0.45),"fff7db",2)
	# Bright Garage Bay Back Wall, Roll-Up Bay Header, Paint-Can Shelf & Red Tool Chest!
	toys.part(shop_bay,Vector3(0,4.8,-7.2),Vector3(18.0,9.6,0.55),"cbd5e1")
	toys.part(shop_bay,Vector3(0,1.2,-6.85),Vector3(17.8,2.2,0.12),"2375ee")
	toys.part(shop_bay,Vector3(0,2.35,-6.82),Vector3(17.8,0.26,0.14),"ffcf44")
	# Open Roll-Up Bay Door Slats Overhead
	for sl in 3:
		toys.part(shop_bay,Vector3(0,8.2-float(sl)*0.55,-6.65),Vector3(11.0,0.42,0.26),"f8fafc")
	# Colorful Paint Can Shelf on Back-Left Wall
	toys.part(shop_bay,Vector3(-5.8,3.2,-6.4),Vector3(4.6,0.22,0.95),"7a4829")
	var cans:=["ff3935","ff832a","ffd440","5cd65c","27b3ff","a65cef"]
	for ci in cans.size():
		toys.part(shop_bay,Vector3(-7.6+float(ci)*0.72,3.72,-6.35),Vector3(0.52,0.78,0.52),cans[ci],2)
	# Red Mechanic Tool Chest + Stacked Spare Tires on Back-Right
	toys.part(shop_bay,Vector3(5.6,1.35,-5.8),Vector3(2.8,2.6,1.45),"ef4444")
	for di in 4:
		toys.part(shop_bay,Vector3(5.6,0.52+float(di)*0.52,-5.05),Vector3(2.3,0.08,0.10),"e2e8f0")
	for ti in 3:
		toys.part(shop_bay,Vector3(-6.4,0.45+float(ti)*0.78,-4.2),Vector3(1.85,0.68,1.85),"203354",2)
	# 2 Cheering Rigged CC0 Garage Crew Characters beside the turntable!
	var crew_defs:=[["char_5.glb",Vector3(-6.2,0.0,1.8),0.55],["char_2.glb",Vector3(6.0,0.0,1.6),-0.55]]
	for cd in crew_defs:
		var placed:Dictionary=ModelKit.place_animated(shop_bay,str(cd[0]),cd[1],3.1,float(cd[2]))
		var ap:AnimationPlayer=placed.get("anim",null)
		if ap!=null:
			ModelKit.configure_loops(ap,["idle","emote-yes","jump"])
			var idle_c:String=ModelKit.pick_anim(ap,["idle","static"])
			var cheer_c:String=ModelKit.pick_anim(ap,["emote-yes","jump","idle"])
			if idle_c!="":
				ap.play(idle_c)
			shop_crew.append({"ap":ap,"idle":idle_c,"cheer":cheer_c,"cur":idle_c})

func _rebuild_builder_preview():
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
	preview=Node3D.new()
	preview.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(preview)
	preview.position=Vector3(-10.65,0.84,0)
	preview.rotation.y=turn
	preview.scale=Vector3.ONE*1.92
	toys.truck(preview,"custom_truck",gm.get_custom_truck())
	shop_bounce=1.0
	builder_test_t=1.4

func open_truck_builder(tab_i:int=-1):
	MusicManager.set_carnival_proximity(0.0,1.0)
	if tab_i>=0:
		builder_tab=clampi(tab_i,0,5)
	selected="custom_truck"
	clear()
	stage="builder"
	cam.size=20
	_build_shop_garage_bay()
	_rebuild_builder_preview()
	cam.position=Vector3(0,14.35,28)
	cam.rotation_degrees.x=-22
	# Left 3D Turntable Controls
	btn(26,20,86,78,"🏡","",open_title)
	btn(396,20,88,78,"🔊","",func():builder_test_t=2.4;shop_bounce=1.0;car.sound("20_trumpet_charge.wav");gm.haptic(26);toybox.spawn_confetti_3d(Vector3(-10.65,2.6,0)),yellow)
	btn(26,486,96,68,"⬅","",func():turntable_spin=false;turn=wrapf(turn-0.65,-PI,PI);if is_instance_valid(preview):preview.rotation.y=turn)
	btn(134,486,236,68,"✨","Surprise Me!",func():gm.randomize_custom_truck();car.sound("18_magic_sparkle.wav");gm.haptic(26);toybox.spawn_confetti_3d(Vector3(-10.65,2.6,0));open_truck_builder(builder_tab),"ff66b2")
	btn(382,486,102,68,"➡","",func():turntable_spin=false;turn=wrapf(turn+0.65,-PI,PI);if is_instance_valid(preview):preview.rotation.y=turn)
	btn(26,574,224,114,"🛞","Drive!",func():mode=2;stage="garage";pick("custom_truck"),mint)
	btn(262,574,224,114,"🏁","Race GP!",func():start_gp_cup("custom_truck"),yellow)
	# Right Mix-and-Match Panel: 3 Save Slots + 6 Category Tabs + Part Cards!
	var cur_slot:int=gm.get_custom_slot()
	for si in 3:
		var srec:Dictionary=gm.get_custom_truck(si)
		var slbl:String="#"+str(si+1)+" "+str(srec.get("name","Truck"))
		btn(524+si*246,18,234,62,"🛠" if si==cur_slot else "⭐",slbl,func():gm.select_custom_slot(si);gm.haptic(18);car.sound("08_boing_spring.wav");open_truck_builder(builder_tab),mint if si==cur_slot else cream)
	var cat_icons:Array=["🚒","🛞","🚀","🚧","🏁","🎨"]
	var cat_names:Array=["Body","Wheels","Roof","Front","Tail","Paint"]
	for ci in 6:
		btn(524+ci*123,90,115,66,cat_icons[ci],cat_names[ci],open_truck_builder.bind(ci),yellow if ci==builder_tab else cream)
	var cat:Dictionary=gm.custom_builder.load_catalog()
	var rec:Dictionary=gm.get_custom_truck()
	var cat_keys:Array=["chassis","wheels","roof","bumper","tail"]
	if builder_tab<5:
		var ck:String=cat_keys[builder_tab]
		var items_arr:Array=cat.get(ck,[])
		var active_id:String=str(rec.get(ck,""))
		for i in items_arr.size():
			var it:Dictionary=items_arr[i]
			var pid:String=str(it["id"])
			var bx:int=524+(i%3)*246
			var by:int=172+(i/3)*180
			var is_sel:bool=(pid==active_id)
			btn(bx,by,234,164,str(it.get("icon","⭐")),str(it.get("name",pid)),func():
				gm.set_custom_part(ck,pid)
				car.sound("18_magic_sparkle.wav" if ck=="roof" else "08_boing_spring.wav")
				gm.haptic(22)
				toybox.spawn_confetti_3d(Vector3(-10.65,2.4,0))
				open_truck_builder(builder_tab)
			,mint if is_sel else ["ffe2db","d4ecff","cffae7","fff2b9","efe6ff","e0f2fe"][i%6])
	else:
		# Primary Paint Swatches (10) + Accent Stripe Swatches (8)!
		var paints:Array=cat.get("paints",[])
		var cur_p:String=str(rec.get("paint","ff3b30"))
		for pi in paints.size():
			var pcol:String=str(paints[pi]["id"])
			var bx:int=524+(pi%5)*148
			var by:int=198+(pi/5)*76
			btn(bx,by,136,64,"⭐" if pcol==cur_p else "","",func():gm.set_custom_part("paint",pcol);car.sound("18_magic_sparkle.wav");gm.haptic(18);open_truck_builder(5),pcol)
		var accents:Array=cat.get("accents",[])
		var cur_a:String=str(rec.get("accent","ffd440"))
		for ai in accents.size():
			var acol:String=str(accents[ai]["id"])
			var bx:int=524+(ai%4)*185
			var by:int=384+(ai/4)*74
			btn(bx,by,172,62,"✨" if acol==cur_a else "","",func():gm.set_custom_part("accent",acol);car.sound("18_magic_sparkle.wav");gm.haptic(18);open_truck_builder(5),acol)

func _make_color_wheel():
	if wheel_texture!=null:return
	var img=Image.create(288,288,false,Image.FORMAT_RGBA8)
	for y in 288:
		for x in 288:
			var d=Vector2(x-143.5,y-143.5)/143.5
			var radius=d.length()
			if radius<=1:img.set_pixel(x,y,Color.from_hsv(fposmod(d.angle()/TAU,1),radius,1.0))
	wheel_texture=ImageTexture.create_from_image(img)

func shop():
	MusicManager.set_carnival_proximity(0.0,1.0)
	clear()
	stage="shop"
	cam.size=20
	paint_target=null
	paint_drag=0
	_build_shop_garage_bay()
	preview=Node3D.new()
	preview.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(preview)
	preview.position=Vector3(-10.65,1.6 if (selected.ends_with("helicopter") or selected=="space_shuttle") else 0.84,0)
	preview.rotation.y=turn
	preview.scale=Vector3.ONE*1.94
	toys.truck(preview,selected,draft)
	toys.decorate(preview,selected)
	cam.position=Vector3(0,14.35,28)
	cam.rotation_degrees.x=-22
	btn(26,20,95,84,"🏡","",leave_shop)
	btn(395,20,96,84,"📣","",test_shop_vehicle,yellow)
	for i in 4:
		btn(522+i*184,25,174,78,["🎨","📣","👑","✨"][i],["Paint","Horn","Top","Decal"][i],set_tab.bind(i),yellow if i==tab else cream)
	var item=gm.item(selected)
	if tab==0:
		_make_color_wheel()
		btn(35,424,96,68,"⬅","",rotate_preview.bind(-1))
		var gold_ready:bool=(zones.secrets_found>=4 or gm.profile.all)
		btn(141,424,248,68,"👑" if gold_ready else "🔒","Gold Paint!" if gold_ready else ("Gold %d/4"%zones.secrets_found),apply_gold_fill,yellow if gold_ready else "98aabc")
		btn(399,424,96,68,"➡","",rotate_preview.bind(1))
		for i in paint_colors.size():
			var color=paint_colors[i]
			btn(1002+i%3*80,177+i/3*73,68,61,"","",brush_color.bind(color),color)
		var tools:=[["🎨","Fill All",fill_all_vehicle,yellow],["🌈","Rainbow",apply_rainbow_fill,"ff99cc"],["🎁","Surprise!",surprise_paint,"ffd440"],["🔄","Undo",undo_paint,cream],["💾","Save",save_skin,mint],["⭐","Original",equip.bind(-1),cream]]
		for i in tools.size():btn(535+i*119,498,113,68,tools[i][0],tools[i][1],tools[i][2],tools[i][3])
		# 10 Fun Patterns row (Zebra, Leopard, Rainbow, Dots, Stars, Flames, Camo, Checkers, Tie-Dye, Hearts)
		var pat_icons=["🦓","🐆","🌈","🔵","⭐","🔥","🌿","🏁","🌀","❤"]
		var pat_cols=["fffaf0","f5b942","ff99cc","3ec1f3","acbdff","ff9659","a6df95","e2e8f0","c084fc","fff2f6"]
		for pi in toys.PATTERNS.size():
			var pn=toys.PATTERNS[pi]
			var px=535+(pi%5)*144
			var py=572+(pi/5)*66
			var p_lbl=pn.capitalize()
			btn(px,py,136,58,"",p_lbl,select_pattern.bind(pn),mint if brush_pattern==pn else pat_cols[pi])
		for i in item.looks.size():
			var look=item.looks[i]
			var swatch=look.get("body","e0eeff")
			var f_val=str(look.get("fill",""))
			if f_val!="" and not f_val.begins_with("pat:"):swatch=f_val
			elif look.has("parts") and not look.parts.is_empty():
				var first_v=str(look.parts.values()[0])
				if not first_v.begins_with("pat:"):swatch=first_v
			btn(28+i*78,505,72,62,"","★" if item.active==i else str(i+1),equip.bind(i),swatch)
	else:
		var data=gm.horns if tab==1 else (gm.toppers if tab==2 else gm.DECALS)
		for i in 10:
			var idx=i+page*10
			if idx>=data.size():break
			var entry=data[idx]
			var unlocked=gm.unlocked(entry)
			var active=item.horn if tab==1 else (item.topper if tab==2 else int(item.get("decal",0)))
			var b=btn(540+i%5*141,155+i/5*149,126,131,entry.icon,"",select_extra.bind(idx),mint if active==idx else (cream if unlocked else "98aabc"))
			if not unlocked:
				b.draw.connect(func():b.draw_string(ThemeDB.fallback_font,Vector2(0,122),"★ "+str(int(entry.stars)),HORIZONTAL_ALIGNMENT_CENTER,126,19,Color(ink)))
		btn(544,483,140,84,"⬅","",change_page.bind(-1))
		btn(1090,483,140,84,"➡","",change_page.bind(1))
		if tab==1:btn(706,483,362,84,"📣","Factory horn",select_extra.bind(-1))
	btn(35,587,270,88,"🏁","Drive!",drive_painted,yellow)
	btn(317,587,178,88,"⭐","Snap!",snap_photo,mint)
func leave_shop():
	cam.rotation_degrees.x=-50
	garage(3)
func drive_painted():
	if draft!=gm.skin(selected):gm.save_look(selected,draft)
	cam.rotation_degrees.x=-50
	mode=4 if gm.is_boat(selected) else 2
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
	var sz=gm.horns.size() if tab==1 else (gm.toppers.size() if tab==2 else gm.DECALS.size())
	page=posmod(page+d,maxi(1,ceili(sz/10.0)))
	shop()
func repaint(color):
	brush_color(color)
func rotate_preview(dir):
	turntable_spin=false
	turn+=dir*PI/2
	preview.rotation.y=turn
	paint_target=null
func test_shop_vehicle():
	shop_bounce=1.0
	car.configure_vehicle(selected)
	car.play_horn()
	gm.haptic(22)
func apply_gold_fill():
	if zones.secrets_found<4 and not gm.profile.all:
		car.sound("08_boing_spring.wav")
		gm.haptic(15)
		return
	brush_pattern="gold"
	fill_all_vehicle()
	shop()
func brush_color(color):
	brush_pattern=""
	brush=Color(color)
	hue=brush.h
	sat=brush.s
	brightness=brush.v
	if is_instance_valid(paint_target):paint_mesh(paint_target)
func select_pattern(pname:String):
	brush_pattern=pname
	gm.haptic(15)
	if is_instance_valid(paint_target):
		paint_mesh(paint_target)
	else:
		fill_all_vehicle()
	shop()
var paint_undo:Array=[]
func remember_paint():
	paint_undo.append(draft.duplicate(true))
	if paint_undo.size()>20:paint_undo.pop_front()
func undo_paint():
	if paint_undo.is_empty():
		car.sound("08_boing_spring.wav")
		return
	draft=paint_undo.pop_back()
	gm.haptic(15)
	shop()
const HAPPY_COLORS:=[["ff424b","ffd440","fffaf0"],["27b3ff","ffffff","ff832a"],["a65cef","6df3c8","ffd440"],["f66ec3","72e1ff","fffaf0"],["1fc7a3","ffd440","3e58ed"],["ff832a","283853","ffe894"],["9bdd43","ff66b2","ffffff"]]
# A new matching color set every tap, sometimes with a pattern
func surprise_paint():
	remember_paint()
	var set_c:Array=HAPPY_COLORS.pick_random().duplicate()
	set_c.shuffle()
	var accent:String="pat:"+str(toys.PATTERNS.pick_random()) if randf()<0.45 else set_c[2]
	draft["fill"]=set_c[0]
	draft["parts"]={}
	for mesh in toys.paint_parts(preview):
		if mesh.has_meta("no_bevel") or not mesh.has_meta("paint_id"):continue
		var id:=int(mesh.get_meta("paint_id"))
		if id%4==1:draft.parts[str(id)]=set_c[1]
		elif id%4==3:draft.parts[str(id)]=accent
	shop()
	shop_bounce=1.0
	gm.haptic(26)
	car.sound("18_magic_sparkle.wav")
	toybox.spawn_confetti_3d(Vector3(-10.65,2.6,0))
func fill_all_vehicle():
	remember_paint()
	var val=("pat:"+brush_pattern) if brush_pattern!="" else brush.to_html(false)
	draft["fill"]=val
	draft["parts"]={}
	for mesh in toys.paint_parts(preview):
		if mesh.has_meta("no_bevel"):continue
		toys.paint_piece(mesh,val)
	shop_bounce=1.0
	gm.haptic(22)
	car.sound("18_magic_sparkle.wav")
func apply_rainbow_fill():
	brush_pattern="rainbow"
	fill_all_vehicle()
	shop()
func paint_mesh(mesh):
	if mesh!=paint_target or paint_drag==0:remember_paint()
	paint_target=mesh
	if not draft.has("parts"):draft["parts"]={}
	var val=("pat:"+brush_pattern) if brush_pattern!="" else brush.to_html(false)
	draft.parts[str(mesh.get_meta("paint_id"))]=val
	toys.paint_piece(mesh,val)
	shop_bounce=0.75
	gm.haptic(12)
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
	brush_pattern=""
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
		elif Rect2(20,110,485,310).has_point(pos):
			turntable_spin=false
			paint_drag=3
		else:paint_drag=0
		if paint_drag:wheel_at(pos)
	elif e is InputEventMouseMotion and paint_drag:
		wheel_at(e.position)
func paint_wheel():
	box(22,117,461,47,ink,17)
	label("Tap any piece to paint it",22,149,461,27)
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
	var data=gm.horns if tab==1 else (gm.toppers if tab==2 else gm.DECALS)
	if idx>=0 and not gm.unlocked(data[idx]):return
	var key="horn" if tab==1 else ("topper" if tab==2 else "decal")
	item[key]=idx
	gm.save_profile()
	gm.haptic(18)
	shop()
	if tab==1:
		car.configure_vehicle(selected)
		car.play_horn()

const EVENTS={
	"fire_truck":["🔥","💧","Spray!"],
	"ambulance":["🩹","❤","Help!"],
	"mail_truck":["📦","📦","Deliver!"],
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
	"skycrane_helicopter":["📦","🏗","Air lift!"],
	"custom_truck":["🔥","💧","Spray!"],
	"safari_jeep":["🐶","❤","Rescue!"],
	"moon_rover":["📦","🚀","Beam up!"],
	"space_shuttle":["🧸","🚀","Beam up!"]
}
var town=Node3D.new()
var town_anims:Array=[]
# Townsfolk and animals only animate while the town is on screen
func _rest_town_anims():
	for ap in town_anims:
		if is_instance_valid(ap):ap.active=town.visible
	if town.visible:
		for rig in walker_rigs:
			if rig.anim_player!=null:rig.anim_player.active=rig.visible
var buddy
var train=AnimatableBody3D.new()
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
const HOSPITAL=Vector3(-11,0.14,17.2)
var hospital_time=0.0
var action_btn_mode=""
func setup_town():
	add_child(town)
	town.add_child(train)
	# Detailed Sculpted Steam Express Locomotive + 2 Windowed Passenger Coaches + Red Cupola Caboose!
	# Car 0: Steam Locomotive (x = -1.9..+1.8, moving toward -X)
	toys.part(train,Vector3(-1.85,0.48,0),Vector3(0.75,0.68,1.72),"e63946",3).rotation.z=PI*0.5 # Sloped Cowcatcher
	toys.part(train,Vector3(0.0,0.62,0),Vector3(3.65,0.48,1.92),ink) # Heavy chassis frame
	toys.part(train,Vector3(-0.45,1.35,0),Vector3(1.52,2.45,1.52),"1e293b",2).rotation.z=PI*0.5 # Cylindrical steam boiler
	for bi in 3:
		toys.part(train,Vector3(-1.25+float(bi)*0.72,1.35,0),Vector3(1.58,0.12,1.58),"ffd440",2).rotation.z=PI*0.5 # Brass boiler bands
	toys.part(train,Vector3(-1.72,1.42,0),Vector3(0.32,0.52,0.52),"fff59a",1) # Glowing brass headlamp
	toys.part(train,Vector3(-1.15,2.32,0),Vector3(0.62,1.05,0.62),ink,2) # Tall smokestack
	toys.part(train,Vector3(-1.15,2.82,0),Vector3(0.84,0.22,0.84),"ffd440",2) # Brass smokestack rim
	toys.part(train,Vector3(-1.15,3.25,0),Vector3(0.85,0.65,0.85),"f8fafc",1) # Fluffy steam puff
	toys.part(train,Vector3(-0.15,2.18,0),Vector3(0.45,0.42,0.45),"ffd440",1) # Brass steam bell
	toys.part(train,Vector3(1.18,1.62,0),Vector3(1.42,1.65,1.94),"e63946") # Engineer's red cab
	toys.part(train,Vector3(1.18,2.52,0),Vector3(1.62,0.18,2.14),"ffd440") # Cab roof overhang
	toys.part(train,Vector3(1.18,1.84,0),Vector3(0.95,0.58,2.02),"72e1ff") # Cab windows
	for wx in [-1.15,0.0,1.15]:
		toys.part(train,Vector3(wx,0.46,0),Vector3(0.92,2.14,0.92),"e63946",2).rotation.x=PI*0.5
		toys.part(train,Vector3(wx,0.46,0),Vector3(0.55,2.20,0.55),"ffd440",2).rotation.x=PI*0.5
	# Cars 1 & 2: Windowed Express Passenger Coaches + Car 3: Classic Red Cupola Caboose
	for i in range(1,4):
		var cx:float=4.2*float(i)
		var car_c:String=["21b3c7","3b82f6","e63946"][i-1]
		toys.part(train,Vector3(cx-2.1,0.58,0),Vector3(0.68,0.22,0.34),ink) # Steel coupling bar
		toys.part(train,Vector3(cx,1.08,0),Vector3(3.68,1.48,1.88),car_c)
		toys.part(train,Vector3(cx,1.88,0),Vector3(3.82,0.24,2.02),"fff7db") # Coach roof
		toys.part(train,Vector3(cx,0.88,0),Vector3(3.72,0.14,1.94),"ffd440") # Gold belt stripe
		for wi in 3:
			toys.part(train,Vector3(cx-1.05+float(wi)*1.05,1.38,0),Vector3(0.72,0.56,1.96),"72e1ff")
		if i==3:
			# Raised Red Caboose Lookout Cupola & Tail Lantern!
			toys.part(train,Vector3(cx,2.32,0),Vector3(1.65,0.72,1.52),"e63946")
			toys.part(train,Vector3(cx,2.72,0),Vector3(1.85,0.16,1.72),"ffd440")
			toys.part(train,Vector3(cx,2.34,0),Vector3(1.15,0.36,1.60),"72e1ff")
			toys.part(train,Vector3(cx+1.92,1.45,0),Vector3(0.24,0.32,0.32),"ff3935",1)
		for x in [-1.05,1.05]:
			toys.part(train,Vector3(cx+x,0.45,0),Vector3(0.86,2.10,0.86),ink,2).rotation.x=PI*0.5
			toys.part(train,Vector3(cx+x,0.45,0),Vector3(0.46,2.16,0.46),"99b7cc",2).rotation.x=PI*0.5
	for k in [-1,1]:
		toys.part(town,Vector3(0,0.05,31+k),Vector3(90,0.08,0.11),ink)
		var n=toys.part(town,wash+Vector3(k*2.65,2,0),Vector3(1.56,4,1.56),"12b6ed",2)
		rollers.append(n)
		for i in 5:toys.part(n,Vector3(0,-0.4+i*0.2,0),Vector3(1.04,0.08,1.04),cream,2)
		toys.part(n,Vector3(0.5,0,0),Vector3(0.16,1,0.19),mint)
	toys.part(town,wash+Vector3(0,4.1,0),Vector3(7.4,0.9,2),yellow)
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
	ball_node=toys.part(town,ball_pos,Vector3(2.2,2.2,2.2),"ff5983",1)
	toys.part(ball_node,Vector3(0,0,0),Vector3(1.04,0.35,1.04),yellow,1)
	cone_nodes.clear()
	for cp in [Vector3(-12,0.55,-22),Vector3(-10,0.55,-22),Vector3(-8,0.55,-22),Vector3(14,0.55,22),Vector3(16,0.55,22)]:
		var cn=toys.part(town,cp,Vector3(0.7,1.1,0.7),"ff7b25",2)
		cone_nodes.append([cn,cp,0.0])
func set_weather(i):
	weather=i
	light.light_energy=[0.54,0.30,0.42,0.05,0.50][i]
	var sun_cols=["fff2d6","c4d8eb","e8f3ff","6e88cc","ffc994"]
	light.light_color=Color(sun_cols[i])
	cam.environment.ambient_light_energy=[0.26,0.22,0.25,0.09,0.24][i]
	cam.environment.tonemap_exposure=[0.86,0.82,0.82,0.74,0.85][i]
	var amb_cols=["b8d5f0","7a9ab8","a8c2db","22356b","d9a07c"]
	var bg_cols=["66b3eb","4b6782","8baac7","070d1c","e08e6d"]
	var fog_cols=["a8d1f0","6b88a3","b8d0e6","0b1429","e6a47c"]
	cam.environment.ambient_light_color=Color(amb_cols[i])
	cam.environment.background_color=Color(bg_cols[i])
	cam.environment.fog_light_color=Color(fog_cols[i])
	cam.environment.fog_light_energy=[0.70,0.65,0.65,0.45,0.70][i]
	car.headlights.visible=(i==3)
	district.set_night(i==3)
	for rmat in static_road_mats:
		if rmat is StandardMaterial3D:
			rmat.roughness=0.26 if i==1 else 0.80
	# No weather on the Moon: keep its black sky whatever the forecast or weather button says.
	if moon_world.visible:_apply_moon_lighting()
var sky_button
func weather_button():
	if moon_world.visible:return # no weather on the Moon
	var glyph="🔁" if zones.auto_cycle else "🌞🌧❄🌙🌈"[weather]
	var col=yellow if zones.auto_cycle else ("ffdfef" if weather==4 else cream)
	sky_button=_register_retract(btn(1044,20,92,82,glyph,"",cycle_weather,col),Vector2(240,-60))
func cycle_weather():
	if zones.auto_cycle:
		zones.auto_cycle=false
		set_weather(0)
	elif weather==4:
		set_weather(0)
		zones.auto_cycle=true
	else:
		set_weather(weather+1)
	gm.haptic(15)
	if is_instance_valid(sky_button):
		sky_button.hide()
		sky_button.queue_free()
	weather_button()
func convoy():
	if is_instance_valid(buddy):
		buddy.queue_free()
		buddy=null
	else:
		buddy=CharacterBody3D.new()
		buddy.collision_layer=0
		buddy.collision_mask=1|8|16
		buddy.safe_margin=0.04
		town.add_child(buddy)
		toys.add_shadow(buddy,2.6,4.4,0.05)
		toys.truck(buddy,"fire_truck" if car.vehicle_type=="police_car" else "police_car")
		buddy.position=district.safe(car.position-car.transform.basis.z*5)
		buddy.reset_physics_interpolation()
		var obstacle=CollisionShape3D.new()
		var cyl=CylinderShape3D.new()
		cyl.radius=1.05
		cyl.height=1.8
		obstacle.shape=cyl
		obstacle.position.y=.9
		buddy.add_child(obstacle)
		buddy.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
		for i in [-1,1]:
			var lamp=OmniLight3D.new()
			lamp.light_color=Color("ff3030" if i<0 else "227aff")
			lamp.position=Vector3(i*0.4,2,0)
			lamp.omni_range=6
			buddy.add_child(lamp)
func clear_event():
	props.hide()
	hospital_time=0
	for p_item in people:
		if p_item.size()>3 and is_instance_valid(p_item[3]):
			p_item[3].queue_free()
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
	stations.clear_convoy()
func spawn_person(first=false):
	var pos=Vector3.ZERO
	for i in 60:
		pos=Vector3(randf_range(-37,37),0.14,randf_range(-34,34))
		if randi()%2:pos.x=[-18,4,18].pick_random()
		else:pos.z=[-18,4,18].pick_random()
		if pos.distance_to(car.position)>23 and pos.distance_to(JAIL)>7:break
	if first:pos=car.position+Vector3(4,0,-2)
	elif people.size()==1:pos=car.position+Vector3(-7,0,4)
	elif people.size()==2:pos=car.position+Vector3(9,0,4)
	pos=district.safe(pos,1.4)
	var face=faces[randi()%faces.length()]
	var w=Walker.new(pos,face,people.size(),true)
	var rig=Walker3D.new()
	walker_root.add_child(rig)
	rig.setup(toys,w,true)
	rig.position=Vector3(pos.x,0.0,pos.z)
	people.append([pos,face,w,rig])
var job_voice=QuestKit.new()
var job_wait:float=0.0
var jobs_said:Dictionary={}
# Tell non-readers what the job is, but only the first two times for each vehicle
func say_town_job(delay:float=0.2):
	var t:String=car.vehicle_type
	jobs_said[t]=int(jobs_said.get(t,0))+1
	if jobs_said[t]<=2:job_voice.announce(str(QuestKit.info("town",t)["say"]),delay)
func spawn_event():
	var t=car.vehicle_type
	for i in 20:
		target=Vector3(randf_range(-29,29),0.14,randf_range(-28,28))
		if t in ["fire_truck","fire_helicopter","helicopter"]:
			target=Vector3(10*randi_range(-3,3),0.14,40).rotated(Vector3.UP,PI/2*(randi()%4))
		if t=="sar_helicopter":target=Vector3(32,0.14,10)
		if t in ["bulldozer","tow_truck"]:target.x=[-22,0,22].pick_random()
		if target.distance_to(car.position)>14:break
	target=district.safe(target,2.6)
	active=true
	beacon.position=Vector3(target.x,target.y+zones.get_ground_height(target.x,target.z),target.z)
	beacon.show()
	say_town_job()
func do_event():
	if stage!="drive":return
	if car.vehicle_type in ["police_car","ambulance"]:
		if nearby<0 or nearby>=people.size():return
		var picked=people.pop_at(nearby)
		passengers.append(picked[1])
		if picked.size()>3 and is_instance_valid(picked[3]):
			picked[3].queue_free()
		nearby=-1
		if respawn<=0:respawn=2.5
		if car.vehicle_type=="police_car":
			VoiceManager.named("Nice pickup, {kid}! Follow the bars to the jail.")
			target=JAIL
		else:
			VoiceManager.named("Patient on board, {kid}! Follow the cross to the hospital.")
			target=HOSPITAL
		active=true
		beacon.position=Vector3(target.x,target.y+zones.get_ground_height(target.x,target.z),target.z)
		beacon.show()
	else:
		if not active:return
		active=false
		cooldown=10
		fx=1.65
		beacon.hide()
		reward()
func pop_sound(t):
	var kind="splash" if t.begins_with("fire") else ("clank" if t in ["crane","tow_truck","dump_truck","skycrane_helicopter"] else ("splash" if t=="custom_truck" else "pop"))
	if not burst_cache.has(kind):
		burst_cache[kind]=load("res://audio/"+kind+".wav")
	burst.stream=burst_cache[kind]
	burst.play()
func reward(line="Great work, {kid}!"):
	if line=="Great work, {kid}!":finish_minigame.call_deferred("town",car.vehicle_type)
	else:give_sticker("town",car.vehicle_type)
	pop_sound(car.vehicle_type)
	toybox.spawn_confetti_3d(car.position+Vector3(0,1.8,0))
	gm.total_stars+=1
	gm.save_profile()
	VoiceManager.named(line)
func build_walkers():
	town.add_child(walker_root)
	for i in 30:
		var axis=i%2
		var lane=[-26.2,-17.7,-4.3,4.3,17.7,26.2][(i/2)%6]
		var along=float((i*23)%52)-26
		if i<4:
			lane=[-4.3,4.3,-4.3,4.3][i]
			along=[-4.5,6.0,6.4,-7.0][i]
		var at=Vector3(lane,0,along) if axis else Vector3(along,0,lane)
		var w=Walker.new(district.safe(at,.68),faces[i%faces.length()],i)
		walkers.append(w)
		var rig=Walker3D.new()
		walker_root.add_child(rig)
		rig.setup(toys,w,false)
		rig.set_shown(false)
		walker_rigs.append(rig)
	for x in [-90,0,90]:
		for z in [-90,0,90]:
			if x==0 and z==0:continue
			for i in 6:
				var at=Vector3(x+[-9,4,12,-6,7,-15][i],0,z+[-5,5,-4,6,-6,4][i])
				var w=Walker.new(district.safe(at,.8),faces[(i+abs(x+z))%faces.length()],i)
				walkers.append(w)
				var rig=Walker3D.new()
				walker_root.add_child(rig)
				rig.setup(toys,w,false)
				rig.set_shown(false)
				walker_rigs.append(rig)
func walk_tick(dt):
	var hide_even:bool=(mode==2 and car.vehicle_type=="police_car")
	var is_amb:bool=(car.vehicle_type=="ambulance")
	for i in walkers.size():
		var w=walkers[i]
		var rig=walker_rigs[i]
		var d2:float=w.pos.distance_squared_to(car.position)
		if d2<625.0:
			w.tick(dt,clock,car,district)
			rig.set_shown(not (hide_even and i%2==0))
			if rig.visible:
				rig.sync_walker(w,dt,clock,false,car.position)
		else:
			rig.set_shown(false)
	for rider in people:
		var w=rider[2]
		var d2:float=w.pos.distance_squared_to(car.position)
		if d2<625.0:
			w.tick(dt,clock,car,district)
			rider[0]=w.pos
		if rider.size()>3 and is_instance_valid(rider[3]):
			rider[3].set_shown(d2<900.0)
			if rider[3].visible:
				rider[3].sync_walker(w,dt,clock,is_amb,car.position)
func paint_walkers():
	if car.bump>0:confetti(cam.unproject_position(car.position),1-car.bump/.34)
func draw_walker(a,w):
	var face=w.face
	var phase=w.phase
	var i=w.shirt
	var reaction=sin(PI*clampf(w.alert/1.3,0,1))
	ui.draw_set_transform(a,0,Vector2(1,.38))
	ui.draw_circle(Vector2.ZERO,21,Color("16354845"))
	ui.draw_set_transform(Vector2.ZERO)
	var shirt=Color(["fc7945","6a52c3","04a2ae","ffbd17","ef527e","2175dc"][i])
	var bounce=abs(sin(phase))*6*w.stride+reaction*9
	for k in [-1,1]:
		var leg=a+Vector2(8*k+4*w.stride*k*sin(phase),-3-9*maxf(0,k*sin(phase))*w.stride)
		ui.draw_line(a+Vector2(k*6,-24),leg,Color(ink),9,true)
		ui.draw_circle(leg,6,Color(cream))
		var hand=a+Vector2((19+reaction*8)*k,-31+sin(phase)*k*7*w.stride-bounce-(32*reaction if k==1 else 0))
		ui.draw_line(a+Vector2(k*9,-43-bounce),hand,shirt,9,true)
		ui.draw_circle(hand,5,Color("ffbb7c"))
	box(a.x-14,a.y-49-bounce,28,31,shirt.to_html(false),9)
	pic(face,a.x+clampf(w.speed.x*1.2,-5,5),a.y-63-bounce,49)
	if reaction>.08:
		var bubble=a+Vector2(30,-98-bounce)
		ui.draw_circle(bubble,22*reaction,Color(cream))
		pic("🚨",bubble.x,bubble.y,34*reaction)
func _physics_process(dt):
	if stage=="drive" or stage=="gp_race":_stuck_tick(dt)
	if stage!="drive":return
	if mode==4 or mode==7 or mode==8:return
	district.traffic_tick(dt,car)
	if car.flight or abs(car.position.z-31)>3.65 or car.position.x<train_x-4.7 or car.position.x>train_x+16:
		train_x-=dt*6
		if train_x< -65:
			train_x=53
			train.position=Vector3(train_x,0,31)
			train.reset_physics_interpolation()
		else:
			train.position=Vector3(train_x,0,31)
	crossings.tick(dt,train_x,clock,car)
	car.crossing_slow=crossings.is_caution_zone(car.position)
	if mode==2:
		stations.physics_tick(dt)
		if is_instance_valid(buddy):
			if trail.is_empty() or car.position.distance_to(trail.back())>1:trail.append(car.position)
			while trail.size()>1 and (buddy.position.distance_to(trail.front())<1.25 or trail.size()>40):trail.pop_front()
			var d=trail.front()-buddy.position
			d.y=0
			if car.position.distance_to(buddy.position)>5 and d.length()>0.1:
				buddy.velocity=d.normalized()*minf(14.0,d.length()*4.5)
				buddy.move_and_slide()
				buddy.position.y=0.0
				buddy.rotation.y=lerp_angle(buddy.rotation.y,atan2(d.x,d.z),minf(1.0,dt*10.0))
			else:
				buddy.velocity=Vector3.ZERO
var ball_delay=0.0
func drive_tick(dt):
	if mode==8:
		dino_world.tick(dt,clock)
		soundscape.tick(dt,car.position,8,train.position,0.0)
		toybox.tick_fx(dt)
		update_unified_action_button()
		return
	if mode==7:
		moon_world.tick(dt,clock)
		soundscape.tick(dt,car.position,7,train.position,0.0)
		toybox.tick_fx(dt)
		update_unified_action_button()
		return
	if mode==4:
		harbor_world.tick(dt,clock)
		soundscape.tick(dt,car.position,4,train.position,0.0)
		toybox.tick_fx(dt)
		update_unified_action_button()
		return
	ball_delay=maxf(0,ball_delay-dt)
	mud_splash_cd=maxf(0,mud_splash_cd-dt)
	wash_splash_cd=maxf(0,wash_splash_cd-dt)
	zones.tick(dt,clock)
	streetscape.tick(dt,clock)
	soundscape.tick(dt,car.position,mode,train.position,6.0)
	toybox.tick_fx(dt)
	walk_tick(dt)
	for roll in rollers:roll.rotation.y+=dt*5
	if is_instance_valid(ball_node):
		if ball_delay<=0 and not car.flight and car.position.distance_to(ball_pos)<2.8:
			ball_delay=.25
			var push=(ball_pos-car.position)
			push.y=0
			if push.length()<0.1:push=Vector3.RIGHT
			ball_vel=push.normalized()*maxf(12.0,car.velocity.length()*1.7)
			toybox.spawn_splash(ball_pos,"ffcf44",5)
			car.sound("08_boing_spring.wav")
			gm.haptic(20)
		ball_pos+=ball_vel*dt
		ball_vel=ball_vel.move_toward(Vector3.ZERO,dt*10.0)
		var ball_res=district.resolve_circle(ball_pos,ball_vel,1.1)
		ball_pos=ball_res[0]
		ball_vel=ball_res[1]
		ball_pos.x=clampf(ball_pos.x,-41.0,131.0)
		ball_pos.z=clampf(ball_pos.z,-41.0,131.0)
		ball_pos.y=1.1+absf(sin(clock*5.0))*minf(0.9,ball_vel.length()*0.08)
		ball_node.position=ball_pos
		ball_node.rotation.x+=ball_vel.z*dt*0.6
		ball_node.rotation.z-=ball_vel.x*dt*0.6
	for c in cone_nodes:
		var cn=c[0]
		if not is_instance_valid(cn):continue
		if c[2]>0:
			c[2]=maxf(0.0,c[2]-dt)
			if c[2]==0:
				cn.position=c[1]
				cn.rotation=Vector3.ZERO
		elif not car.flight and car.position.distance_to(cn.position)<2.1:
			c[2]=5.0
			cn.rotation.x=PI/2
			cn.position.y=0.32
			car.sound("05_duck_quack.wav")
			gm.haptic(15)
	if mode!=2:return
	toybox.tick(dt,clock)
	stations.tick(dt,clock)
	if is_instance_valid(buddy):
		var near_b:bool=car.position.distance_squared_to(buddy.position)<900.0
		for lamp in buddy.get_children():
			if lamp is OmniLight3D:
				lamp.light_energy=4.0
				lamp.visible=near_b and (sin(clock*11)*lamp.position.x>0)
	foam=maxf(0,foam-dt)
	if not car.flight:
		for pos in mud:
			if car.position.distance_to(pos)<2.7:
				dirty=true
				toybox.trigger_mud_tracks()
				if mud_splash_cd<=0.0:
					mud_splash_cd=0.65
					toybox.spawn_splash(car.position,"8d5b34",5)
		if car.position.distance_to(wash)<3:
			dirty=false
			foam=1.3
			if toybox.rainbow_timer<=0.0:toybox.trigger_rainbow_wash()
			if wash_splash_cd<=0.0:
				wash_splash_cd=0.65
				toybox.spawn_splash(car.position,"b2e6ff",7)
		for pos in ramps:
			if car.position.distance_to(pos)<2.3 and car.jumping<=0 and car.velocity.length()>3:
				car.jumping=1
				car.pulse_squash(-4.5)
				car.sound("08_boing_spring.wav")
	job_voice.tick_voice(dt)
	# Stopping beside a job for a moment does it too, so nobody has to find the button
	job_wait=job_wait+minf(dt,0.1) if (is_job_ready() and car.velocity.length()<1.5) else 0.0
	if job_wait>3.0:
		job_wait=0.0
		do_event()
	fx=maxf(0,fx-dt)
	props.refresh(car.vehicle_type,target,car.position,clock,fx,active)
	if car.vehicle_type in ["police_car","ambulance"]:
		if people.size()<8:
			respawn-=dt
			if respawn<=0:spawn_person();respawn=2.5
		nearby=-1
		var best=5.8
		for i in people.size():
			var d=people[i][0].distance_to(car.position)
			if d<best:nearby=i;best=d
		if jail_time>0:
			jail_time=maxf(0,jail_time-dt)
			if jail_time==0:
				passengers.clear()
				car.enabled=true
		elif hospital_time>0:
			hospital_time=maxf(0,hospital_time-dt)
			if hospital_time==0:
				passengers.clear()
				car.enabled=true
		elif active and car.vehicle_type=="police_car" and car.position.distance_to(JAIL)<5:
			active=false
			beacon.hide()
			gm.profile.jail+=passengers.size()
			jail_time=2.0
			car.enabled=false
			car.steering=false
			reward("Nice driving, {kid}! You made it to the jail.")
		elif active and car.vehicle_type=="ambulance" and car.position.distance_to(HOSPITAL)<5.5:
			active=false
			beacon.hide()
			gm.profile["healed"]=int(gm.profile.get("healed",0))+passengers.size()
			hospital_time=2.0
			car.enabled=false
			car.steering=false
			reward("You made it, {kid}! The doctors will take care of them.")
	else:
		if not active:
			cooldown-=dt
			if cooldown<=0:spawn_event()
	update_unified_action_button()
func _apply_moon_lighting():
	light.light_energy=0.62
	light.light_color=Color("e2f1ff")
	cam.environment.ambient_light_energy=0.32
	cam.environment.ambient_light_color=Color("64748b")
	cam.environment.background_color=Color("070c22")
	cam.environment.fog_light_color=Color("0c1538")
	cam.environment.fog_light_energy=0.35
	car.headlights.visible=true

# Arrow by the vehicle plus a picture bubble that sticks to the screen edge while the goal is far away
func paint_goal(goal_pos:Vector3,icon:String):
	var pt=cam.unproject_position(goal_pos)
	var d=(pt-Vector2(640,360)).normalized()
	var center=Vector2(640,360)+d*(132+sin(clock*5)*8)
	if pt.distance_to(Vector2(640,360))>136:
		for size in [44,34]:
			var points=PackedVector2Array()
			for v in [Vector2(1,0),Vector2(-0.7,-0.88),Vector2(-0.36,0),Vector2(-0.7,0.88)]:
				points.append(center+v.rotated(d.angle())*size)
			ui.draw_colored_polygon(points,Color(ink if size==44 else yellow))
	var edge=pt.clamp(Vector2(65,190),Vector2(1040 if hud_retract<0.5 else 1215,505))
	if edge!=pt:
		ui.draw_circle(edge,46,Color(yellow))
		pic(icon,edge.x,edge.y+sin(clock*4)*5,58)
# "How many" without reading or counting: one picture per item, bright once it's done
func paint_pips(about:Array):
	var count:int=about[2]
	if count<2:return
	var w:float=64.0*count+20.0
	box(640-w/2,92,w,64,"103255dd",20)
	for i in count:
		var at:=Vector2(640-w/2+42+i*64,124)
		ui.draw_circle(at,27,Color(mint if i<int(about[1]) else "3b5377"))
		ui.draw_texture_rect(art(about[0]),Rect2(at-Vector2(19,19),Vector2(38,38)),false,Color.WHITE if i<int(about[1]) else Color(1,1,1,0.38))
# A big finger that shows what to do
func paint_hand(at:Vector2,down:bool=true):
	if down:ui.draw_arc(at,30,0,TAU,28,Color("ffffffcc"),6,true)
	pic("👆",at.x+4,at.y+(44 if down else 58),96)
# Bouncing finger above a button, pointing down at it
func paint_press_here(x:float,button_top:float):
	ui.draw_set_transform(Vector2(x,button_top-58-absf(sin(clock*5.0))*18),PI)
	pic("👆",0,0,96)
	ui.draw_set_transform(Vector2.ZERO)
const DRIVE_HINT_WAIT:=4.0
var idle_t:float=0.0
func paint_drive_hint():
	# In the right place for the big button: point at it
	var press_now:bool=(mode==4 and harbor_world.is_action_ready()) or (mode==7 and moon_world.quest.near_poke()) or (mode==8 and dino_world.quest.near_poke()) or (mode==2 and is_job_ready())
	if press_now:
		if car.velocity.length()<4.0:paint_press_here(640,573)
		return
	if idle_t<DRIVE_HINT_WAIT or car.twin_stick:return
	var goal_pos=null
	if mode<2 or (mode==2 and active):goal_pos=target
	elif mode==4 and harbor_world.mission_active:goal_pos=harbor_world.mission_pos
	elif mode==7 and moon_world.mission_active:goal_pos=moon_world.mission_pos
	elif mode==8 and dino_world.mission_active:goal_pos=dino_world.mission_pos
	var d:=Vector2(1,-0.4).normalized()
	if goal_pos!=null:
		var to_goal:Vector2=cam.unproject_position(goal_pos)-Vector2(640,360)
		if to_goal.length()<60:return
		d=to_goal.normalized()
	var u:=fposmod(idle_t,2.2)/2.2
	paint_hand(Vector2(640,360)+d*lerpf(40,190,smoothstep(0.1,0.8,u)),u<0.88)
var stuck_t:float=0.0
var stuck_from:=Vector3.ZERO
# Pushing at a building and getting nowhere for a couple of seconds? Hop to the nearest clear spot.
func _stuck_tick(dt:float):
	var pushing:bool=car.enabled and not car.flight and car.hop_t<=0.0 and car.wish_dir.length()>0.45 and car.wall_contact_t>0.0 and (car.wall_layer&1)!=0 and not car.crossing_slow
	if not pushing or car.position.distance_to(stuck_from)>1.4:
		stuck_t=0.0
		stuck_from=car.position
		return
	stuck_t+=dt
	if stuck_t<2.2:return
	stuck_t=0.0
	var spot=_clear_spot_near(car.position,car.wish_dir.normalized())
	if spot!=null:
		car.hop_to(spot)
		car.sound("08_boing_spring.wav")
		toybox.spawn_splash(car.position,"ffcf44",6)
		gm.haptic(26)
func _clear_spot_near(from:Vector3,dir:Vector3):
	var space:=get_world_3d().direct_space_state
	var room:=PhysicsShapeQueryParameters3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=2.0
	shape.height=1.6
	room.shape=shape
	room.collision_mask=1|4|8|16
	room.exclude=[car.get_rid()]
	var best=null
	var best_score:=-INF
	for ring in range(3,10):
		for i in 20:
			var way:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/20)
			var p:=from+way*ring
			var score:=way.dot(dir)*3.0-ring*0.35
			if score<=best_score or car.clamp_to_world(p).distance_to(p)>0.01:continue
			room.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP)
			if not space.intersect_shape(room,1).is_empty():continue
			# Never hop across water, the railway or the edge of the world
			var line:=PhysicsRayQueryParameters3D.create(from+Vector3.UP,p+Vector3.UP,4|8|16)
			line.exclude=[car.get_rid()]
			if not space.intersect_ray(line).is_empty():continue
			if town.visible and signf(from.z-31.0)!=signf(p.z-31.0):continue
			best_score=score
			best=p
	return best

func paint_dino():
	var d_lbl:String=dino_world.mission_label if dino_world.mission_active else "Dinosaur Park Safari! Honk to Roar!"
	box(312,18,656,68,"143623dd",22)
	pic("🦖",352,52,44)
	label(d_lbl,382,62,494,24,yellow)
	if dino_world.mission_active:paint_pips(dino_world.mission_info())
	pic("⭐",896,52,32)
	label(str(dino_world.dino_rescues),914,62,48,25,mint)
	if dino_world.mission_active:
		paint_goal(dino_world.mission_pos,dino_world.mission_info()[0])
	if gm.profile.get("minimap",true):
		var mx=1086.0+hud_retract*220.0
		var my=114.0
		var ms=174.0
		if mx<1290.0:
			box(mx-4,my-4,ms+8,ms+28,"143623ee",18)
			ui.draw_rect(Rect2(mx,my,ms,ms),Color("2e7d32"))
			var to_dm=func(v):return Vector2(mx+clampf((v.x+376.0)/152.0,0.06,0.94)*ms,my+clampf((v.z+76.0)/152.0,0.06,0.94)*ms)
			for lm in dino_world.landmark_centers:
				ui.draw_circle(to_dm.call(lm["pos"]),10.0,Color("ff832a" if str(lm["name"])=="Mt. Rumble" else "ffd440"))
			if dino_world.mission_active:
				ui.draw_circle(to_dm.call(dino_world.mission_pos),6.5+sin(clock*8.0)*1.6,Color(yellow))
			ui.draw_circle(to_dm.call(car.position),6.5,Color.WHITE)
			ui.draw_circle(to_dm.call(car.position),4.5,Color("143623"))
			label("DINO PARK",mx,my+ms+17,ms,15,yellow)
	_draw_twin_sticks()

func paint_moon():
	var m_lbl:String=moon_world.mission_label if moon_world.mission_active else "Siren Moon Base! Low-Gravity Fun!"
	box(312,18,656,68,"103255dd",22)
	pic("🚀",352,52,44)
	label(m_lbl,382,62,494,24,yellow)
	if moon_world.mission_active:paint_pips(moon_world.mission_info())
	pic("⭐",896,52,32)
	label(str(moon_world.moon_rescues),914,62,48,25,mint)
	if moon_world.mission_active:
		paint_goal(moon_world.mission_pos,moon_world.mission_info()[0])
	if gm.profile.get("minimap",true):
		var mx=1086.0+hud_retract*220.0
		var my=114.0
		var ms=174.0
		if mx<1290.0:
			box(mx-4,my-4,ms+8,ms+28,"103255ee",18)
			ui.draw_rect(Rect2(mx,my,ms,ms),Color("1e293b"))
			var to_mm=func(v):return Vector2(mx+clampf((v.x+76.0)/152.0,0.06,0.94)*ms,my+clampf((v.z+376.0)/152.0,0.06,0.94)*ms)
			for lm in moon_world.landmark_centers:
				ui.draw_circle(to_mm.call(lm["pos"]),10.0,Color("c084fc"))
			if moon_world.mission_active:
				ui.draw_circle(to_mm.call(moon_world.mission_pos),6.5+sin(clock*8.0)*1.6,Color(yellow))
			ui.draw_circle(to_mm.call(car.position),6.5,Color.WHITE)
			ui.draw_circle(to_mm.call(car.position),4.5,Color("123557"))
			label("MOON BASE",mx,my+ms+17,ms,15,yellow)
	_draw_twin_sticks()

func paint_harbor():
	if weather in [1,2,4]:
		if weather==4:
			var rcols=["ff424b55","ff8c2455","ffd44055","5cd65c55","27b3ff55","a65cef55"]
			for ri in rcols.size():ui.draw_arc(Vector2(640,340),340-ri*16,PI*1.08,PI*1.92,48,Color(rcols[ri]),14.0,true)
		for i in 75:
			var a=Vector2(fposmod(i*143-clock*50,1280),fposmod(i*89+clock*(496 if weather==1 else (160 if weather==4 else 104)),720))
			if weather==1:ui.draw_line(a,a+Vector2(-3,18),Color("b2e6ffee"),3)
			elif weather==4:ui.draw_circle(a,4.5,Color(["fff59acc","72e1ffcc","ff9ebbcc"][i%3]))
			else:ui.draw_circle(a,4,Color.WHITE)
	# Cheerful Harbor Mission Banner Pill at top-center
	var h_lbl:String=harbor_world.mission_label if harbor_world.mission_active else "Siren Bay Boating! Sail & Explore!"
	box(322,18,636,68,"103255dd",22)
	pic("⛵",362,52,44)
	label(h_lbl,390,62,478,24,yellow)
	if harbor_world.mission_active:paint_pips(harbor_world.mission_info())
	pic("⭐",888,52,32)
	label(str(harbor_world.harbor_rescues),906,62,48,25,mint)
	if car.siren_active:
		ui.draw_circle(Vector2(94,552),12,Color("ff5353" if sin(clock*13)>0 else "3b80ff"))
	# Directional Arrow pointing to active Harbor Water Mini-Game!
	if harbor_world.mission_active:
		paint_goal(harbor_world.mission_pos,harbor_world.mission_info()[0])
	# Shimmering Blue Siren Bay Archipelago Minimap (top-right, retracts while steering!)
	if gm.profile.get("minimap",true):
		var mx=1086.0+hud_retract*220.0
		var my=114.0
		var ms=174.0
		if mx<1290.0:
			box(mx-4,my-4,ms+8,ms+28,"103255ee",18)
			ui.draw_rect(Rect2(mx,my,ms,ms),Color("199fd4"))
			var to_hm=func(v):return Vector2(mx+clampf((v.x-220.0)/160.0,0.05,0.95)*ms,my+clampf((v.z+80.0)/160.0,0.05,0.95)*ms)
			for isl in harbor_world.island_centers:
				var ip:Vector2=to_hm.call(isl["pos"])
				ui.draw_circle(ip,13.5,Color("f4d58d"))
				ui.draw_circle(ip,9.5,Color("58c964"))
			if harbor_world.mission_active:
				ui.draw_circle(to_hm.call(harbor_world.mission_pos),6.5+sin(clock*8.0)*1.6,Color(yellow))
			ui.draw_circle(to_hm.call(car.position),6.5,Color.WHITE)
			ui.draw_circle(to_hm.call(car.position),4.5,Color("123557"))
			label("SIREN BAY",mx,my+ms+17,ms,15,yellow)
func paint_free():
	if weather in [1,2,4]:
		if weather==4:
			var rcols=["ff424b55","ff8c2455","ffd44055","5cd65c55","27b3ff55","a65cef55"]
			for ri in rcols.size():
				ui.draw_arc(Vector2(640,340),340-ri*16,PI*1.08,PI*1.92,48,Color(rcols[ri]),14.0,true)
		for i in 85:
			var a=Vector2(fposmod(i*143-clock*50,1280),fposmod(i*89+clock*(496 if weather==1 else (160 if weather==4 else 104)),720))
			if weather==1:ui.draw_line(a,a+Vector2(-3,18),Color("b2e6ffee"),3)
			elif weather==4:ui.draw_circle(a,4.5,Color(["fff59acc","72e1ffcc","ff9ebbcc"][i%3]))
			else:ui.draw_circle(a,4,Color.WHITE)
	if dirty or foam>0:
		for i in 12:
			ui.draw_circle(Vector2(640+sin(i*37)*31,342+cos(i*5)*42)-(Vector2.UP*foam*35 if foam>0 else Vector2.ZERO),9,Color("defaffdd" if foam>0 else "834420de"))
	if car.jumping>0:confetti(Vector2(640,380),1-car.jumping)
	var pt=cam.unproject_position(wash+Vector3.UP*4)
	pic("🚿",pt.x,pt.y,64)
	if car.vehicle_type in ["police_car","ambulance"]:
		var is_amb=(car.vehicle_type=="ambulance")
		if not active and people.size()>0 and nearby<0:
			var nearest=people[0][0]
			for person in people:
				if person[0].distance_to(car.position)<nearest.distance_to(car.position):nearest=person[0]
			var delta_pos=cam.unproject_position(nearest)-Vector2(640,360)
			if delta_pos.length()>270:
				var tip=Vector2(640,360)+delta_pos.normalized()*200
				ui.draw_circle(tip,38,Color("7de055" if is_amb else yellow))
				pic("❤" if is_amb else "👥",tip.x,tip.y,54)
		if is_amb:
			label(("To hospital   •   %d aboard"%passengers.size()) if active else ("Rescue green face   •   Healed %d"%int(gm.profile.get("healed",0))),390,73,500,24)
		else:
			label(("To jail   •   %d aboard"%passengers.size()) if active else ("Pick up a star   •   Jail %d"%gm.profile.jail),390,73,500,25)
		if jail_time>0:
			box(358,169,564,302,ink)
			label("JAIL",358,221,564,36,yellow)
			for i in mini(passengers.size(),6):pic(passengers[i],440+i*79+maxf(0,jail_time-1)*470,345,84)
			for i in 11:box(386+i*49,242,14,202,"93b0c5",6)
		if hospital_time>0:
			box(358,169,564,302,"eaf8ff")
			label("HOSPITAL — ALL BETTER!",358,221,564,32,"e63946")
			var heal_p=clampf((2.0-hospital_time)/1.2,0.0,1.0)
			for i in mini(passengers.size(),6):
				var px=440+i*79
				if heal_p<0.5:ui.draw_circle(Vector2(px,345),42,Color("6be04caa"))
				pic(passengers[i],px,345,84)
				if heal_p>=0.4:pic("❤",px,295-heal_p*35,34)
	else:
		var cur_z=zones.get_zone_at(car.position)
		if active:
			var about:Dictionary=QuestKit.info("town",car.vehicle_type)
			pic(str(about["icon"]),424,62,46)
			label(str(about["label"]),452,72,420,25,yellow)
		else:label("%s  •  ★ %d  •  🏆 %d/4"%[cur_z.name,gm.total_stars,zones.secrets_found],390,74,500,22)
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
		var lift_sz=104.0 if t in ["crane","skycrane_helicopter","helicopter","sar_helicopter","tow_truck"] else (116*(1-p)+2)
		pic(icon,dest.x,dest.y,lift_sz)
		for j in 8:
			var f=clampf(p*2-j*0.09,0,1)
			var b=Vector2(640,307).lerp(dest,f)+Vector2((j-4)*9,-sin(f*PI)*86)
			if f>0 and f<1:pic(EVENTS[t][1],b.x,b.y,38)
		confetti(a,p)
	if gm.profile.get("minimap",true):
		var mx=1086.0+hud_retract*220.0
		var my=114.0
		var ms=174.0
		if mx<1290.0:
			box(mx-4,my-4,ms+8,ms+28,"103255ee",18)
			var cell=ms/2.0
			for zi in zones.ZONES.size():
				var z=zones.ZONES[zi]
				var cx=mx+(zi%2)*cell
				var cy=my+(zi/2)*cell
				ui.draw_rect(Rect2(cx+2,cy+2,cell-4,cell-4),Color(z.map_col))
				pic(z.icon,cx+cell*0.5,cy+cell*0.5,32)
			var to_mm=func(v):return Vector2(mx+clampf((v.x+45.0)/180.0,0.04,0.96)*ms,my+clampf((v.z+45.0)/180.0,0.04,0.96)*ms)
			ui.draw_circle(to_mm.call(wash),4.5,Color("38bbec"))
			ui.draw_circle(to_mm.call(JAIL),4.5,Color("ff832a"))
			ui.draw_circle(to_mm.call(HOSPITAL),4.5,Color("ff424b"))
			var cur_ev:Dictionary=zones.get_active_event()
			if not cur_ev.is_empty():
				ui.draw_circle(to_mm.call(cur_ev.pos),6.5+sin(clock*7.0)*1.8,Color("ff66b2"))
			if active:ui.draw_circle(to_mm.call(target),6+sin(clock*8)*1.5,Color(yellow))
			ui.draw_circle(to_mm.call(car.position),6.5,Color.WHITE)
			ui.draw_circle(to_mm.call(car.position),4.5,Color("123557"))
			label("4 DISTRICTS",mx,my+ms+17,ms,15,yellow)
func confetti(at,p):
	for i in 20:
		var a=at+Vector2.RIGHT.rotated(i*2.39)*(30+130*p)+Vector2.DOWN*(p*p*110)
		ui.draw_circle(a,7*(1-p),Color(paint_colors[i%12]))
func arrive():
	var saved_w=weather
	wave_green=true
	clear()
	stage="action"
	progress=0.0
	step=0
	action_time=0
	last_touch_t=0.0
	flash=0
	step_pulse=0.0
	action_pops.clear()
	crowd=[]
	for i in randi_range(3,5):
		crowd.append([Vector2.RIGHT.rotated(randf()*TAU),randf_range(120,260),randf_range(0.15,0.7),faces[randi()%faces.length()]])
	total=4 if s.vehicle_type in ["tow_truck","fire_truck"] else (2 if s.vehicle_type in ["crane","skycrane_helicopter"] else 3)
	hits=[]
	# Keep the live 3D town, painted hero vehicle & 3D JobProps visible in a close-up Rescue Showcase!
	set_weather(saved_w)
	town.show()
	car.show()
	var ty:float=zones.get_ground_height(target.x,target.z)
	var stage_center:=Vector3(target.x,ty,target.z)
	action_yaw=_pick_action_yaw(stage_center)
	var stage_basis:=Basis(Vector3.UP,action_yaw)
	car.position=Vector3(target.x,0.0,target.z)+stage_basis*Vector3(-3.4*action_side,0,0)
	car.rotation.y=PI*0.5*action_side+action_yaw
	car.terrain_y=ty
	car.model.position.y=ty+(3.2 if car.flight else 0.0)
	car.model.rotation=Vector3.ZERO
	car.model.scale=Vector3.ONE
	if is_instance_valid(car.ground_shadow):
		car.ground_shadow.position.y=ty+0.055
	beacon.hide()
	cam.size=12.6
	cam.rotation=Vector3(deg_to_rad(action_tilt),action_yaw,0)
	cam.position=stage_center+stage_basis*_action_eye()
	props.refresh_mission(s.vehicle_type,stage_center,car.position+Vector3(0,ty,0),clock,0.0)
	prepare_task()
	action_ui()
var action_yaw:float=0.0
var action_side:float=1.0      # 1 parks the vehicle on the left of the scene, -1 on the right
var action_tilt:float=-26.0
func _action_eye(side:float=action_side,tilt:float=action_tilt)->Vector3:
	return Vector3(-1.1*side,6.4,11.6) if tilt>-30.0 else Vector3(-1.1*side,11.6,8.6)
# Turn the rescue close-up to a side where no building hides the scene or overlaps the parked vehicle.
func _pick_action_yaw(center:Vector3)->float:
	var space:=get_world_3d().direct_space_state
	var best:=0.0
	var best_score:=-INF
	for tilt in [-26.0,-52.0]:
		for side in [1.0,-1.0]:
			for deg in range(-180,180,30):
				var yaw:=deg_to_rad(deg)
				var turned:=Basis(Vector3.UP,yaw)
				var parked:=center+turned*Vector3(-3.4*side,0,0)
				var eye:=center+turned*_action_eye(side,tilt)
				var score:float=-absf(deg)*0.004-(0.0 if side>0 else 0.1)-(0.0 if tilt>-30 else 1.0)
				if district.valid(parked,1.5):score+=4.0
				elif district.valid(parked,0.9):score+=2.5
				for spot in [center,parked,parked+turned*Vector3(-1.6*side,0,0),center+turned*Vector3(1.5*side,0,0)]:
					# The camera sways gently, so the view has to stay clear at both ends
					var clear_view:=true
					for sway in [-0.6,0.6]:
						var ray:=PhysicsRayQueryParameters3D.create(eye+turned*Vector3(sway,0,0),spot+Vector3.UP*1.0,1)
						clear_view=clear_view and space.intersect_ray(ray).is_empty()
					if clear_view:score+=5.0 if spot in [center,parked] else 1.5
				if score>best_score:
					best_score=score
					best=yaw
					action_side=side
					action_tilt=tilt
	return best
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
		prompt=instruction
	VoiceManager.speak(prompt.to_lower())
func toggle_action():
	gm.profile.hold=not gm.profile.hold
	gm.save_profile()
	carried=-1
	grabbed=false
	step=mini(total-1,floori(progress*total))
	mem_pick=-1
	if task=="memory_peek":
		if step==1 and hits.size()<2:
			hits=[0,mem_icons.find(mem_icons[0],1)]
	elif hits.size()!=step:
		hits=[]
		for i in step:hits.append(i)
	action_ui()
func start_action():
	holding=true
func stop_action():
	holding=false
var task=""
var path_points=[]
var tokens=[]
var docks=[]
var carried=-1
var cursor=Vector2.ZERO
var pattern=[]
var instruction=""
var pointer=Vector2.ZERO
var grabbed=false
var crank_angle=0.0
var crank_accum=0.0
var mem_icons=[]
var mem_pick=-1
var scrub_dist=0.0
var wave_green=true
var wave_timer=0.0
const SIGNS=["🚨","⭐","💧"]

func prepare_task():
	var id=int(s.id)
	var t=s.vehicle_type
	# 21 distinct, kid-friendly no-lose minigames mapped across all 75 missions!
	if id in [5,6,7,10,53]:task="pop_bubbles"
	elif id in [8,24,52]:task="scrub"
	elif id in [26,32,40,58,73]:task="pump"
	elif id in [9,11,13,18,56]:task="count_tap"
	elif id in [3,19,55,70,72,75]:task="catch_drop"
	elif id in [35,37,50,60]:task="spin_crank"
	elif id in [12,17,20,30]:task="traffic_wave"
	elif id in [14,16,29,42,54]:task="memory_peek"
	elif t=="fire_truck":task="ladder" if id in [1,2] else "hose"
	elif t=="police_car":task="pattern" if id%2 else "escort"
	elif t=="ambulance":task="match" if id%2 else "bandage"
	elif t=="mail_truck":task="count_tap"
	elif t=="tow_truck":task="winch"
	elif t=="bulldozer":task="push"
	elif t=="excavator":task="dig"
	elif t=="dump_truck":task="pour"
	elif t=="fire_helicopter" or id==71:task="hose"
	elif t=="police_helicopter":task="search"
	elif t=="medevac_helicopter":task="match" if id%2 else "bandage"
	elif t in ["sar_helicopter","helicopter"]:task="basket"
	else:task="lift"

	instruction={
	"ladder":"Drag the ladder along the dotted line.",
	"hose":"Sweep the water over every splash target.",
	"pattern":"Copy the pictures from left to right.",
	"escort":"Guide the parade along the winding road.",
	"match":"Drag each supply to its matching picture.",
	"bandage":"Drag the bandages onto the sore spots.",
	"winch":"Pull the hook to the car and tow it back.",
	"push":"Push the rocks into the yellow bin.",
	"dig":"Scoop down, then lift the bucket up.",
	"pour":"Slide up to tip the load, then slide down.",
	"search":"Drag the spotlight to find the hidden stars.",
	"lift":"Lift the hook up, across and down.",
	"basket":"Lower the basket and pull it back up.",
	"pop_bubbles":"Tap the floating bubbles to pop them!",
	"scrub":"Rub back and forth to make it sparkle!",
	"pump":"Tap the big glowing button to power up!",
	"count_tap":"Tap the glowing circles in order: 1, 2, 3, 4!",
	"catch_drop":"Tap the falling treats to catch them!",
	"spin_crank":"Spin the big wheel around and around!",
	"traffic_wave":"Tap the green light to wave everyone across!",
	"memory_peek":"Tap two matching pictures!"
	}[task]

	grabbed=false
	carried=-1
	tokens=[]
	docks=[]
	path_points=[]
	pattern=[]
	mem_icons=[]
	mem_pick=-1
	crank_angle=0.0
	crank_accum=0.0
	scrub_dist=0.0
	wave_green=true
	wave_timer=0.0

	var anchors=[]
	match task:
		"pattern":
			for i in 4:pattern.append((id+i+(1 if i==2 else 0))%3)
			total=pattern.size()
		"bandage","match","push":
			for j in 3:
				tokens.append(Vector2(301+j*206,607))
				docks.append(Vector2(1004,336) if task=="push" else Vector2(579+185*((j+id)%3),266+98*((j+id)%2)))
			total=3
		"hose","search":
			for j in 5:path_points.append(Vector2(502+j*138,265+128*((j+id)%2)))
			total=5
		"pop_bubbles":
			for j in 6:
				path_points.append(Vector2(280+j*148,250+90*sin(j*1.7+id)))
			total=6
		"scrub":
			total=5
		"pump":
			total=6
		"count_tap":
			var spots=[Vector2(300,250),Vector2(540,390),Vector2(780,245),Vector2(990,385)]
			for j in 4:path_points.append(spots[(j+id)%4])
			total=4
		"catch_drop":
			for j in 5:
				path_points.append(Vector2(270+j*185,170+fposmod(j*73+id*31,210)))
			total=5
		"spin_crank":
			total=3
		"traffic_wave":
			total=4
		"memory_peek":
			var pool=[s.pic,"⭐","🎈","🚒","🐶","🐱"]
			var a=pool[0]
			var b=pool[1+(id%5)]
			if b==a:b="⭐"
			mem_icons=[a,b,a,b]
			for j in 4:
				var k=(j+id)%4
				var tmp=mem_icons[j];mem_icons[j]=mem_icons[k];mem_icons[k]=tmp
				path_points.append(Vector2(370+j*180,335))
			total=2
		"ladder":anchors=[Vector2(420,394),Vector2(870,213)]
		"winch":anchors=[Vector2(425,296),Vector2(905,362),Vector2(464,434)]
		"basket":anchors=[Vector2(570,215),Vector2(835,423),Vector2(1030,217)]
		"pour":anchors=[Vector2(525,429),Vector2(592,213),Vector2(822,250),Vector2(945,440)]
		"dig":anchors=[Vector2(458,216),Vector2(582,401),Vector2(800,431),Vector2(965,212)]
		"escort":anchors=[Vector2(260,354),Vector2(463,213),Vector2(730,411),Vector2(1005,275)]
		_:anchors=[Vector2(510,423),Vector2(510,217),Vector2(962,217),Vector2(962,411)]
	if not anchors.is_empty():
		for i in range(1,anchors.size()):
			var count=ceili(anchors[i-1].distance_to(anchors[i])/32)
			for j in count:path_points.append(anchors[i-1].lerp(anchors[i],float(j)/count))
		path_points.append(anchors.back())
		total=path_points.size()

func task_input(e):
	last_touch_t=action_time
	if e is InputEventMouseButton and e.button_index==1:
		cursor=e.position
		if not e.pressed:
			dragging=false
			grabbed=false
			if carried>=0:drop_token()
			carried=-1
			return
		if cursor.y<120:return
		dragging=true
		pointer=cursor
		if task=="pattern":
			if cursor.distance_to(Vector2(436+204*pattern[step],610))<94:advance(step)
		elif task=="pop_bubbles":
			for k in total:
				if not k in hits:
					var bp=path_points[k]+Vector2(sin(clock*2.2+k)*26,cos(clock*2.6+k)*22)
					if cursor.distance_to(bp)<90:
						advance(k)
						return
		elif task=="count_tap":
			if step<total and cursor.distance_to(path_points[step])<96:
				advance(step)
		elif task=="catch_drop":
			for k in total:
				if not k in hits:
					var y_off=fposmod(path_points[k].y+action_time*68.0-165.0,310.0)+165.0
					if cursor.distance_to(Vector2(path_points[k].x,y_off))<92:
						advance(k)
						return
		elif task=="pump":
			if cursor.distance_to(Vector2(640,360))<135 or cursor.distance_to(Vector2(640,595))<115:
				advance(step)
		elif task=="traffic_wave":
			if cursor.distance_to(Vector2(640,435))<85 and wave_green:
				advance(step)
		elif task=="spin_crank":
			grabbed=true
			var center=Vector2(640,340)
			if cursor.distance_to(center)<155:
				crank_angle=(cursor-center).angle()
				# Tapping the wheel also gives a friendly quarter-turn nudge for little fingers!
				crank_accum+=1.6
				if crank_accum>=TAU:
					crank_accum-=TAU
					advance(step)
		elif task=="scrub":
			grabbed=true
		elif task=="memory_peek":
			for k in 4:
				if not k in hits and cursor.distance_to(path_points[k])<88:
					if mem_pick==-1 or mem_pick==k:
						mem_pick=k
						gm.haptic(12)
					elif mem_icons[mem_pick]==mem_icons[k]:
						hits.append(mem_pick)
						hits.append(k)
						mem_pick=-1
						advance(100+step)
					else:
						mem_pick=k
						gm.haptic(10)
					return
		elif not tokens.is_empty():
			for i in total:
				if not i in hits and cursor.distance_to(tokens[i])<102:
					carried=i
					break
		elif task in ["hose","search"]:grabbed=true
		else:grabbed=cursor.distance_to(path_points[step])<135
	elif e is InputEventMouseMotion and dragging:
		cursor=e.position
		if carried>=0:
			drop_token()
			return
		if task=="scrub" and grabbed:
			if cursor.distance_to(Vector2(640,330))<240:
				scrub_dist+=pointer.distance_to(cursor)
				if scrub_dist>=160.0:
					scrub_dist=0.0
					advance(step)
			pointer=cursor
			return
		if task=="spin_crank" and grabbed:
			var center=Vector2(640,340)
			var ang=(cursor-center).angle()
			var diff=absf(angle_difference(crank_angle,ang))
			crank_angle=ang
			crank_accum+=diff
			if crank_accum>=TAU:
				crank_accum-=TAU
				advance(step)
			pointer=cursor
			return
		if not grabbed:return
		var count=maxi(1,ceili(pointer.distance_to(cursor)/18))
		for j in count:
			var q=pointer.lerp(cursor,float(j+1)/count)
			if task in ["hose","search"]:
				for k in total:
					if not k in hits and q.distance_to(path_points[k])<98:
						advance(k)
						break
			elif path_points.size()>step:
				if q.distance_to(path_points[step])<82:
					advance(step)
			if stage!="action":return
		pointer=cursor

func drop_token():
	if carried>=0 and cursor.distance_to(docks[carried])<112:
		var k=carried
		carried=-1
		advance(k)

func advance(index):
	if not index in hits:hits.append(index)
	step+=1
	flash=.31
	step_pulse=1.0
	gm.haptic(20)
	car.pulse_squash(-3.4)
	var ty:float=zones.get_ground_height(target.x,target.z)
	var fx_pos:=Vector3(target.x,ty+0.8,target.z)
	if s.vehicle_type in ["fire_truck","fire_helicopter"]:
		toybox.spawn_splash(fx_pos,"55d6ff",6)
	elif s.vehicle_type in ["bulldozer","excavator","dump_truck"]:
		toybox.spawn_splash(fx_pos,"d9a16c",6)
	else:
		toybox.spawn_confetti_3d(fx_pos+Vector3(0,0.8,0))
	var pop_pt:Vector2=cursor if cursor.length()>10.0 else Vector2(640,340)
	action_pops.append([pop_pt,EVENTS[s.vehicle_type][1],0.75])
	if total<10 or step%7==0:pop_sound(s.vehicle_type)
	progress=maxf(progress,float(step)/total)
	if step>=total:win()

var last_touch_t:float=0.0
# Shows the next move with a moving hand once a child has paused for a few seconds
func paint_task_hint():
	if dragging or action_time-last_touch_t<3.0:return
	var u:=fposmod(action_time,1.8)/1.8
	var tap:=fposmod(action_time,0.9)<0.55
	var next:=0
	while next<total and next in hits:next+=1
	match task:
		"pattern":paint_hand(Vector2(436+204*pattern[mini(step,pattern.size()-1)],610),tap)
		"pop_bubbles":
			if next<path_points.size():paint_hand(path_points[next]+Vector2(sin(clock*2.2+next)*26,cos(clock*2.6+next)*22),tap)
		"catch_drop":
			if next<path_points.size():paint_hand(Vector2(path_points[next].x,fposmod(path_points[next].y+action_time*68.0-165.0,310.0)+165.0),tap)
		"count_tap":
			if step<path_points.size():paint_hand(path_points[step],tap)
		"pump":paint_hand(Vector2(640,360),tap)
		"traffic_wave":
			if wave_green:paint_hand(Vector2(640,435),tap)
		"memory_peek":
			for k in 4:
				if not k in hits and k!=mem_pick and (mem_pick<0 or mem_icons[k]==mem_icons[mem_pick]):
					paint_hand(path_points[k],tap)
					break
		"spin_crank":paint_hand(Vector2(640,340)+Vector2.RIGHT.rotated(u*TAU)*88)
		"scrub":paint_hand(Vector2(640+sin(action_time*5.0)*120,335))
		"hose","search":
			var left:Array=[]
			for k in total:
				if not k in hits:left.append(path_points[k])
			if left.size()==1:paint_hand(left[0]+Vector2(sin(action_time*5.0)*50,0))
			elif left.size()>1:paint_hand(left[0].lerp(left[1],smoothstep(0.1,0.9,u)))
		_:
			if not tokens.is_empty():
				if next<tokens.size():paint_hand(tokens[next].lerp(docks[next],smoothstep(0.15,0.85,u)),u<0.9)
			elif step<path_points.size():
				var ahead:int=mini(path_points.size()-1,step+int(smoothstep(0.1,0.9,u)*16.0))
				paint_hand(path_points[ahead])

func disc(a,r,glyph,c):
	ui.draw_circle(a+Vector2(0,5),r+4,Color("14325799"))
	ui.draw_circle(a,r+3,Color(ink))
	ui.draw_circle(a,r,Color(c))
	pic(glyph,a.x,a.y,r*1.3)

func task_draw():
	var pulse=sin(clock*4)*4
	if task=="pattern":
		for i in total:
			disc(Vector2(430+140*i,219),52+(pulse if step==i else 0),SIGNS[pattern[i]],mint if i<step else (yellow if i==step else cream))
		for i in 3:disc(Vector2(436+204*i,610),62,SIGNS[i],cream)
	elif task=="pop_bubbles":
		for k in total:
			var bp=path_points[k]+Vector2(sin(clock*2.2+k)*26,cos(clock*2.6+k)*22)
			if k in hits:pic("✨",bp.x,bp.y,54)
			else:disc(bp,56+pulse,["💧","🎈","⭐"][k%3],["d2efff","ffe2db","fff2b9"][k%3])
		label("Pop all the floating bubbles!",0,607,1280,31)
	elif task=="scrub":
		var center=Vector2(640,335)
		ui.draw_circle(center,138,Color("d2efff" if step>2 else "e6c39c"))
		pic(s.pic,center.x,center.y,130)
		for j in maxi(0,total-step):
			var sp=center+Vector2(cos(j*1.3)*74,sin(j*1.7)*54)
			ui.draw_circle(sp,30,Color("8d5b34cc"))
		if grabbed:
			disc(cursor,42,"✨",mint)
		label("Rub back and forth with your finger!",0,607,1280,31)
	elif task=="pump":
		var r=92.0+step*7.0+pulse
		ui.draw_circle(Vector2(640,350),r+18,Color("ffcf4466"))
		disc(Vector2(640,350),r,EVENTS[s.vehicle_type][1],mint if flash>0 else yellow)
		for i in total:
			ui.draw_circle(Vector2(460+i*72,585),20,Color(mint if i<step else "3b5377"))
		label("Tap the big button! (%d / %d)"%[step,total],0,645,1280,29)
	elif task=="count_tap":
		for k in total:
			var p=path_points[k]
			var is_next=(k==step)
			if k in hits:
				disc(p,54,"⭐",mint)
			else:
				var rad=60+(pulse*1.4 if is_next else 0)
				ui.draw_circle(p+Vector2(0,5),rad+4,Color("14325799"))
				ui.draw_circle(p,rad+3,Color(ink))
				ui.draw_circle(p,rad,Color(yellow if is_next else cream))
				label(str(k+1),p.x-50,p.y+22,100,56,ink)
		label("Tap 1, 2, 3, 4!",0,607,1280,31)
	elif task=="catch_drop":
		for k in total:
			var y_off=fposmod(path_points[k].y+action_time*68.0-165.0,310.0)+165.0
			var p=Vector2(path_points[k].x,y_off)
			if k in hits:pic("⭐",path_points[k].x,455,48)
			else:disc(p,54+pulse,s.pic,yellow)
		label("Tap the falling treats to catch them!",0,607,1280,31)
	elif task=="spin_crank":
		var c=Vector2(640,340)
		ui.draw_circle(c,128,Color(ink))
		ui.draw_circle(c,114,Color(cream))
		ui.draw_arc(c,102,0,TAU*progress,36,Color(mint),16)
		var handle=c+Vector2.RIGHT.rotated(crank_angle)*88
		ui.draw_line(c,handle,Color(ink),14,true)
		disc(handle,38+pulse,"🛞",yellow)
		label("Spin the wheel around! (%d / %d)"%[step,total],0,607,1280,31)
	elif task=="traffic_wave":
		box(574,175,132,320,ink,30)
		var g_on=wave_green
		ui.draw_circle(Vector2(640,235),36,Color("ff5252" if not g_on else "552222"))
		ui.draw_circle(Vector2(640,335),36,Color("ffcf44" if not g_on else "554411"))
		ui.draw_circle(Vector2(640,435),42+(pulse if g_on else 0),Color(mint if g_on else "1c4a3a"))
		for i in total:
			pic(s.pic if i<step else "⭐",440+i*130,585,48 if i<step else 30)
		label("Tap the glowing green light!",0,645,1280,29)
	elif task=="memory_peek":
		for k in 4:
			var p=path_points[k]
			var done=k in hits
			var chosen=(k==mem_pick)
			var col=mint if done else (yellow if chosen else cream)
			disc(p,66+(pulse if chosen else 0),"⭐" if done else mem_icons[k],col)
		label("Tap two pictures that match!",0,607,1280,31)
	elif not tokens.is_empty():
		for i in total:
			var glyph=["🩹","🧊","💧"][i] if task=="match" else ("🪨" if task=="push" else "🩹")
			if task=="push":
				if i==0:disc(docks[i],80,"📦",yellow)
			else:disc(docks[i],61,"⭐" if i in hits else glyph,mint if i in hits else yellow)
			if not i in hits and i!=carried:disc(tokens[i],61,glyph,cream)
		if carried>=0:disc(cursor,64,["🩹","🧊","💧"][carried] if task=="match" else ("🪨" if task=="push" else "🩹"),mint)
	elif task in ["hose","search"]:
		if task=="search":box(110,143,1060,364,"152a50aa",36)
		if grabbed:
			if task=="search":ui.draw_circle(cursor,106,Color("ffffbba9"))
			else:
				for i in 17:
					var f=i/16.0
					ui.draw_circle(Vector2(355,311).lerp(cursor,f)-Vector2(0,72*sin(PI*f)),8,Color("239dff"))
		for i in total:
			if i in hits:pic("⭐",path_points[i].x,path_points[i].y,51)
			else:disc(path_points[i],48+pulse,"💧" if task=="hose" else "⭐","d2efff" if task=="hose" else "97abbf")
		label("Slide your finger across the picture",0,607,1280,31)
	else:
		var line=PackedVector2Array(path_points)
		ui.draw_polyline(line,Color("153958bd"),36,true)
		for i in total:
			ui.draw_circle(path_points[i],9,Color(mint if i<step else cream))
		disc(path_points.back(),44,"🏁",yellow)
		disc(path_points[step],54+pulse,EVENTS[s.vehicle_type][1],mint)
		for i in 3:
			var idx=mini(total-1,step+2+i)
			ui.draw_circle(path_points[idx],6,Color(yellow))
		label("Follow the dots to the flag",0,605,1280,31)
	label(instruction,15,708,1250,25,cream)
# Let a second finger operate dashboard controls while the first steers, and allow minimap fast-travel.
func _input(e):
	if stage=="drive" and mode==2 and gm.profile.get("minimap",true) and hud_retract<0.35 and jail_time<=0 and hospital_time<=0:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			var mm_rect:=Rect2(1086.0,114.0,174.0,174.0)
			if mm_rect.has_point(e.position):
				var col:=clampi(int((e.position.x-1086.0)/87.0),0,1)
				var row:=clampi(int((e.position.y-114.0)/87.0),0,1)
				fast_travel_to_zone(zones.ZONES[row*2+col])
				get_viewport().set_input_as_handled()
				return
	# Phones only turn the FIRST finger into mouse clicks, so while one thumb steers, taps from
	# another finger have to be handed to the buttons here (works in 1-Finger, Twin-Stick & Grand Prix!).
	if stage!="gp_race" and stage!="drive":return
	if e is InputEventScreenTouch and e.index>0 and e.pressed:
		for b in ui.get_children():
			if b is Button and b.visible and b.mouse_filter!=Control.MOUSE_FILTER_IGNORE and not b.is_queued_for_deletion() and (b.position.x>225 or b.position.y>540) and b.get_global_rect().has_point(e.position):
				get_viewport().set_input_as_handled()
				b.pressed.emit()
				return
func fast_travel_to_zone(z:Dictionary):
	var dest:Vector3=district.safe(Vector3(z.cx,0.0,z.cz),2.2)
	car.position=dest
	car.velocity=Vector3.ZERO
	car.hop_t=0.0
	car.steering=false
	car.reset_physics_interpolation()
	camera_focus=dest
	trail.clear()
	car.sound("19_robot_beep.wav")
	gm.haptic(22)
	zones.show_zone_banner(z,true)
	toybox.spawn_splash(dest,"ffcf44",7)
func _unhandled_input(e):
	if stage=="gp_race" and e.is_action_pressed("action_trigger"):
		gp.use_player_item()
		_update_gp_item_button(true)
		return
	if stage=="drive" and mode in [2,4,7,8] and e.is_action_pressed("action_trigger"):
		on_unified_action()
		return
	if stage=="shop" and tab==0:
		paint_input(e)
	elif stage=="action" and not gm.profile.hold:task_input(e)
func win():
	stage="win"
	wipe()
	if gm.profile.hold:pop_sound(s.vehicle_type)
	car.pulse_squash(-4.8)
	var ty:float=zones.get_ground_height(target.x,target.z)
	toybox.spawn_confetti_3d(Vector3(target.x,ty+1.8,target.z))
	gm.complete_current_mission()
	give_sticker("town",s.vehicle_type)
	VoiceManager.named("You did it, {kid}! "+s.celebration_line)
	cheer=0
	if gm.turn_taking:
		btn(410,563,460,100,"🔁","Pass to "+gm.next_turn_name()+"!",open_turn_handoff.bind(false),yellow)
	else:
		btn(460,563,360,100,"⭐","Next call",garage.bind(mode),mint)
	btn(28,24,106,98,"🏡","",garage.bind(mode))
func _process(delta):
	clock+=delta
	quit_ask_t=maxf(0.0,quit_ask_t-delta)
	_overlay_tick(delta)
	if stage in ["title","garage"]:_warm_tick()
	photo_note=maxf(0,photo_note-delta)
	if stage=="title" or stage=="garage" or stage=="gp_pick" or stage=="gp_draft" or stage=="gp_museum":
		# Live 3D Orbital Flyover over Rescue Downtown & Harbor!
		var ang:float=clock*0.14
		cam.position=Vector3(sin(ang)*22.0,22.0,cos(ang)*22.0+16.0)
		train_x-=delta*5.2
		if train_x<-62.0:train_x=53.0
		train.position=Vector3(train_x,0,31)
		zones.tick(delta,clock)
		streetscape.tick(delta,clock)
		ui.queue_redraw()
	elif stage=="gp_race":
		gp.tick(delta,clock)
		_update_gp_item_button()
		follow(delta)
		_update_hud_retract(delta)
		if gp.is_water_track:
			harbor_world.tick_scenery(delta,clock)
			soundscape.tick(delta,car.position,4,train.position,0.0)
		elif gp.is_moon_track:
			moon_world.tick_scenery(delta,clock)
			soundscape.tick(delta,car.position,7,train.position,0.0)
		elif gp.is_dino_track:
			dino_world.tick_scenery(delta,clock)
			soundscape.tick(delta,car.position,8,train.position,0.0)
		else:
			zones.tick(delta,clock)
			streetscape.tick(delta,clock)
			soundscape.tick(delta,car.position,0,train.position,5.0)
		toybox.tick_fx(delta)
		ui.queue_redraw()
	elif stage=="train":
		var key_x:float=float(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)))
		if absf(key_x)>0.1:
			train_throttle=-key_x*1.4
		var target_spd:float=train_jobs.limit_speed(train_throttle*8.5)
		train_speed=train_jobs.limit_speed(lerpf(train_speed,target_spd,1.0-exp(-delta*3.8)))
		train_x-=train_speed*delta
		if train_x<-56.0:train_x=54.0
		elif train_x>56.0:train_x=-54.0
		train.position=Vector3(train_x,0,31)
		crossings.tick(delta,train_x,clock,car)
		train_bell_cd=maxf(0.0,train_bell_cd-delta)
		for cx_pos in [-22.0,0.0,22.0]:
			if absf(train_x-cx_pos)<5.5 and absf(train_speed)>1.0 and train_bell_cd<=0.0:
				train_bell_cd=2.6
				soundscape.play_bell()
		zones.tick(delta,clock)
		streetscape.tick(delta,clock)
		toybox.tick_fx(delta)
		soundscape.tick(delta,Vector3(train_x,0,31),5,Vector3(train_x,0,31),train_speed)
		cam.position=cam.position.lerp(Vector3(train_x,18.5,50.5),1.0-exp(-delta*5.0))
		train_jobs.tick(delta,clock)
		beacon.position=Vector3(train_jobs.target_x(),0.18,31.0)
		_update_train_button()
		ui.queue_redraw()
	elif stage=="drive":
		idle_t=0.0 if (car.velocity.length()>0.5 or car.steering) else idle_t+delta
		follow(delta)
		drive_tick(delta)
		_update_hud_retract(delta)
		if mode<2 and car.position.distance_to(target)<4.8:arrive()
	elif stage=="shop" or stage=="builder":
		shop_bounce=maxf(0.0,shop_bounce-delta*2.4)
		builder_test_t=maxf(0.0,builder_test_t-delta)
		if is_instance_valid(preview):
			if turntable_spin and paint_drag==0:
				turn=wrapf(turn+delta*0.35,-PI,PI)
				preview.rotation.y=turn
			if is_instance_valid(shop_turntable):
				shop_turntable.rotation.y=turn
			var base_y:=1.6 if selected.ends_with("helicopter") else 0.84
			preview.position.y=base_y+sin(clock*3.2)*0.06+sin(shop_bounce*PI)*0.45
			var act_b:bool=(stage=="builder" and builder_test_t>0.0) or shop_bounce>0.1
			toys.animate(preview,delta,{"idle":true,"mail":1.0 if act_b else 0.0,"spray":act_b,"siren":act_b,"speed":5.0 if act_b else 0.5})
		for sc in shop_crew:
			var ap:AnimationPlayer=sc["ap"]
			if is_instance_valid(ap):
				var want_a:String=str(sc["cheer"]) if (shop_bounce>0.05 or builder_test_t>0.1) else str(sc["idle"])
				if want_a!="" and want_a!=str(sc["cur"]):
					ap.play(want_a,0.18)
					sc["cur"]=want_a
		if stage=="builder":
			toybox.tick_fx(delta)
			ui.queue_redraw()
	elif stage=="action":
		action_time+=delta
		wave_green=fmod(action_time,2.6)<1.95
		flash=maxf(0,flash-delta)
		step_pulse=maxf(0.0,step_pulse-delta*2.1)
		_tick_live_rescue_3d(delta)
		if holding:
			progress=minf(1,progress+delta/2.5)
			if progress>=1:win()
	elif stage=="win":
		cheer+=delta
		step_pulse=maxf(0.0,step_pulse-delta*1.8)
		_tick_live_rescue_3d(delta)
		if cheer>10:
			if gm.turn_taking:open_turn_handoff(false)
			else:garage(mode)
	elif stage=="handoff":
		handoff_timer+=delta
	elif stage=="settings" and secret:
		parent_time+=delta
		if parent_time>=3:toggle_setting("all")
	elif stage=="transfer" and secret:
		parent_time+=delta
		if parent_time>=3:finish_transfer()
	if stage in ["drive","action","win","shop","settings","transfer","handoff"]:ui.queue_redraw()
func _update_hud_retract(dt:float):
	if car.steering:
		steer_hold_t+=dt
		steer_release_t=0.0
		if steer_hold_t>0.12:
			hud_retract=lerpf(hud_retract,1.0,minf(1.0,dt*7.5))
	else:
		steer_hold_t=0.0
		steer_release_t+=dt
		if steer_release_t>0.22:
			hud_retract=lerpf(hud_retract,0.0,minf(1.0,dt*7.5))
	for i in range(retract_nodes.size()-1,-1,-1):
		var item=retract_nodes[i]
		var b=item[0]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			retract_nodes.remove_at(i)
			continue
		b.position=item[1]+item[2]*hud_retract
		b.modulate.a=clampf(1.0-hud_retract*0.85,0.0,1.0)
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE if hud_retract>0.45 else Control.MOUSE_FILTER_STOP
func panel():
	if stage=="garage" or stage=="gp_pick" or stage=="gp_draft" or stage=="gp_museum":
		# Soft translucent glass overlay so the live animated 3D Siren City glows behind the menu!
		box(0,0,1280,720,"0d2745cc",0)
		box(18,10,1244,94,"123557d8",24)
		return
	box(0,0,1280,720,"103255",0)
	ui.draw_circle(Vector2(1230,710),470,Color("164367"))
	ui.draw_circle(Vector2(52,0),340,Color("134067"))
func _draw_twin_sticks():
	if not is_instance_valid(car) or not car.twin_stick or not car.enabled:
		return
	# Left Thumb Steering Joystick Ring + Live Puck
	var lo:Vector2=car.left_origin
	ui.draw_circle(lo,76.0,Color("10325588"))
	ui.draw_arc(lo,76.0,0,TAU,40,Color("6df3c8cc"),5.0,true)
	var lp:Vector2=lo+car.left_stick*56.0
	ui.draw_circle(lp,30.0,Color("6df3c8ee" if car.left_touch_id!=-1 else "72e1ffbb"))
	ui.draw_circle(lp,16.0,Color(ink))
	label("STEER",lo.x-54,lo.y+96,108,16,cream)
	# Right Thumb Aim / Drift Stick Ring + Live Puck
	var ro:Vector2=car.right_origin
	ui.draw_circle(ro,76.0,Color("10325588"))
	ui.draw_arc(ro,76.0,0,TAU,40,Color("ffcf44cc" if not car.right_drift_active else "ff66b2ee"),5.0,true)
	var rp_k:Vector2=ro+car.right_stick*56.0
	ui.draw_circle(rp_k,30.0,Color("ff66b2ee" if car.right_drift_active else "ffcf44bb"))
	ui.draw_circle(rp_k,16.0,Color(ink))
	label("AIM / DRIFT",ro.x-68,ro.y+96,136,16,yellow)

func paint_gp():
	# Milestone 9: Radial Anime Boost Speed-Lines when Turbo or Rainbow Shield is active!
	if gp.state=="racing" and (gp.player_boost_t>0.0 or gp.player_shield_t>0.0):
		var sp_col:=Color("ffd44066" if gp.player_boost_t>0.0 else "a855f766")
		for si in 16:
			var ang:float=float(si)*TAU/16.0+sin(clock*9.0+float(si))*0.06
			var p0:=Vector2(640,360)+Vector2(cos(ang)*470.0,sin(ang)*270.0)
			var p1:=Vector2(640,360)+Vector2(cos(ang)*690.0,sin(ang)*410.0)
			ui.draw_line(p0,p1,sp_col,4.5,true)
	# Weather Atmosphere Overlay (Rain / Snow / Rainbow Arc) during Chaos Forecast races!
	if weather in [1,2,4]:
		if weather==4:
			var rcols:Array=["ff424b44","ff8c2444","ffd44044","5cd65c44","27b3ff44","a65cef44"]
			for rci in rcols.size():ui.draw_arc(Vector2(640,340),340-rci*16,PI*1.08,PI*1.92,48,Color(rcols[rci]),14.0,true)
		for wi in 55:
			var wp_px:=Vector2(fposmod(wi*143-clock*50,1280),fposmod(wi*89+clock*(480 if weather==1 else (150 if weather==4 else 104)),720))
			if weather==1:ui.draw_line(wp_px,wp_px+Vector2(-3,18),Color("b2e6ffee"),3)
			elif weather==4:ui.draw_circle(wp_px,4.5,Color(["fff59acc","72e1ffcc","ff9ebbcc"][wi%3]))
			else:ui.draw_circle(wp_px,4,Color.WHITE)
	# Top-Left: Position Badge + Lap Counter + Track Stars!
	var ordinals:Array=["1ST","2ND","3RD","4TH","5TH","6TH"]
	var rank_cols:Array=["ffd440","e2e8f0","f59e0b","6df3c8","72e1ff","ff9ebb"]
	var ri:int=clampi(gp.player_rank-1,0,5)
	box(126,18,146,84,"103255dd",22)
	label(ordinals[ri],126,72,146,44,rank_cols[ri])
	label("OF 6",126,95,146,16,cream)
	box(286,18,176,84,"103255dd",22)
	label("LAP "+str(gp.player_lap)+" / "+str(gp.total_laps),286,58,176,24,yellow)
	pic("⭐",308,84,22)
	label(str(gp.player_stars)+"  •  "+str(gp.cup_points)+"pt",322,92,130,19,mint)
	# Top-Center: Circuit Banner + Chaos Forecast / Passive Flash!
	box(476,18,414,56,"103255dd",20)
	pic(str(gp.active_track.get("icon","🏁")),508,46,34)
	label("R"+str(gp.cup_race_num)+": "+str(gp.active_track.get("name","Grand Prix")),528,56,352,21,cream)
	if gp.passive_flash_t>0.0 and gp.passive_banner!="":
		box(476,82,414,44,"ffcf44ee",16)
		label(gp.passive_banner,476,112,414,22,ink)
	elif not gp.active_boss.is_empty():
		var b_col:String=str(gp.active_boss.get("color","ffd440"))
		var b_tier:String="FINAL BOSS: " if str(gp.active_boss.get("tier","mid"))=="final" else "BOSS DUEL: "
		box(476,80,414,42,"103255ee",14)
		box(480,84,406,34,b_col,11)
		pic(str(gp.active_boss.get("icon","👑")),502,101,26)
		label(b_tier+str(gp.active_boss.get("name","BOSS")).to_upper(),520,108,358,18,ink if b_col in ["ffd440","ffcf44","eab308","f59e0b"] else cream)
	elif not gp.active_forecast.is_empty():
		var fc_col:String=str(gp.active_forecast.get("color","ffcf44"))
		box(476,80,414,36,"103255cc",14)
		pic(str(gp.active_forecast.get("icon","🌞")),500,98,24)
		label(str(gp.active_forecast.get("name",""))+" — "+str(gp.active_forecast.get("desc","")),518,105,364,15,fc_col)
	# Countdown Lights (3 - 2 - 1 - GO!)
	if gp.state=="countdown":
		var num:int=clampi(ceili(gp.countdown_t),1,3)
		var pulse_r:float=92.0+sin(clock*12.0)*8.0
		ui.draw_circle(Vector2(640,330),pulse_r+8.0,Color(ink))
		ui.draw_circle(Vector2(640,330),pulse_r,Color("ff424b" if num==3 else ("ffcf44" if num==2 else "22c55e")))
		label(str(num),540,374,200,120,cream)
		label("GET READY, "+gm.kid.to_upper()+"!",340,468,600,32,yellow)
	# Next-Corner Directional Arrow during racing!
	if gp.state=="racing":
		var nxt:Vector3=gp.get_next_waypoint()
		var pt=cam.unproject_position(nxt)
		var dv=(pt-Vector2(640,360))
		if dv.length()>110.0:
			var dn=dv.normalized()
			var ctr=Vector2(640,360)+dn*(138.0+sin(clock*6.0)*6.0)
			for sz in [40,30]:
				var pts=PackedVector2Array()
				for v in [Vector2(1,0),Vector2(-0.7,-0.88),Vector2(-0.36,0),Vector2(-0.7,0.88)]:
					pts.append(ctr+v.rotated(dn.angle())*sz)
				ui.draw_colored_polygon(pts,Color(ink if sz==40 else yellow))
		# Active Shield / Magnet / Item Slot Buff Pills right above the Item Button!
		if gp.player_shield_t>0.0:
			box(440,518,400,44,"a855f7ee",16)
			pic("🌈",474,540,32)
			label("RAINBOW SHIELD! "+str(ceili(gp.player_shield_t))+"s",492,548,330,22,yellow)
		elif gp.player_magnet_t>0.0:
			box(440,518,400,44,"f59e0bee",16)
			pic("🧲",474,540,32)
			label("STAR MAGNET! "+str(ceili(gp.player_magnet_t))+"s",492,548,330,22,ink)
		# Next-item secondary slot pill (e.g., Mail Truck 2nd slot!)
		if gp.player_items.size()>1:
			var nxt_i:Dictionary=gp.get_item_info(str(gp.player_items[1]))
			box(874,584,110,94,"123557dd",22)
			pic(str(nxt_i["icon"]),929,622,48)
			label("NEXT",874,670,110,16,yellow)
		_draw_twin_sticks()
	# Top-Right Dynamic Grand Prix Circuit Minimap (Auto-fits all 6 Tracks + Siren Bay Islands!)
	if gm.profile.get("minimap",true) and not gp.waypoints.is_empty():
		var mx:float=1086.0+hud_retract*220.0
		var my:float=114.0
		var ms:float=174.0
		if mx<1290.0:
			box(mx-4,my-4,ms+8,ms+28,"103255ee",18)
			ui.draw_rect(Rect2(mx,my,ms,ms),Color(str(gp.active_track.get("map_bg","2f6b47"))))
			var bmin:Vector2=gp.track_bounds_min
			var bmax:Vector2=gp.track_bounds_max
			var bspan:Vector2=Vector2(maxf(1.0,bmax.x-bmin.x),maxf(1.0,bmax.y-bmin.y))
			var to_gm=func(v):return Vector2(mx+clampf((v.x-bmin.x)/bspan.x,0.06,0.94)*ms,my+clampf((v.z-bmin.y)/bspan.y,0.06,0.94)*ms)
			if gp.is_water_track:
				for isl in harbor_world.island_centers:
					var ip_m:Vector2=to_gm.call(isl["pos"])
					ui.draw_circle(ip_m,11.0,Color("f4d58d"))
					ui.draw_circle(ip_m,7.5,Color("58c964"))
			elif gp.is_moon_track:
				for lm in moon_world.landmark_centers:
					ui.draw_circle(to_gm.call(lm["pos"]),9.5,Color("c084fc"))
			elif gp.is_dino_track:
				for lm in dino_world.landmark_centers:
					ui.draw_circle(to_gm.call(lm["pos"]),9.5,Color("ff832a" if str(lm["name"])=="Mt. Rumble" else "ffd440"))
			var n_w:int=gp.waypoints.size()
			for i in n_w:
				ui.draw_line(to_gm.call(gp.waypoints[i]),to_gm.call(gp.waypoints[(i+1)%n_w]),Color("e2e8f0"),6.0,true)
			for ai in gp.rivals:
				if ai.is_boss:
					ui.draw_circle(to_gm.call(ai.position),7.5,Color("ffd440"))
					ui.draw_circle(to_gm.call(ai.position),4.0,Color("ff424b"))
				else:
					ui.draw_circle(to_gm.call(ai.position),5.0,Color("ff66b2"))
			ui.draw_circle(to_gm.call(car.position),7.0,Color(yellow))
			ui.draw_circle(to_gm.call(car.position),4.0,Color(ink))
			label(str(gp.active_track.get("short_name","CIRCUIT")).to_upper(),mx,my+ms+17,ms,14,yellow)
	# Podium Finish Standings Overlay!
	if gp.state=="finished":
		box(230,118,820,426,"0f2744ee",32)
		box(242,130,796,402,"183d66f0",26)
		pic("🏆",310,192,76)
		label(ordinals[ri]+" PLACE, "+gm.kid.to_upper()+"!",356,210,630,44,yellow)
		var earned:int=maxi(1,4-gp.player_rank)+(3 if gp.boss_defeated_this_race else 0)+(5 if gp.cup_trophy_tier!="" else 0)
		var sub_p:String=""
		if gp.cup_trophy_tier!="":
			var t_lbl:String="👑 PLATINUM CROWN!" if gp.cup_trophy_tier=="platinum" else ("🏆 GOLD CUP!" if gp.cup_trophy_tier=="gold" else ("⭐ SILVER CUP!" if gp.cup_trophy_tier=="silver" else "🏆 BRONZE CUP!"))
			sub_p=t_lbl+"  •  "+str(gp.cup_points)+" PTS  •  +"+str(earned)+" STARS!"
		elif gp.boss_defeated_this_race:
			sub_p="👑 BOSS DEFEATED! +"+str(earned)+" STARS!  •  CUP PTS: "+str(gp.cup_points)
		else:
			sub_p="+"+str(earned)+" STARS  •  CUP PTS: "+str(gp.cup_points)+"  •  TRACK STARS: "+str(gp.player_stars)
		label(sub_p,356,246,630,21,yellow if (gp.boss_defeated_this_race or gp.cup_trophy_tier!="") else mint)
		for idx in mini(6,gp.podium_order.size()):
			var row:Dictionary=gp.podium_order[idx]
			var ry:float=272.0+float(idx)*40.0
			var is_p:bool=bool(row["is_player"])
			box(280,ry,720,34,"ffcf44" if is_p else "123557",12)
			label(ordinals[idx]+"   "+str(row["name"]),302,ry+24,440,21,ink if is_p else cream)
			label(str(gm.get_vehicle_info(str(row["vehicle"])).get("name","")),720,ry+24,250,19,ink if is_p else mint)
func paint():
	if stage=="title":
		# Sleek top/bottom vignette keeping the Live 3D City Flyover bright & center-stage!
		box(0,0,1280,108,"0d2745bb",0)
		box(0,446,1280,274,"0d2745aa",0)
		var pulse:float=sin(clock*3.2)*6.0
		box(322,138+pulse,636,142,"123557e0",36)
		box(332,148+pulse,616,122,"1b4b7ee8",28)
		label("SIREN CITY 4.3",332,218+pulse,616,58,yellow)
		label("LAND  •  SEA  •  SKY  •  SPACE  •  DINOS",332,258+pulse,616,21,mint)
		label("★ "+str(gm.total_stars)+" STARS",360,68,450,28,yellow)
		if quit_ask_t>0.0:label("Swipe back again to close",360,100,450,22,cream)
		return
	elif stage=="gp_pick":
		panel()
		# Live Selected Vehicle Stats + Signature Passive Bar along the bottom!
		var prof:Dictionary=gp.get_profile(gp_hover_v)
		var vinfo:Dictionary=gm.get_vehicle_info(gp_hover_v)
		box(34,580,1212,120,"123557ee",26)
		pic(gp_hover_v,110,640,104)
		label(str(vinfo.get("name",gp_hover_v))+"   •   👑 BOSSES: "+str(gm.get_defeated_bosses().size())+"/10",182,622,520,24,yellow)
		label("★ "+str(prof.get("passive_name","")),182,654,480,21,mint)
		label(str(prof.get("passive_desc","")),182,682,520,18,cream)
		var stat_keys:Array=[["SPD","speed","ffcf44"],["ACC","accel","6df3c8"],["HND","handling","72e1ff"],["WGT","weight","ff832a"]]
		for si in stat_keys.size():
			var sk:Array=stat_keys[si]
			var sx:float=720.0+float(si)*128.0
			var sv:int=int(prof.get(sk[1],3))
			label(str(sk[0]),sx,614,110,18,cream)
			for bi in 5:
				box(sx+float(bi)*21.0,628,17,44,str(sk[2]) if bi<sv else "274c73",5)
		return
	elif stage=="gp_draft":
		panel()
		var hdr:String="👑 BOSS RELIC DRAFT!" if gp.cup_race_num==3 else "✨ PICK 1 OF 3 UPGRADES! (RACE "+str(gp.cup_race_num)+"/"+str(gp.cup_total_races)+")"
		label(hdr,140,68,760,34,yellow)
		# Show card rarity badges & descriptions cleanly beneath each card!
		for i in gp.draft_choices.size():
			var u:Dictionary=gp.draft_choices[i]
			var cx:int=68+i*394
			var rar:String=str(u.get("rarity","common")).to_upper()
			box(cx,122,356,34,gp.upg_engine.rarity_color(str(u.get("rarity","common"))),12)
			label(rar+"  •  "+str(u.get("family","")).to_upper(),cx,146,356,18,ink)
			box(cx,544,356,54,"123557ee",14)
			label(str(u.get("desc","")),cx+8,578,340,18,cream)
		# Active Stacked Build Strip along the bottom!
		box(34,616,1212,86,"103255ee",22)
		label("MY BUILD ("+str(gp.picked_upgrades.size())+"):",54,668,210,22,yellow)
		for bi in mini(12,gp.picked_upgrades.size()):
			var bu:Dictionary=gp.upg_engine.get_upgrade(int(gp.picked_upgrades[bi]))
			box(274+bi*76,628,64,62,gp.upg_engine.rarity_color(str(bu.get("rarity","common"))),14)
			pic(str(bu.get("icon","⭐")),306+bi*76,659,40)
		return
	elif stage=="gp_museum":
		panel()
		label("🏆 GRAND PRIX TROPHY ROOM & BOSS MUSEUM",140,66,860,32,yellow)
		# Top Trophy & Stats Summary Bar
		var tr_d:Dictionary=gm.get_gp_trophies()
		var tiers:Array=[
			["👑","PLATINUM",int(tr_d.get("platinum",0)),"ffd440"],
			["🏆","GOLD",int(tr_d.get("gold",0)),"ffcf44"],
			["⭐","SILVER",int(tr_d.get("silver",0)),"cbd5e1"],
			["🏆","BRONZE",int(tr_d.get("bronze",0)),"f59e0b"],
		]
		for ti in tiers.size():
			var td:Array=tiers[ti]
			var bx:int=36+ti*204
			box(bx,118,190,94,"123557ee",20)
			pic(str(td[0]),bx+44,165,48)
			label(str(td[1]),bx+76,154,106,18,str(td[3]))
			label("x "+str(td[2]),bx+76,192,106,30,cream)
		box(856,118,388,94,"123557ee",20)
		label("✨ UPGRADES FOUND: "+str(gm.get_discovered_upgrades().size())+" / 100",872,154,356,20,mint)
		var bg_r:int=int(gm.profile.get("gp_best_gauntlet",0))
		label("⚡ BEST GAUNTLET: "+("RACE "+str(bg_r) if bg_r>0 else "TRY RACE 7+!"),872,190,356,20,yellow)
		# 2x5 Boss Car Defeat Collection Grid!
		var beaten:Array=gm.get_defeated_bosses()
		label("👑 BOSS CARS DEFEATED: "+str(beaten.size())+" / 10",36,244,1208,24,yellow)
		for bi in mini(10,gp.bosses_catalog.size()):
			var b:Dictionary=gp.bosses_catalog[bi]
			var is_won:bool=beaten.has(str(b["id"]))
			var cx:int=36+(bi%5)*244
			var cy:int=260+(bi/5)*214
			var frame_c:String=str(b.get("color","ffd440")) if is_won else "274c73"
			box(cx,cy,230,198,frame_c,22)
			box(cx+5,cy+5,220,188,"123557f0" if is_won else "0e223aee",18)
			pic(str(b.get("icon","👑")),cx+115,cy+66,64)
			label(str(b.get("name","???")) if is_won else "???",cx+10,cy+124,210,20,yellow if is_won else "64748b")
			label(str(b.get("hazard_name","")) if is_won else ("RACE 6 BOSS" if str(b.get("tier","mid"))=="final" else "RACE 3 BOSS"),cx+10,cy+152,210,15,mint if is_won else "475569")
			label("✅ DEFEATED!" if is_won else "CHALLENGE IN CUP!",cx+10,cy+178,210,15,"6df3c8" if is_won else "94a3b8")
		return
	elif stage=="gp_race":
		paint_gp()
		return
	elif stage=="train":
		var near_st:bool=train_jobs.button()[2]
		box(316,18,648,68,"103255dd",22)
		pic("🚂",356,52,44)
		label(train_jobs.label(),384,62,482,24,yellow if near_st else cream)
		var job_info:Array=train_jobs.mission_info()
		paint_pips(job_info)
		if train_jobs.next_t<=0.0:
			var way:float=train_jobs.target_x()-train_x
			if absf(way)>14.0:
				var tip:=Vector2(1160 if way>0 else 120,330)
				ui.draw_circle(tip,58+sin(clock*5)*4,Color(yellow))
				pic(job_info[0],tip.x,tip.y,62)
				pic("➡" if way>0 else "⬅",tip.x,tip.y+84,46)
			if near_st:paint_press_here(893,582)
		pic("⭐",884,52,32)
		label(str(train_rescues),904,62,48,25,mint)
		return
	if stage=="garage":
		panel()
		label("SIREN CITY",352,72,340,42)
		if mode<2:
			pic(s.pic,184,253,76)
			ui.draw_multiline_string(ThemeDB.fallback_font,Vector2(242,237),s.dispatch_script,HORIZONTAL_ALIGNMENT_LEFT,875,23,3,Color(cream))
		label("Tap the yellow police button for jail patrol",0,706,1280,20,mint)
	elif stage=="missions":
		panel()
		label(("Build" if mode==1 else "Rescue")+" Missions",0,78,1280,44)
		label("Page %d"%[mission_page+1],580,664,120,28,yellow)
	elif stage=="stickers":
		panel()
		label("My Sticker Book",190,74,760,46)
		label("%d / %d stickers"%[gm.profile.stickers.size(),book_total()],960,70,270,28,yellow)
	elif stage=="album":
		panel()
		label("My Truck Photos",0,78,1280,44)
		if album_photos.is_empty():
			label("Tap Snap! in the Paint Shop to save truck photos!",0,360,1280,30,yellow)
		else:
			if album_tex:
				ui.draw_texture_rect(album_tex,Rect2(397,107,486,486),false)
			if album_asking:label("Delete this photo?",900,262,320,30,yellow)
			else:label("%d / %d"%[album_idx+1,album_photos.size()],580,664,120,28,yellow)
	elif stage=="players":
		panel()
		label("Who’s playing?",0,92,1280,49)
		label("Each player keeps their own stars and paint jobs.",0,598,1280,26)
		if gm.turn_taking:
			label("Team Rescues This Session: ★ "+str(gm.team_rescues),0,646,1280,26,yellow)
	elif stage=="handoff":
		panel()
		var hop:float=absf(sin(handoff_timer*4.2))*18.0
		label("PASS THE PHONE!",0,105,1280,52,yellow)
		var av:String="👦" if gm.slot=="Ezra" else ("🧒" if gm.slot=="Liam" else "⭐")
		var ring_col:String=mint if gm.slot=="Ezra" else ("85cfff" if gm.slot=="Liam" else yellow)
		ui.draw_circle(Vector2(640,285-hop),108,Color(ring_col))
		ui.draw_circle(Vector2(640,285-hop),94,Color(cream))
		pic(av,640,285-hop,136)
		label("It's "+gm.kid+"'s turn to drive!",0,438,1280,44,cream)
		var team_line:String="Awesome teamwork, "+handoff_prev_kid+"!   •   Team Rescues: ★ "+str(gm.team_rescues)
		label(team_line,0,495,1280,28,mint)
		for si in 8:
			var ang:float=float(si)*TAU/8.0+handoff_timer*0.8
			pic("⭐",640+cos(ang)*210,285+sin(ang)*115,34)
	elif stage=="name":
		panel()
		label("What’s your name?",0,85,1280,43)
		label("Use a first name or nickname, up to 12 characters.",0,296,1280,26)
		label("Your name appears on screen. Dispatch calls you Captain.",0,355,1280,23,mint)
	elif stage=="settings":
		panel()
		label(gm.kid+"’s settings",0,85,1280,44)
		label("Family controls",0,456,1280,24)
		if secret:box(292,565,696*parent_time/3,14,mint,7)
	elif stage=="transfer":
		panel()
		label("Move progress",0,92,1280,46)
		if transfer_bundle.is_empty():
			label("Stars, missions, paint jobs and trucks for every player. Photos stay on this device.",60,144,1160,22,cream)
		else:
			label("Replace this device's progress with the code's?",0,150,1280,30,yellow)
			var row:=0
			for id in ["Ezra","Liam","Custom"]:
				if not transfer_bundle.players.has(id):continue
				var who:String=str(transfer_bundle.get("custom_name","")).left(12) if id=="Custom" else id
				var now=gm._parse_save("user://save_"+id.to_lower()+".json")
				var here:int=gm.code_stars({"players":{id:now}},id)
				box(240,186+row*100,800,84,"1b4b7e",20)
				label(who,260,238+row*100,260,32,cream)
				label("★ "+str(here)+"   ->   ★ "+str(gm.code_stars(transfer_bundle,id)),540,238+row*100,480,32,yellow)
				row+=1
			if secret:box(660,640,500*parent_time/3,16,mint,7)
		if transfer_note!="":label(transfer_note,60,610,1160,26,yellow)
	elif stage=="swap":
		box(0,0,1280,720,"103255ed",0)
		label("Switch vehicles",0,76,1280,43)
	elif stage=="builder":
		box(505,0,775,720,ink,0)
		box(122,20,264,78,"123557ee",20)
		var crec:Dictionary=gm.get_custom_truck()
		label(str(crec.get("name","My Super-Truck")),122,68,264,24,yellow)
		if builder_tab==5:
			label("BODY PAINT COLOR",524,188,730,20,yellow)
			label("ACCENT STRIPE COLOR",524,374,730,20,mint)
		# Bottom Live Grand Prix Stat Bars & Roof Gadget Passive!
		var cprof:Dictionary=gm.custom_builder.compute_gp_profile(crec)
		box(524,548,730,148,"123557ee",22)
		label("★ "+str(cprof.get("passive_name",""))+"  —  "+str(cprof.get("passive_desc","")),540,582,698,19,mint)
		var s_keys:Array=[["SPEED","speed","ffcf44"],["ACCEL","accel","6df3c8"],["HANDLING","handling","72e1ff"],["WEIGHT","weight","ff832a"]]
		for si in s_keys.size():
			var sk:Array=s_keys[si]
			var sx:float=544.0+float(si)*176.0
			var sv:int=int(cprof.get(sk[1],3))
			label(str(sk[0]),sx,616,156,17,cream)
			for bi in 5:
				box(sx+float(bi)*29.0,632,23,46,str(sk[2]) if bi<sv else "274c73",6)
	elif stage=="shop":
		box(505,0,775,720,ink,0)
		box(135,20,248,84,ink)
		label(gm.get_vehicle_info(selected).name,135,72,248,26)
		if photo_note>0:label("Photo saved!",20,154,460,34,yellow)
		if tab==0:paint_wheel()
		else:
			var data=gm.horns if tab==1 else (gm.toppers if tab==2 else gm.DECALS)
			var idx=int(gm.item(selected).horn if tab==1 else (gm.item(selected).topper if tab==2 else gm.item(selected).get("decal",0)))
			label(data[idx].name if idx>=0 and idx<data.size() else "Factory horn",530,620,715,31,yellow)
			label("%d / %d     •     ★ %d"%[page+1,maxi(1,ceili(data.size()/10.0)),gm.total_stars],530,681,715,25)
	elif stage=="drive":
		paint_walkers()
		if pill_style==null:
			pill_style=StyleBoxFlat.new()
			pill_style.set_corner_radius_all(24)
		var pill_col:=Color(ink)
		pill_col.a=lerpf(1.0,0.58,hud_retract)
		pill_style.bg_color=pill_col
		if mode<3:ui.draw_style_box(pill_style,Rect2(388,24,504,76)) # Bay, Moon & Dinos draw their own banner
		if mode==8:
			paint_dino()
			paint_drive_hint()
			return
		if mode==7:
			paint_moon()
			paint_drive_hint()
			return
		if mode==4:
			paint_harbor()
			paint_drive_hint()
			return
		if mode==2:paint_free()
		else:
			if weather in [1,2,4]:
				if weather==4:
					var rcols=["ff424b55","ff8c2455","ffd44055","5cd65c55","27b3ff55","a65cef55"]
					for ri in rcols.size():ui.draw_arc(Vector2(640,340),340-ri*16,PI*1.08,PI*1.92,48,Color(rcols[ri]),14.0,true)
				for i in 70:
					var a=Vector2(fposmod(i*143-clock*50,1280),fposmod(i*89+clock*(496 if weather==1 else (160 if weather==4 else 104)),720))
					if weather==1:ui.draw_line(a,a+Vector2(-3,18),Color("b2e6ffee"),3)
					elif weather==4:ui.draw_circle(a,4.5,Color(["fff59acc","72e1ffcc","ff9ebbcc"][i%3]))
					else:ui.draw_circle(a,4,Color.WHITE)
			label(gm.kid+" to the rescue!",390,74,500,30)
		if zones.banner_timer>0.0:
			var slide:=clampf(minf((3.2-zones.banner_timer)*4.5,zones.banner_timer*2.2),0.0,1.0)
			var by:=lerpf(-70.0,112.0,slide)
			box(418,by,444,64,ink,22)
			box(424,by+5,432,54,zones.banner_color,18)
			pic(zones.banner_icon,464,by+32,42)
			label(zones.banner_text,492,by+42,350,25,ink)
		if car.siren_active:ui.draw_circle(Vector2(94,552),12,Color("ff5353" if sin(clock*13)>0 else "3b80ff"))
		_draw_twin_sticks()
		paint_drive_hint()
		if mode==2 and not active:return
		var pt=cam.unproject_position(target)
		var aim=pt
		if not car.flight:
			var route=district.directions(car.position,target)
			if route.size()>2:
				var guide=route[2]
				aim=cam.unproject_position(Vector3(guide.x,0,guide.y))
				for j in range(2,mini(12,route.size())):
					var node=route[j]
					var pixel=cam.unproject_position(Vector3(node.x,.15,node.y))
					if pixel.y>110 and pixel.y<555:
						ui.draw_circle(pixel,8,Color(ink))
						ui.draw_circle(pixel,6,Color(yellow))
		var d=(aim-Vector2(640,360)).normalized()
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
		elif mode==2 and car.vehicle_type=="ambulance":
			box(a.x-54,a.y-48,108,96,"eaf8ff")
			pic("🏥",a.x,a.y-6,62)
			label("HOSPITAL",a.x-52,a.y+40,104,18,"e63946")
		else:pic(s.pic if mode<2 else EVENTS[car.vehicle_type][0],a.x,a.y+sin(clock*4)*6,85)
	elif stage in ["action","win"]:rescue()
func _tick_live_rescue_3d(delta:float)->void:
	if not is_instance_valid(car) or not is_instance_valid(car.model):
		return
	var vt:String=str(s.get("vehicle_type",car.vehicle_type))
	var ty:float=zones.get_ground_height(target.x,target.z)
	var stage_center:=Vector3(target.x,ty,target.z)
	var live_state:Dictionary={
		"idle":false,
		"speed":4.0 if (holding or step_pulse>0.0) else 0.5,
		"siren":true,
		"landed":false,
		"spray":vt=="fire_truck" and (holding or step_pulse>0.0 or progress>0.05),
		"mail":step_pulse if vt=="mail_truck" else 0.0,
		"stretcher":vt=="ambulance" and (holding or progress>0.12),
		"towing":(vt in ["tow_truck","crane"]) and (holding or progress>0.1 or step_pulse>0.0),
		"dumped":vt=="dump_truck" and (progress>0.42 or stage=="win"),
		"dig":(step_pulse if step_pulse>0.0 else (0.5 if holding else 0.0)) if vt=="excavator" else 0.0,
		"shove":(step_pulse if step_pulse>0.0 else (0.5 if holding else 0.0)) if vt=="bulldozer" else 0.0,
	}
	toys.animate(car.model,delta,live_state)
	car.squash_vel+=(-180.0*car.squash-19.0*car.squash_vel)*delta
	car.squash=clampf(car.squash+car.squash_vel*delta,-0.25,0.28)
	car.model.scale=Vector3(1.0+car.squash*0.16,1.0-car.squash*0.24,1.0+car.squash*0.16)
	var hover_y:float=(3.2+sin(clock*3.2)*0.22) if car.flight else (sin(clock*4.0)*0.04 if stage=="win" else 0.0)
	car.model.position.y=ty+hover_y
	cam.position=stage_center+Basis(Vector3.UP,action_yaw)*(_action_eye()+Vector3(sin(clock*0.85)*0.55,0,0))
	props.refresh_mission(vt,stage_center,car.position+Vector3(0,ty,0),clock,1.0 if stage=="win" else progress)
	for i in range(action_pops.size()-1,-1,-1):
		action_pops[i][2]-=delta
		action_pops[i][0].y-=delta*78.0
		if action_pops[i][2]<=0.0:
			action_pops.remove_at(i)
func rescue():
	if s.is_empty():return
	var p=progress
	var bounce=sin(p*PI)
	# Translucent frame & title banner keeping the Live 3D Hero Rescue Showcase visible in the center!
	box(0,0,1280,118,"103255dd",0)
	box(0,516,1280,204,"103255d8",0)
	box(0,118,92,398,"10325599",0)
	box(1188,118,92,398,"10325599",0)
	label(s.title if stage=="action" else "You did it, "+gm.kid+"!",154,78,980,43,yellow)
	# Compact mission story badge floating cleanly at top-right of the 3D stage
	box(1018,132,148,148,"103255b8",28)
	pic(s.pic,1092,206-bounce*10,96)
	for pop in action_pops:
		var a:float=clampf(float(pop[2])/0.75,0.0,1.0)
		pic(pop[1],pop[0].x,pop[0].y,42.0+26.0*(1.0-a))
	if stage=="win":
		for i in 16:
			pic("⭐",145+i*66,149+fmod(i*73+cheer*105,337),39)
	else:
		box(264,524,752,18,"436383",9)
		if p>0:box(264,524,752*p,18,mint,9)
	if stage!="action":return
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
		if not holding and action_time>2.5:paint_press_here(700,560)
	else:
		task_draw()
		paint_task_hint()


var album_asking:bool=false
func delete_photo():
	if not album_asking or album_idx>=album_photos.size():return
	DirAccess.remove_absolute(album_photos[album_idx])
	gm.haptic(20)
	car.sound("08_boing_spring.wav")
	open_album(mini(album_idx,maxi(0,album_photos.size()-2)))
func open_missions(p:int=0):
	clear()
	stage="missions"
	mission_page=p
	var list=gm.get_mode_scenarios("construction" if mode==1 else "emergency")
	var per_page=10
	var pages=maxi(1,ceili(float(list.size())/per_page))
	mission_page=posmod(mission_page,pages)
	btn(26,20,96,82,"🏡","",garage.bind(mode))
	btn(420,610,160,84,"⬅","",open_missions.bind(mission_page-1),yellow)
	btn(700,610,160,84,"➡","",open_missions.bind(mission_page+1),yellow)
	for i in per_page:
		var idx=mission_page*per_page+i
		if idx>=list.size():break
		var sc=list[idx]
		var done=gm.completed_ids.has(sc.id)
		var col=mint if done else ["ffe2db","d4ecff","cffae7","fff2b9","efe6ff"][i%5]
		var bx=46+(i%5)*240
		var by=140+(i/5)*220
		btn(bx,by,224,200,sc.pic,("#%d "%int(sc.id))+sc.title,start_chosen_mission.bind(int(sc.id)),col)

func start_chosen_mission(sid:int):
	s=gm.pick_scenario_by_id(sid)
	clear()
	stage="garage"
	message="Calling {kid}! "+s.dispatch_script
	gm.haptic(18)
	pick(s.vehicle_type)

func snap_photo():
	if shot_busy:return
	shot_busy=true
	var vehicle=selected
	var slot=gm.slot
	ui.hide()
	await RenderingServer.frame_post_draw
	var img=get_viewport().get_texture().get_image()
	ui.show()
	shot_busy=false
	if not img or img.is_empty():return
	var scale_px=minf(img.get_width()/1280.0,img.get_height()/720.0)
	var corner=(Vector2(img.get_size())-Vector2(1280,720)*scale_px)/2
	img=img.get_region(Rect2i(Vector2i(corner+Vector2(4,89)*scale_px),Vector2i(Vector2(498,498)*scale_px)))
	var album_dir="user://photos/"+slot

	DirAccess.make_dir_recursive_absolute(album_dir)
	var fname=album_dir+"/%d_%s.png"%[int(Time.get_unix_time_from_system()*1000),vehicle]
	if img.save_png(fname)!=OK:return
	photo_note=1.5
	gm.haptic(25)
	VoiceManager.named("Great work, {kid}!")

func open_album(idx:int=0,asking:bool=false):
	clear()
	stage="album"
	album_photos=[]
	var folder="user://photos/"+gm.slot+"/"
	var dir=DirAccess.open(folder)
	if dir:
		dir.list_dir_begin()
		var f=dir.get_next()
		while f!="":
			if f.ends_with(".png"):album_photos.append(folder+f)
			f=dir.get_next()
	album_photos.sort()
	album_photos.reverse()
	album_idx=posmod(idx,maxi(1,album_photos.size()))
	album_tex=null
	if not album_photos.is_empty():
		var image=Image.load_from_file(album_photos[album_idx])
		if image and not image.is_empty():album_tex=ImageTexture.create_from_image(image)
	album_asking=asking and not album_photos.is_empty()
	btn(26,20,96,82,"🏡","",garage.bind(3))
	if album_asking:
		btn(910,300,300,110,"❤","Keep it",open_album.bind(album_idx),mint)
		btn(910,440,300,110,"🗑","Delete photo",delete_photo,"ffbd9a")
		return
	if not album_photos.is_empty():
		btn(1130,610,110,84,"🗑","",open_album.bind(album_idx,true),cream)
	if album_photos.size()>1:
		btn(420,610,160,84,"⬅","",open_album.bind(album_idx-1),yellow)
		btn(700,610,160,84,"➡","",open_album.bind(album_idx+1),yellow)
