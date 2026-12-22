extends CharacterBody3D

signal horn_honked

@export var max_speed: float = 10.5
@export var acceleration: float = 20.0
@export var friction: float = 38.0
@export var turn_speed: float = 8.5

var vehicle_type: String = "fire_truck"
var siren_active: bool = false
var flash_timer: float = 0.0
var phase: float = 0.0
var horn_timer: float = 0.0
var siren_base: float = 580.0
var siren_mod: float = 240.0
var horn_freq: float = 185.0

var model: Node3D
var toys=preload("res://scripts/Toys.gd").new()
var enabled=false
var steering=false
var light_left: OmniLight3D
var light_right: OmniLight3D
var audio_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback

var horn=AudioStreamPlayer.new()
var bump_sfx=AudioStreamPlayer.new()
var rotor=AudioStreamPlayer.new()
var horn_cache:Dictionary={}
var engine_streams:Dictionary={}
const POP_SFX=preload("res://audio/pop.wav")
const LAYER_SOLIDS:=1
const LAYER_PLAYER:=2
const LAYER_TRAFFIC:=4
const LAYER_WATER:=8
const LAYER_BOUNDS:=16
var signal_mode=0
var tones=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var fades=[null,null]
var channel=0
func pattern_name():
	match str(GameManager.get_vehicle_info(vehicle_type).get("siren_source",vehicle_type)):
		"fire_truck","fire_boat":return ["Mechanical","Dual wail","Air blast"][signal_mode]
		"police_car","police_boat":return ["Wail","Yelp","Phaser"][signal_mode]
		"ambulance","coast_guard_boat":return ["Hi-lo","Sweep","Rapid"][signal_mode]
		"mail_truck","mail_ferry":return ["Chime","Beep","Ding-dong"][signal_mode]
		_:return ["Reverse","Whoosh","Double"][signal_mode]
func silence(i):
	var node=tones[i]
	if fades[i]:fades[i].kill()
	if node.playing:
		fades[i]=create_tween()
		fades[i].tween_property(node,"volume_db",-58.0,0.095)
		fades[i].tween_callback(node.stop)
func start_signal():
	silence(channel)
	channel=1-channel
	if fades[channel]:fades[channel].kill()
	var node=tones[channel]
	node.stop()
	var info_s: Dictionary = GameManager.get_vehicle_info(vehicle_type)
	var siren_src: String = str(info_s.get("siren_source", vehicle_type))
	var sig_path: String = "res://audio/sirens/" + siren_src + str(signal_mode) + ".wav"
	if not ResourceLoader.exists(sig_path):
		sig_path = "res://audio/sirens/fire_truck" + str(signal_mode) + ".wav"
	var wav=load(sig_path).duplicate()
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wav.loop_end=roundi(wav.get_length()*wav.mix_rate)
	node.stream=wav
	node.volume_db=-50
	node.play()
	fades[channel]=create_tween()
	fades[channel].tween_property(node,"volume_db",-23.0,0.085)
func next_signal():
	signal_mode=(signal_mode+1)%3
	if siren_active:start_signal()
	else:toggle_siren()
var bank_rate=0.0
var bank=0.0
var pitch_rate=0.0
var pitch=0.0
var lift=0.0
var spring=0.0
var distance=0.0
var wheel_marks=[]
var steer_wheels=[]
var steer_angle:float=0.0
var squash:float=0.0
var squash_vel:float=0.0
var terrain_y:float=0.0
var slope_pitch:float=0.0
var slope_roll:float=0.0
var terrain_provider=null
var ground_shadow:MeshInstance3D
var bump=0.0
var engine_base_pitch=1.0
var kick=Vector3.ZERO
var wall_contact_t:float=0.0
var wall_layer:int=0          # What we last bumped: solids, traffic, water or the world edge
var wish_dir:=Vector3.ZERO    # Where the driver is asking to go
var hop_from:=Vector3.ZERO
var hop_dest:=Vector3.ZERO
var hop_t:float=0.0
# Spring over to a clear spot (used when little drivers get stuck)
func hop_to(dest:Vector3)->void:
	hop_from=position
	hop_dest=dest
	hop_t=1.0
	velocity=Vector3.ZERO
	pulse_squash(-5.0)
