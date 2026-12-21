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
	match vehicle_type:
		"fire_truck":return ["Mechanical","Dual wail","Air blast"][signal_mode]
		"police_car":return ["Wail","Yelp","Phaser"][signal_mode]
		"ambulance":return ["Hi-lo","Sweep","Rapid"][signal_mode]
		"mail_truck":return ["Chime","Beep","Ding-dong"][signal_mode]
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
	var wav=load("res://audio/sirens/"+vehicle_type+str(signal_mode)+".wav").duplicate()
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
var ground_shadow:MeshInstance3D
var bump=0.0
var engine_base_pitch=1.0
var kick=Vector3.ZERO
var wall_contact_t:float=0.0
var smooth_steer:Vector3=Vector3.ZERO
var jumping=0.0
var flight=false
var landed=false
var crossing_slow=false
var anim_state:Dictionary={}
var headlights=SpotLight3D.new()
func _ready():
	safe_margin=0.04
	wall_min_slide_angle=0.0
	for node in tones:add_child(node)
	add_child(horn)
	add_child(bump_sfx)
	add_child(rotor)
	horn.volume_db=-7
	bump_sfx.volume_db=-7
	bump_sfx.stream=POP_SFX
	rotor.volume_db=-24
	for wf in ["01_classic_honk.wav","02_big_air_horn.wav","08_boing_spring.wav","18_magic_sparkle.wav","19_robot_beep.wav","20_trumpet_charge.wav","helicopter_horn.wav"]:
		horn_cache[wf]=load("res://audio/horns/"+wf)
	add_child(headlights)
	headlights.position=Vector3(0,1.75,1)
	headlights.rotation_degrees=Vector3(19,180,0)
	headlights.spot_range=13
	headlights.light_energy=5
	headlights.hide()
	ground_shadow=toys.add_shadow(self,2.8,4.6,0.055)
	_build_toy_vehicle_mesh()
	_setup_procedural_audio()

func configure_vehicle(v_type: String) -> void:
	if siren_active:toggle_siren()
	vehicle_type = v_type
	var info: Dictionary = GameManager.VEHICLE_CATALOG.get(v_type, GameManager.VEHICLE_CATALOG["fire_truck"])
	siren_base = info["siren_base"]
	siren_mod = info["siren_mod"]
	horn_freq = info["horn_freq"]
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
	flight=v_type.ends_with("helicopter")
	landed=false
	collision_layer=0 if flight else LAYER_PLAYER
	collision_mask=LAYER_BOUNDS if flight else (LAYER_SOLIDS|LAYER_TRAFFIC|LAYER_WATER|LAYER_BOUNDS)
	model.position.y=5.8 if flight else 0.0
	model.scale=Vector3.ONE
	if is_instance_valid(ground_shadow):
		ground_shadow.scale=Vector3(3.1,1.0,4.6) if flight else Vector3(2.8,1.0,4.6)
	bump=0
	kick=Vector3.ZERO
	wall_contact_t=0.0
	smooth_steer=Vector3.ZERO
	motion_mode=MOTION_MODE_FLOATING
	signal_mode=0
	rotor.stop()
	horn.stop()
	if flight:
		var stream=load("res://audio/sirens/"+v_type+"_siren.wav").duplicate()
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=stream.get_length()*stream.mix_rate
		rotor.stream=stream
	max_speed=13.0 if GameManager.slot=="Liam" else 10.5
	if flight:engine_base_pitch=0.72
	elif v_type in ["bulldozer","excavator","dump_truck","crane"]:engine_base_pitch=0.78
	elif v_type in ["police_car","ambulance"]:engine_base_pitch=1.08
	else:engine_base_pitch=0.92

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

