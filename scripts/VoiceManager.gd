extends Node
var player=AudioStreamPlayer.new()
var beep=AudioStreamPlayer.new()
var voice=""
var pending=""
var offline=""
var wait_time=0.0
var serial=0
var muted=false
func toggle_mute():
	muted=not muted
	stop()
	var f=FileAccess.open("user://voice_off.txt",FileAccess.WRITE)
	if f:f.store_string(str(int(muted)))
func _ready():
	muted=FileAccess.file_exists("user://voice_off.txt") and FileAccess.get_file_as_string("user://voice_off.txt")=="1"
	AudioServer.add_bus()
	var idx=AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,"Voice")
	var eq=AudioEffectEQ6.new()
	eq.set_band_gain_db(0,-6)
	eq.set_band_gain_db(3,2)
	eq.set_band_gain_db(5,-3)
	AudioServer.add_bus_effect(idx,eq)
	add_child(player)
	add_child(beep)
	player.bus="Voice"
	player.finished.connect(func(): MusicManager.set_duck("voice", false))
	var chirp=AudioStreamWAV.new()
	chirp.mix_rate=22050
	chirp.format=AudioStreamWAV.FORMAT_16_BITS
	var bytes=PackedByteArray()
	for j in 2:
		for i in 1874:
			var wave=sin(TAU*i*(980 if j==0 else 1320)/22050.0)
			bytes.append_array(PackedInt32Array([int(5100*wave*minf(1,min(i,1873-i)/85.0))]).to_byte_array().slice(0,2))
	chirp.data=bytes
	beep.stream=chirp
	set_process(false)
func stop():
	serial+=1
	player.stop()
	beep.stop()
	pending=""
	set_process(false)
	MusicManager.set_duck("voice", false)
	if voice!="":DisplayServer.tts_stop()
func named(template:String):
	speak(template.replace("{kid}",GameManager.kid),template.replace("{kid}","Captain" if GameManager.slot=="Custom" else GameManager.kid))
func speak(words:String,fallback:String=""):
	stop()
	if muted:return
	var current=serial
	MusicManager.set_duck("voice", true)
	if words.begins_with("Calling ") or words.begins_with("Roll out"):
		beep.play()
		await get_tree().create_timer(0.19).timeout
		if serial!=current:return
	pending=words
	offline=words if fallback=="" else fallback
	wait_time=0
	set_process(true)
	_process(0)
func _process(dt):
	wait_time+=dt
	if GameManager.profile.system and OS.get_name() in ["Android","Windows","macOS","iOS"] and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		if voice=="":
			var voices=DisplayServer.tts_get_voices_for_language("en")
			if voices.size()>0:voice=voices[0]
			elif wait_time<1.2:return
		if voice!="":
			DisplayServer.tts_speak(pending,voice,100,1.0,0.96)
			var cur=serial
			get_tree().create_timer(clampf(pending.length()*0.065,1.5,6.0)).timeout.connect(func():
				if serial==cur:MusicManager.set_duck("voice", false)
			)
			set_process(false)
			return
	var path="res://voice/"+offline.md5_text()+".mp3"
	if ResourceLoader.exists(path):
		player.stream=load(path)
		player.play()
	else:
		MusicManager.set_duck("voice", false)
		push_warning("Missing voice: "+pending)
	set_process(false)