func clamp_to_world(p:Vector3)->Vector3:
	if dino_bounds:return p.clamp(Vector3(-376.0,0,-76.0),Vector3(-224.0,0,76.0))
	if moon_bounds:return p.clamp(Vector3(-76.0,0,-376.0),Vector3(76.0,0,-224.0))
	if is_boat:return p.clamp(Vector3(222.0,0,-78.0),Vector3(378.0,0,78.0))
	return p.clamp(Vector3(-42.5,0,-42.5),Vector3(132.5,0,132.5))
var smooth_steer:Vector3=Vector3.ZERO
var jumping=0.0
var flight=false
var is_boat:bool=false
var low_gravity:bool=false
var moon_bounds:bool=false
var dino_bounds:bool=false
var boat_drag:float=5.0
var boat_bob_amp:float=0.10
var boat_turn_speed:float=7.5
var landed=false
# Tuned by Grand Prix races, back to normal whenever a vehicle is configured
var hover_alt:float=5.8
var accel_mult:float=1.0
var jump_power:float=1.0
var wall_guard:float=0.0 # share of the speed lost to a wall bump that is given back
var crossing_slow=false
var anim_state:Dictionary={}
var headlights=SpotLight3D.new()
# Optional Twin-Stick Controls (Toddler 1-Finger Assist remains default!)
var twin_stick:bool=false
var left_touch_id:int=-1
var right_touch_id:int=-1
var left_origin:=Vector2(188.0,445.0)
var right_origin:=Vector2(1092.0,445.0)
var left_stick:=Vector2.ZERO
var right_stick:=Vector2.ZERO
var right_drift_active:bool=false
const STICK_RADIUS:float=78.0
func _ready():
	safe_margin=0.04
	wall_min_slide_angle=0.0
	for node in tones:add_child(node)
	add_child(horn)
	add_child(bump_sfx)
	add_child(rotor)
	horn.volume_db=-7
	bump_sfx.volume_db=-7
	bump_sfx.stream=load("res://audio/sfx/bump_thud.wav") if ResourceLoader.exists("res://audio/sfx/bump_thud.wav") else POP_SFX
	rotor.volume_db=-24
	for wf in ["01_classic_honk.wav","02_big_air_horn.wav","08_boing_spring.wav","18_magic_sparkle.wav","19_robot_beep.wav","20_trumpet_charge.wav","helicopter_horn.wav"]:
		horn_cache[wf]=load("res://audio/horns/"+wf)
	add_child(headlights)
	headlights.position=Vector3(0,1.75,1.6)
	headlights.rotation_degrees=Vector3(-16,180,0)
	headlights.light_color=Color("fff3c4")
	headlights.spot_range=18
	headlights.spot_angle=42
	headlights.light_energy=4.2
	headlights.hide()
	ground_shadow=toys.add_shadow(self,2.8,4.6,0.055)
	_build_toy_vehicle_mesh()
	_setup_procedural_audio()

