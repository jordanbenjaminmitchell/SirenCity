extends CharacterBody3D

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
var rotor=AudioStreamPlayer.new()
var signal_mode=0
var tones=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var fades=[null,null]
var channel=0
func pattern_name():
	match vehicle_type:
		"fire_truck":return ["Mechanical","Dual wail","Air blast"][signal_mode]
		"police_car":return ["Wail","Yelp","Phaser"][signal_mode]
		"ambulance":return ["Hi-lo","Sweep","Rapid"][signal_mode]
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
	fades[channel].tween_property(node,"volume_db",-13.0,0.085)
func next_signal():
	signal_mode=(signal_mode+1)%3
	if siren_active:start_signal()
	else:toggle_siren()
var bump=0.0
var kick=Vector3.ZERO
var jumping=0.0
var flight=false
var headlights=SpotLight3D.new()
func _ready():
	for node in tones:add_child(node)
	add_child(horn)
	add_child(rotor)
	horn.volume_db=-7
	rotor.volume_db=-14
	add_child(headlights)
	headlights.position=Vector3(0,1.75,1)
	headlights.rotation_degrees=Vector3(19,180,0)
	headlights.spot_range=13
	headlights.light_energy=5
	headlights.hide()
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
	jumping=0
	flight=v_type.ends_with("helicopter")
	collision_mask=0 if flight else 1
	bump=0
	kick=Vector3.ZERO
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

func _build_toy_vehicle_mesh() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.07, 1.5, 3.95)
	col.shape = box
	col.position.y = 0.8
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
	if siren_active:
		if flight:rotor.play()
		else:start_signal()
	else:
		rotor.stop()
		silence(channel)
	if not siren_active:
		light_left.visible = false
		light_right.visible = false

func play_horn() -> void:
	var i=int(GameManager.item(vehicle_type).horn)
	if i>=0 and i<GameManager.horns.size() and GameManager.unlocked(GameManager.horns[i]):
		sound(GameManager.horns[i].file)
	elif flight:sound("helicopter_horn.wav")
	elif vehicle_type=="fire_truck":sound("02_big_air_horn.wav")
	else:sound("01_classic_honk.wav")
func sound(file):
	horn.stream=load("res://audio/horns/"+file)
	horn.play()

func _physics_process(delta: float) -> void:
	var move_dir := Vector3.ZERO
	var key_input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		steering=false
	if not enabled:
		velocity=Vector3.ZERO
		return
	key_input+=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if key_input.length() > 0.1:
		move_dir = Vector3(key_input.x, 0.0, key_input.y).normalized()
	elif steering:
		var target_pos := _get_mouse_ground_position()
		var to_target := target_pos - global_position
		to_target.y = 0.0
		if to_target.length() > 1.4:
			move_dir = to_target.normalized()

	if move_dir != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, move_dir.x * max_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * max_speed, acceleration * delta)
		var target_angle := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_angle, turn_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)

	var incoming=velocity
	bump=maxf(0,bump-delta)
	velocity+=kick
	kick=kick.move_toward(Vector3.ZERO,32*delta)
	if move_and_slide() and not flight:
		for i in get_slide_collision_count():
			var normal=get_slide_collision(i).get_normal()
			normal.y=0
			normal=normal.normalized()
			var strength=-incoming.dot(normal)
			if strength>2.1 and bump<=0.04:
				kick=normal*minf(7.5,0.61*strength+1.6)
				bump=.34
				if not horn.playing:
					horn.stream=load("res://audio/pop.wav")
					horn.play()
	velocity.y=0
	if kick.length()>0:velocity=velocity.slide(kick.normalized())
	position=position.clamp(Vector3(-41,0,-41),Vector3(41,0,41))
	toys.animate(model,delta)
	if flight:
		model.position.y=5.8+0.16*sin(Time.get_ticks_msec()*0.004)
		model.rotation.x=velocity.length()/max_speed*0.18
		model.rotation.z=lerpf(model.rotation.z,clampf(-transform.basis.x.dot(velocity)*0.04,-0.25,0.25),minf(1,delta*6))
	else:
		jumping=maxf(0,jumping-delta)
		model.position.y=sin(jumping*PI)*3.2+sin(bump/.34*PI)*.48
		model.rotation.x=-sin(jumping*TAU)*0.27+sin(bump/.34*TAU)*.13
	_animate_siren_lights(delta)
	audio_player.pitch_scale=1.0+velocity.length()*.067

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