func _setup_procedural_audio() -> void:
	audio_player=AudioStreamPlayer.new()
	add_child(audio_player)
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

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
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
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		steering=false
	if not enabled:
		velocity=Vector3.ZERO
		return
	key_input+=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if key_input.length() > 0.1:
		move_dir = Vector3(key_input.x, 0.0, key_input.y).normalized()
		smooth_steer = move_dir
	elif steering:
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

	var target_steer:float=0.0
	if move_dir != Vector3.ZERO:
		var speed_cap=minf(max_speed,3.2) if (crossing_slow and not flight) else max_speed
		var desired=move_dir*speed_cap*power
		var response=4.4 if flight else 7.6
		velocity=velocity.lerp(desired,1-exp(-response*delta))
		var target_angle=atan2(move_dir.x,move_dir.z)
		target_steer=clampf(angle_difference(rotation.y,target_angle)*1.4,-0.44,0.44)
		var new_yaw=lerp_angle(rotation.y,target_angle,1-exp(-turn_speed*delta))
		if flight:
			rotation.y=new_yaw
		else:
			_apply_safe_yaw(new_yaw)
	else:
		velocity=velocity.lerp(Vector3.ZERO,1-exp(-delta*(5.0 if flight else 10.8)))
		if velocity.length()<.08:velocity=Vector3.ZERO
	steer_angle=lerpf(steer_angle,target_steer,1.0-exp(-delta*14.0))
	for sw in steer_wheels:
		if is_instance_valid(sw):sw.rotation.y=steer_angle

	var incoming=velocity
	bump=maxf(0,bump-delta)
	wall_contact_t=maxf(0.0,wall_contact_t-delta)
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
			if velocity.dot(normal)<0.0:
				velocity=velocity.slide(normal)
		if max_strength>3.6 and bump<=0.04 and wall_contact_t<=0.0 and best_normal!=Vector3.ZERO:
			kick=best_normal*minf(2.6,0.2*max_strength)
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
	var clamped:=position.clamp(Vector3(-132.5,0,-132.5),Vector3(132.5,0,132.5))
	if clamped.x!=position.x:velocity.x=0.0
	if clamped.z!=position.z:velocity.z=0.0
	position=clamped
	var spd=velocity.length()
	anim_state["idle"]=spd<0.25 and not flight
	toys.animate(model,delta,anim_state)
	distance+=spd*delta
	for hub in wheel_marks:hub.rotation.x=distance/.48
	var target_bank=clampf(-transform.basis.x.dot(velocity)*(.033 if flight else .021),-.22,.22)
	bank_rate+=((target_bank-bank)*128-16*bank_rate)*delta
	bank+=bank_rate*delta
	model.rotation.z=0.0 if (flight and landed) else bank
	var wanted_pitch=spd/max_speed*.21 if flight else clampf((spd-old_speed)*.14,-.11,.09)
	pitch_rate+=((wanted_pitch-pitch)*145-17*pitch_rate)*delta
	pitch+=pitch_rate*delta
	if flight:
		var target_alt:=0.25 if landed else (5.8+.19*sin(Time.get_ticks_msec()*.0032))
		model.position.y=lerpf(model.position.y,target_alt,1.0-exp(-delta*6.5))
		model.rotation.x=0.0 if landed else pitch
	else:
		var before=jumping
		jumping=maxf(0,jumping-delta)
		if before>0 and jumping==0:
			spring=-2.1
			pulse_squash(5.2)
		spring+=(-132*lift-11*spring)*delta
		lift+=spring*delta
		var idle_bob:=sin(Time.get_ticks_msec()*0.007)*0.022 if spd<0.25 else 0.0
		model.position.y=12*jumping*(1-jumping)+maxf(-.075,lift)+sin(distance*1.76)*.033*minf(1,spd/6)+idle_bob
		model.rotation.x=pitch-sin(jumping*TAU)*.19
	# Critically damped squash-and-stretch spring for silky toy-vehicle feel
	squash_vel+=(-180.0*squash-19.0*squash_vel)*delta
	squash=clampf(squash+squash_vel*delta,-0.25,0.28)
	model.scale=Vector3(1.0+squash*0.16,1.0-squash*0.24,1.0+squash*0.16)
	# Dynamic ground shadow scales with jump height / helicopter altitude
	if is_instance_valid(ground_shadow):
		var alt:float=maxf(0.0,model.position.y)
		var sh_scale:float=clampf(1.0-alt*0.07,0.52,1.0)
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