func configure_vehicle(v_type: String) -> void:
	if siren_active:toggle_siren()
	vehicle_type = v_type
	var info: Dictionary = GameManager.get_vehicle_info(v_type)
	siren_base = float(info.get("siren_base", 580.0))
	siren_mod = float(info.get("siren_mod", 240.0))
	horn_freq = float(info.get("horn_freq", 185.0))
	if model:
		model.free()
	model=Node3D.new()
	add_child(model)
	toys.truck(model,v_type,GameManager.skin(v_type))
	toys.decorate(model,v_type)
	bank=0
	bank_rate=0
	pitch=0
	pitch_rate=0
	spring=0
	lift=0
	squash=0.0
	squash_vel=0.0
	steer_angle=0.0
	wheel_marks.clear()
	steer_wheels.clear()
	_collect_wheel_nodes(model)
	jumping=0
	flight=v_type.ends_with("helicopter") or v_type=="space_shuttle"
	is_boat=GameManager.is_boat(v_type)
	landed=false
	hover_alt=5.8
	accel_mult=1.0
	jump_power=1.0
	wall_guard=0.0
	collision_layer=0 if flight else LAYER_PLAYER
	collision_mask=LAYER_BOUNDS if flight else ((LAYER_SOLIDS|LAYER_BOUNDS) if is_boat else (LAYER_SOLIDS|LAYER_TRAFFIC|LAYER_WATER|LAYER_BOUNDS))
	model.position.y=5.8 if flight else 0.0
	model.scale=Vector3.ONE
	if is_instance_valid(ground_shadow):
		ground_shadow.scale=Vector3(3.1,1.0,4.6) if flight else Vector3(2.8,1.0,4.6)
		ground_shadow.visible=not is_boat
	bump=0
	hop_t=0.0
	kick=Vector3.ZERO
	wall_contact_t=0.0
	smooth_steer=Vector3.ZERO
	motion_mode=MOTION_MODE_FLOATING
	signal_mode=0
	rotor.stop()
	horn.stop()
	if flight:
		var f_src: String = str(info.get("siren_source", v_type))
		var f_path: String = "res://audio/sirens/" + f_src + "_siren.wav"
		if not ResourceLoader.exists(f_path):
			f_path = "res://audio/sirens/helicopter_siren.wav"
		var stream=load(f_path).duplicate()
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=stream.get_length()*stream.mix_rate
		rotor.stream=stream
	var base_spd:float=13.0 if GameManager.slot=="Liam" else 10.5
	if is_boat:
		max_speed=base_spd*float(info.get("speed_mult",1.0))
		boat_turn_speed=float(info.get("turn_speed",7.5))
		boat_drag=float(info.get("drag",5.2))
		boat_bob_amp=float(info.get("bob_amp",0.10))
		engine_base_pitch=float(info.get("pitch_scale",0.90))
	else:
		max_speed=base_spd
		if flight:engine_base_pitch=0.72
		elif v_type in ["bulldozer","excavator","dump_truck","crane"]:engine_base_pitch=0.78
		elif v_type in ["police_car","ambulance"]:engine_base_pitch=1.08
		else:engine_base_pitch=0.92
	_select_engine_loop(v_type)
	if is_instance_valid(light_left) and is_instance_valid(light_right):
		if v_type in ["mail_truck","tow_truck","crane","excavator","bulldozer","dump_truck","skycrane_helicopter","tug_boat","hovercraft","mail_ferry"]:
			light_left.light_color=Color(1.0,0.72,0.12)
			light_right.light_color=Color(1.0,0.88,0.35)
		elif v_type in ["fire_truck","fire_helicopter","ambulance","medevac_helicopter","fire_boat","coast_guard_boat"]:
			light_left.light_color=Color(1.0,0.16,0.16)
			light_right.light_color=Color(1.0,0.96,0.88)
		else:
			light_left.light_color=Color(1.0,0.15,0.15)
			light_right.light_color=Color(0.15,0.45,1.0)

func _build_toy_vehicle_mesh() -> void:
	var col := CollisionShape3D.new()
	# Rounded ends let the bumpers skim corners while retaining body length.
	var body := CapsuleShape3D.new()
	body.radius = 0.98
	body.height = 3.9
	col.shape = body
	col.rotation.x = PI / 2
	col.position.y = 0.98
	add_child(col)

	# Roof Siren Lights
	light_left = OmniLight3D.new()
	light_left.light_color = Color(1.0, 0.15, 0.15)
	light_left.light_energy = 4.0
	light_left.omni_range = 8.0
	light_left.position = Vector3(-0.45, 2.0, 0.6)
	light_left.visible = false
	add_child(light_left)

	light_right = OmniLight3D.new()
	light_right.light_color = Color(0.15, 0.45, 1.0)
	light_right.light_energy = 4.0
	light_right.omni_range = 8.0
	light_right.position = Vector3(0.45, 2.0, 0.6)
	light_right.visible = false
	add_child(light_right)

func _load_loop_wav(path:String)->AudioStream:
	if engine_streams.has(path):
		return engine_streams[path]
	if not ResourceLoader.exists(path):
		return null
	var st=load(path)
	if st is AudioStreamWAV:
		st=st.duplicate()
		st.loop_mode=AudioStreamWAV.LOOP_FORWARD
		st.loop_end=roundi(st.get_length()*st.mix_rate)
	engine_streams[path]=st
	return st

