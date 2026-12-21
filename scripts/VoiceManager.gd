extends Node
var player=AudioStreamPlayer.new()
var beep=AudioStreamPlayer.new()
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
	# Warm, natural broadcast presence (replaces old thin walkie-talkie EQ!)
	var eq=AudioEffectEQ6.new()
	eq.set_band_gain_db(0,-1.5)
	eq.set_band_gain_db(1,0.5)
	eq.set_band_gain_db(3,0.8)
	eq.set_band_gain_db(5,0.6)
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
func stop():
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):DisplayServer.tts_stop()
	serial+=1
	player.stop()
	beep.stop()
	MusicManager.set_duck("voice", false)
func named(template:String, fallback:String=""):
	var name_key="Captain" if GameManager.slot=="Custom" else GameManager.kid
	speak(template.replace("{kid}",name_key),fallback.replace("{kid}",name_key))
func speak(words:String, fallback:String=""):
	stop()
	if muted:return
	var path="res://voice/"+words.md5_text()+".mp3"
	if not ResourceLoader.exists(path):
		if fallback!="":
			if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
				var voices=DisplayServer.tts_get_voices_for_language("en")
				if not voices.is_empty():
					DisplayServer.tts_speak(words,voices[0])
					return
			var kid="Captain" if GameManager.slot=="Custom" else GameManager.kid
			speak(fallback.replace("{kid}",kid))
			return
		push_warning("Missing voice: "+words)
		return
	var current=serial
	MusicManager.set_duck("voice",true)
	if words.begins_with("Calling ") or words.begins_with("Roll out"):
		beep.play()
		await get_tree().create_timer(0.19).timeout
		if serial!=current:return
	player.stream=load(path)
	player.play()