func _select_engine_loop(v_type:String)->void:
	if not is_instance_valid(audio_player):
		return
	var path:String="res://audio/sfx/engine_truck.wav"
	if v_type=="hovercraft":
		path="res://audio/sfx/engine_hover.wav"
	elif GameManager.is_boat(v_type):
		path="res://audio/sfx/engine_boat.wav"
	elif v_type in ["police_car","ambulance","mail_truck"]:
		path="res://audio/sfx/engine_car.wav"
	var st:AudioStream=_load_loop_wav(path)
	if st!=null and audio_player.stream!=st:
		var vol:float=audio_player.volume_db
		audio_player.stream=st
		audio_player.volume_db=vol
		audio_player.play()
	if is_instance_valid(bump_sfx):
		var bpath:String="res://audio/sfx/water_splash.wav" if GameManager.is_boat(v_type) else "res://audio/sfx/bump_thud.wav"
		if ResourceLoader.exists(bpath):
			bump_sfx.stream=load(bpath)

func _setup_procedural_audio() -> void:
	audio_player=AudioStreamPlayer.new()
	add_child(audio_player)
	var st:AudioStream=_load_loop_wav("res://audio/sfx/engine_truck.wav")
	if st!=null:
		audio_player.stream=st
	else:
		var sample=AudioStreamWAV.new()
		sample.format=AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate=22050
		var data=PackedByteArray()
		data.resize(44100)
		for i in 22050:
			var p=TAU*i/22050.0
			data.encode_s16(2*i,int((sin(p*55)+.43*sin(p*110)+.25*sin(p*165))*(1+.14*sin(p*11))*2380))
		sample.data=data
		sample.loop_mode=AudioStreamWAV.LOOP_FORWARD
		sample.loop_end=22050
		audio_player.stream=sample
	audio_player.volume_db=-80
	audio_player.play()

func reset_sticks()->void:
	left_touch_id=-1
	right_touch_id=-1
	left_origin=Vector2(188.0,445.0)
	right_origin=Vector2(1092.0,445.0)
	left_stick=Vector2.ZERO
	right_stick=Vector2.ZERO
	right_drift_active=false

func _to_hud_pos(screen_pos:Vector2)->Vector2:
	var vp:Vector2=get_viewport().get_visible_rect().size
	if vp.x<=1.0 or vp.y<=1.0:
		return screen_pos
	return Vector2(screen_pos.x*(1280.0/vp.x),screen_pos.y*(720.0/vp.y))

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if twin_stick:
		if event is InputEventScreenTouch:
			var hp:Vector2=_to_hud_pos(event.position)
			if event.pressed:
				if hp.x<640.0 and left_touch_id==-1:
					left_touch_id=event.index
					left_origin=Vector2(clampf(hp.x,110.0,360.0),clampf(hp.y,250.0,520.0))
					left_stick=Vector2.ZERO
					steering=true
				elif hp.x>=640.0 and right_touch_id==-1:
					right_touch_id=event.index
					right_origin=Vector2(clampf(hp.x,920.0,1170.0),clampf(hp.y,250.0,520.0))
					right_stick=Vector2.ZERO
					right_drift_active=true
			else:
				if event.index==left_touch_id:
					left_touch_id=-1
					left_stick=Vector2.ZERO
					left_origin=Vector2(188.0,445.0)
					steering=(right_touch_id!=-1)
				elif event.index==right_touch_id:
					right_touch_id=-1
					right_stick=Vector2.ZERO
					right_origin=Vector2(1092.0,445.0)
					right_drift_active=false
					steering=(left_touch_id!=-1)
		elif event is InputEventScreenDrag:
			var hp:Vector2=_to_hud_pos(event.position)
			if event.index==left_touch_id:
				var dv:Vector2=hp-left_origin
				var mag:float=minf(dv.length(),STICK_RADIUS)
				left_stick=(dv.normalized()*(mag/STICK_RADIUS)) if dv.length()>2.0 else Vector2.ZERO
			elif event.index==right_touch_id:
				var dv:Vector2=hp-right_origin
				var mag:float=minf(dv.length(),STICK_RADIUS)
				right_stick=(dv.normalized()*(mag/STICK_RADIUS)) if dv.length()>2.0 else Vector2.ZERO
				right_drift_active=true
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
			var hp:Vector2=_to_hud_pos(event.position)
			if event.pressed:
				if hp.x<640.0:
					left_touch_id=99
					left_origin=Vector2(clampf(hp.x,110.0,360.0),clampf(hp.y,250.0,520.0))
					left_stick=Vector2.ZERO
					steering=true
				else:
					right_touch_id=99
					right_origin=Vector2(clampf(hp.x,920.0,1170.0),clampf(hp.y,250.0,520.0))
					right_stick=Vector2.ZERO
					right_drift_active=true
			else:
				if left_touch_id==99:
					left_touch_id=-1
					left_stick=Vector2.ZERO
					left_origin=Vector2(188.0,445.0)
				if right_touch_id==99:
					right_touch_id=-1
					right_stick=Vector2.ZERO
					right_origin=Vector2(1092.0,445.0)
					right_drift_active=false
				steering=(left_touch_id!=-1 or right_touch_id!=-1)
		elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION and (left_touch_id==99 or right_touch_id==99):
			var hp:Vector2=_to_hud_pos(event.position)
			if left_touch_id==99:
				var dv:Vector2=hp-left_origin
				var mag:float=minf(dv.length(),STICK_RADIUS)
				left_stick=(dv.normalized()*(mag/STICK_RADIUS)) if dv.length()>2.0 else Vector2.ZERO
			elif right_touch_id==99:
				var dv:Vector2=hp-right_origin
				var mag:float=minf(dv.length(),STICK_RADIUS)
				right_stick=(dv.normalized()*(mag/STICK_RADIUS)) if dv.length()>2.0 else Vector2.ZERO
				right_drift_active=true
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		steering=event.pressed
	if event.is_action_pressed("toggle_siren"):
		toggle_siren()
	elif event.is_action_pressed("honk_horn"):
		play_horn()

func toggle_siren() -> void:
	siren_active = not siren_active
	MusicManager.set_duck("siren", siren_active)
	GameManager.haptic(18)
	if siren_active:
		if flight:rotor.play()
		else:start_signal()
	else:
		rotor.stop()
		silence(channel)
	if not siren_active:
		light_left.visible = false
		light_right.visible = false

func _collect_wheel_nodes(node:Node)->void:
	for ch in node.get_children():
		if ch.has_meta("steer_wheel"):
			steer_wheels.append(ch)
		if ch.has_meta("hub"):
			var side_sign:float=float(ch.get_meta("hub_side",signf(ch.position.x)))
			if side_sign==0.0:side_sign=1.0
			toys.part(ch,Vector3(.455*side_sign,.14,0),Vector3(.13,.15,.51),"344561")
			wheel_marks.append(ch)
		_collect_wheel_nodes(ch)

func pulse_squash(impulse:float)->void:
	squash_vel+=impulse

func play_horn() -> void:
	GameManager.haptic(22)
	pulse_squash(-3.2)
	var i=int(GameManager.item(vehicle_type).horn)
	if i>=0 and i<GameManager.horns.size() and GameManager.unlocked(GameManager.horns[i]):
		sound(GameManager.horns[i].file)
	elif flight:sound("helicopter_horn.wav")
	elif is_boat:sound(str(GameManager.get_vehicle_info(vehicle_type).get("horn_file","02_big_air_horn.wav")))
	elif vehicle_type=="fire_truck":sound("02_big_air_horn.wav")
	else:sound("01_classic_honk.wav")
	horn_honked.emit()
func sound(file):
	if not horn_cache.has(file):
		horn_cache[file]=load("res://audio/horns/"+file)
	horn.stream=horn_cache[file]
	horn.play()

func _physics_process(delta: float) -> void:
	var move_dir := Vector3.ZERO
	var old_speed=velocity.length()
	var power=1.0
	var key_input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if not twin_stick and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		steering=false
	wish_dir=Vector3.ZERO
	if not enabled:
		velocity=Vector3.ZERO
		reset_sticks()
		return
	if hop_t>0.0:
		hop_t=maxf(0.0,hop_t-delta*1.7)
		position=hop_from.lerp(hop_dest,smoothstep(0.0,1.0,1.0-hop_t))
		if not is_boat and terrain_provider!=null and terrain_provider.has_method("get_ground_height"):
			terrain_y=lerpf(terrain_y,float(terrain_provider.get_ground_height(position.x,position.z)),1.0-exp(-delta*16.0))
		model.position.y=terrain_y+sin(hop_t*PI)*4.4
		if is_instance_valid(ground_shadow):ground_shadow.position.y=terrain_y+0.055
		velocity=Vector3.ZERO
		if hop_t==0.0:pulse_squash(5.0)
		return
	key_input+=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if key_input.length() > 0.1:
		move_dir = Vector3(key_input.x, 0.0, key_input.y).normalized()
		smooth_steer = move_dir
	elif twin_stick and left_stick.length() > 0.12:
		var raw_s := Vector3(left_stick.x, 0.0, left_stick.y).normalized()
		power = clampf(left_stick.length(), 0.25, 1.0)
		smooth_steer = raw_s if smooth_steer.length_squared() < 0.01 else smooth_steer.lerp(raw_s, 1.0 - exp(-delta * 18.0))
		move_dir = smooth_steer.normalized()
	elif not twin_stick and steering:
		var target_pos := _get_mouse_ground_position()
		var to_target := target_pos - global_position
		to_target.y = 0.0
		var dist_t: float = to_target.length()
		if dist_t > 0.9:
			power = smoothstep(0.9, 5.0, dist_t)
			var raw_dir: Vector3 = to_target / dist_t
			if smooth_steer.length_squared() < 0.01:
				smooth_steer = raw_dir
			else:
				smooth_steer = smooth_steer.lerp(raw_dir, 1.0 - exp(-delta * 16.0))
			if smooth_steer.length_squared() > 0.01:
				move_dir = smooth_steer.normalized()
	else:
		smooth_steer = Vector3.ZERO

	wish_dir=move_dir*power
	var target_steer:float=0.0
	if move_dir != Vector3.ZERO:
		var speed_cap=minf(max_speed,3.2) if (crossing_slow and not flight and not is_boat) else max_speed
		var desired=move_dir*speed_cap*power
		var response=4.4 if flight else (boat_drag if is_boat else 7.6)
		velocity=velocity.lerp(desired,1-exp(-response*accel_mult*delta))
		var target_angle=atan2(move_dir.x,move_dir.z)
		target_steer=clampf(angle_difference(rotation.y,target_angle)*1.4,-0.44,0.44)
		var eff_turn:float=(boat_turn_speed if is_boat else turn_speed)*(1.28 if (twin_stick and right_drift_active) else 1.0)
		var new_yaw=lerp_angle(rotation.y,target_angle,1-exp(-eff_turn*delta))
		if flight:
			rotation.y=new_yaw
		else:
			_apply_safe_yaw(new_yaw)
	else:
		var stop_drag:float=5.0 if flight else (boat_drag*0.72 if is_boat else 10.8)
		velocity=velocity.lerp(Vector3.ZERO,1-exp(-delta*stop_drag))
		if velocity.length()<.08:velocity=Vector3.ZERO
	steer_angle=lerpf(steer_angle,target_steer,1.0-exp(-delta*14.0))
	for sw in steer_wheels:
		if is_instance_valid(sw):sw.rotation.y=steer_angle

	var incoming=velocity
	bump=maxf(0,bump-delta)
	wall_contact_t=maxf(0.0,wall_contact_t-delta)
	if wall_contact_t<=0.0:wall_layer=0
	# Apply the rebound once. Steering and drag take over on subsequent ticks.
	velocity+=kick
	velocity.y=0
	kick=Vector3.ZERO
	if move_and_slide() and not flight:
		var best_normal:=Vector3.ZERO
		var max_strength:=0.0
		for i in get_slide_collision_count():
			var normal=get_slide_collision(i).get_normal()
			normal.y=0
			if normal.length_squared()<0.0001:continue
			normal=normal.normalized()
			var strength=-incoming.dot(normal)
			if strength>max_strength:
				max_strength=strength
				best_normal=normal
				var hit_body=get_slide_collision(i).get_collider()
				wall_layer=hit_body.collision_layer if hit_body is CollisionObject3D else 0
			if velocity.dot(normal)<0.0:
				velocity=velocity.slide(normal)
		if max_strength>3.6 and bump<=0.04 and wall_contact_t<=0.0 and best_normal!=Vector3.ZERO:
			kick=best_normal*minf(2.6,0.2*max_strength)*(1.0-wall_guard)
			if wall_guard>0.0 and velocity.length()>0.3:
				velocity=velocity.normalized()*lerpf(velocity.length(),incoming.length(),wall_guard)
			bump=.26
			spring=minf(4.5,max_strength*.42)
			pitch_rate=-1.15
			pulse_squash(3.4)
			GameManager.haptic(24)
			if not bump_sfx.playing:
				bump_sfx.play()
		if best_normal!=Vector3.ZERO:
			wall_contact_t=0.35
		# Kid-friendly corner-slide assist: gently glide around building corners when snagged
		if move_dir!=Vector3.ZERO and best_normal!=Vector3.ZERO and velocity.length()<max_speed*0.42:
			var align:=absf(move_dir.dot(best_normal))
			if align>0.30 and align<0.93:
				_corner_glide_assist(move_dir,best_normal,delta)
	velocity.y=0
	var clamped:Vector3=clamp_to_world(position)
	if clamped.x!=position.x:velocity.x=0.0
	if clamped.z!=position.z:velocity.z=0.0
	position=clamped
	var spd=velocity.length()
	anim_state["idle"]=spd<0.25 and not flight
	anim_state["speed"]=spd
	anim_state["siren"]=siren_active
	anim_state["landed"]=landed
	toys.animate(model,delta,anim_state)
	distance+=spd*delta
	for hub in wheel_marks:hub.rotation.x=distance/.48
	var target_gy:float=0.0
	var ground_n:Vector3=Vector3.UP
	if not is_boat and terrain_provider!=null and terrain_provider.has_method("get_ground_height"):
		target_gy=float(terrain_provider.get_ground_height(position.x,position.z))
		ground_n=terrain_provider.get_ground_normal(position.x,position.z)
	terrain_y=lerpf(terrain_y,target_gy,1.0-exp(-delta*16.0))
	var fwd_v:Vector3=transform.basis.z
	var right_v:Vector3=transform.basis.x
	var tgt_sp:float=0.0 if (flight or is_boat or jumping>0.0) else asin(clampf(fwd_v.dot(ground_n),-0.42,0.42))
	var tgt_sr:float=0.0 if (flight or is_boat or jumping>0.0) else asin(clampf(-right_v.dot(ground_n),-0.35,0.35))
	slope_pitch=lerpf(slope_pitch,tgt_sp,1.0-exp(-delta*14.0))
	slope_roll=lerpf(slope_roll,tgt_sr,1.0-exp(-delta*14.0))
	var target_bank=clampf(-transform.basis.x.dot(velocity)*(.033 if flight else (.036 if is_boat else .021)),-.26,.26)
	bank_rate+=((target_bank-bank)*128-16*bank_rate)*delta
	bank+=bank_rate*delta
	var wave_t:float=Time.get_ticks_msec()*0.001
	var wave_roll:float=sin(wave_t*2.1+position.z*0.11)*0.045 if is_boat else 0.0
	model.rotation.z=0.0 if (flight and landed) else (slope_roll+bank+wave_roll)
	var wanted_pitch=spd/max_speed*.21 if flight else (-spd/max_speed*.13 if is_boat else clampf((spd-old_speed)*.14,-.11,.09))
	pitch_rate+=((wanted_pitch-pitch)*145-17*pitch_rate)*delta
	pitch+=pitch_rate*delta
	if flight:
		var target_alt:=terrain_y+0.25 if landed else (maxf(0.0,terrain_y)+hover_alt+.19*sin(Time.get_ticks_msec()*.0032))
		model.position.y=lerpf(model.position.y,target_alt,1.0-exp(-delta*6.5))
		model.rotation.x=0.0 if landed else pitch
	elif is_boat:
		var wave_bob:float=sin(wave_t*2.7+position.x*0.14)*boat_bob_amp
		model.position.y=0.08+wave_bob+minf(0.14,spd*0.01)
		model.rotation.x=pitch+cos(wave_t*2.2+position.x*0.12)*0.035
	else:
		var before=jumping
		var grav_decay:float=0.42 if low_gravity else 1.0
		jumping=maxf(0,jumping-delta*grav_decay)
		if before>0 and jumping==0:
			spring=-2.1
			pulse_squash(5.2)
		spring+=(-132*lift-11*spring)*delta
		lift+=spring*delta
		var idle_bob:=sin(Time.get_ticks_msec()*0.007)*0.022 if spd<0.25 else 0.0
		var jump_h:float=(23.0 if low_gravity else 12.0)*jump_power*jumping*(1-jumping)
		model.position.y=terrain_y+jump_h+maxf(-.075,lift)+sin(distance*1.76)*.033*minf(1,spd/6)+idle_bob
		model.rotation.x=slope_pitch+pitch-sin(jumping*TAU)*.19
	# Critically damped squash-and-stretch spring for silky toy-vehicle feel
	squash_vel+=(-180.0*squash-19.0*squash_vel)*delta
	squash=clampf(squash+squash_vel*delta,-0.25,0.28)
	model.scale=Vector3(1.0+squash*0.16,1.0-squash*0.24,1.0+squash*0.16)
	# Dynamic ground shadow hugs hills, bridges & ramps and scales with jump/altitude!
	if is_instance_valid(ground_shadow):
		var alt:float=maxf(0.0,model.position.y-terrain_y)
		var sh_scale:float=clampf(1.0-alt*0.07,0.52,1.0)
		ground_shadow.position.y=terrain_y+0.055
		ground_shadow.rotation.x=0.0 if flight else slope_pitch
		ground_shadow.rotation.z=0.0 if flight else slope_roll
		ground_shadow.scale=Vector3(2.8*sh_scale,1.0,4.6*sh_scale)
	_animate_siren_lights(delta)
	audio_player.pitch_scale=lerpf(audio_player.pitch_scale,engine_base_pitch+velocity.length()*.062,1-exp(-delta*7))

func _corner_glide_assist(move_dir: Vector3, wall_normal: Vector3, delta: float) -> void:
	if not is_inside_tree():
		return
	var tangent := Vector3(-wall_normal.z, 0.0, wall_normal.x)
	if tangent.dot(move_dir) < 0.0:
		tangent = -tangent
	var probe_pos := global_transform.origin + tangent * 1.45 + move_dir * 0.9
	var params := PhysicsTestMotionParameters3D.new()
	params.from = Transform3D(global_transform.basis, probe_pos)
	params.motion = Vector3.ZERO
	params.margin = safe_margin
	params.recovery_as_collision = true
	if not PhysicsServer3D.body_test_motion(get_rid(), params, PhysicsTestMotionResult3D.new()):
		velocity += tangent * (16.0 * delta)

func _apply_safe_yaw(new_yaw: float) -> void:
	var old_yaw := rotation.y
	if absf(angle_difference(old_yaw, new_yaw)) <= 0.0005:
		rotation.y = new_yaw
		return
	rotation.y = new_yaw
	if not is_inside_tree():
		return
	var params := PhysicsTestMotionParameters3D.new()
	params.from = global_transform
	params.motion = Vector3.ZERO
	params.margin = safe_margin
	params.recovery_as_collision = true
	var res := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(get_rid(), params, res):
		var push := res.get_travel()
		push.y = 0.0
		if push.length() <= 0.65:
			# Smoothly nudge away from wall while keeping the turn responsive (never locks yaw!)
			position += push
		else:
			rotation.y = lerp_angle(old_yaw, new_yaw, 0.25)

func _get_mouse_ground_position() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return global_position
	var mouse_pos := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mouse_pos)
	var dir := cam.project_ray_normal(mouse_pos)
	if abs(dir.y) > 0.001:
		var t := -from.y / dir.y
		return from + dir * t
	return global_position

func _animate_siren_lights(delta: float) -> void:
	if not siren_active:
		return
	flash_timer += delta
	if flash_timer >= 0.18:
		flash_timer = 0.0
		light_left.visible = not light_left.visible
		light_right.visible = not light_left.visible

