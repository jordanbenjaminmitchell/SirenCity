extends Node

signal scenario_loaded(scenario: Dictionary)
signal vehicle_selected(vehicle_type: String)
signal mission_completed(stars: int)

var all_scenarios: Array = []
var current_mode: String = "emergency" # "emergency" or "construction"
var current_scenario: Dictionary = {}
var completed_ids: Array = []
var total_stars: int = 0

const VEHICLE_CATALOG := {
	"fire_truck": {"name": "Fire Truck", "color": Color(0.92, 0.16, 0.16), "siren_base": 580.0, "siren_mod": 240.0, "horn_freq": 185.0},
	"police_car": {"name": "Police Car", "color": Color(0.14, 0.34, 0.85), "siren_base": 720.0, "siren_mod": 320.0, "horn_freq": 340.0},
	"ambulance": {"name": "Ambulance", "color": Color(0.96, 0.96, 0.98), "siren_base": 620.0, "siren_mod": 190.0, "horn_freq": 260.0},
	"mail_truck": {"name": "Mail Truck", "color": Color(0.18, 0.42, 0.85), "siren_base": 520.0, "siren_mod": 110.0, "horn_freq": 185.0},
	"tow_truck": {"name": "Tow Truck", "color": Color(0.95, 0.68, 0.12), "siren_base": 440.0, "siren_mod": 90.0, "horn_freq": 150.0},
	"excavator": {"name": "Excavator", "color": Color(0.96, 0.76, 0.08), "siren_base": 420.0, "siren_mod": 60.0, "horn_freq": 140.0},
	"bulldozer": {"name": "Bulldozer", "color": Color(0.92, 0.56, 0.08), "siren_base": 390.0, "siren_mod": 50.0, "horn_freq": 130.0},
	"dump_truck": {"name": "Dump Truck", "color": Color(0.88, 0.42, 0.10), "siren_base": 410.0, "siren_mod": 55.0, "horn_freq": 125.0},
	"crane": {"name": "Crane", "color": Color(0.95, 0.82, 0.14), "siren_base": 460.0, "siren_mod": 70.0, "horn_freq": 165.0},

"fire_helicopter":     {"name": "Fire Chopper",    "color": Color(0.92, 0.18, 0.18), "siren_base": 540.0, "siren_mod": 180.0, "horn_freq": 240.0},
"police_helicopter":   {"name": "Police Chopper",  "color": Color(0.14, 0.34, 0.85), "siren_base": 720.0, "siren_mod": 260.0, "horn_freq": 320.0},
"medevac_helicopter":  {"name": "Med Chopper",     "color": Color(0.96, 0.96, 0.98), "siren_base": 620.0, "siren_mod": 160.0, "horn_freq": 280.0},
"sar_helicopter":      {"name": "Rescue Chopper",  "color": Color(0.98, 0.45, 0.10), "siren_base": 660.0, "siren_mod": 140.0, "horn_freq": 300.0},
"skycrane_helicopter": {"name": "Skycrane",        "color": Color(0.96, 0.78, 0.10), "siren_base": 460.0, "siren_mod": 80.0,  "horn_freq": 170.0},
 "helicopter":{"name":"Airlift","siren_base":450,"siren_mod":90,"horn_freq":260},
}

# Milestone 10: 6 Bespoke Playable Rescue Boats (each with unique handling & water mini-game!)
const BOAT_CATALOG := {
	"fire_boat": {
		"name": "Fireboat", "color": Color(0.92, 0.16, 0.16),
		"siren_base": 580.0, "siren_mod": 240.0, "horn_freq": 150.0,
		"siren_source": "fire_truck", "horn_file": "02_big_air_horn.wav",
		"speed_mult": 0.98, "turn_speed": 6.4, "drag": 4.8, "bob_amp": 0.11, "pitch_scale": 0.84,
		"job": "fire", "tagline": "Twin Water Cannons!"
	},
	"police_boat": {
		"name": "Police Boat", "color": Color(0.11, 0.24, 0.62),
		"siren_base": 720.0, "siren_mod": 320.0, "horn_freq": 320.0,
		"siren_source": "police_car", "horn_file": "01_classic_honk.wav",
		"speed_mult": 1.30, "turn_speed": 9.8, "drag": 6.2, "bob_amp": 0.09, "pitch_scale": 1.18,
		"job": "patrol", "tagline": "Turbo Interceptor!"
	},
	"coast_guard_boat": {
		"name": "Coast Guard", "color": Color(0.98, 0.42, 0.14),
		"siren_base": 620.0, "siren_mod": 190.0, "horn_freq": 240.0,
		"siren_source": "ambulance", "horn_file": "02_big_air_horn.wav",
		"speed_mult": 1.15, "turn_speed": 8.2, "drag": 5.4, "bob_amp": 0.14, "pitch_scale": 1.02,
		"job": "ring", "tagline": "Life-Ring Rescuer!"
	},
	"tug_boat": {
		"name": "Tugboat", "color": Color(0.96, 0.72, 0.12),
		"siren_base": 440.0, "siren_mod": 90.0, "horn_freq": 125.0,
		"siren_source": "tow_truck", "horn_file": "02_big_air_horn.wav",
		"speed_mult": 0.88, "turn_speed": 5.8, "drag": 6.8, "bob_amp": 0.08, "pitch_scale": 0.72,
		"job": "tow", "tagline": "Mighty Harbor Tow!"
	},
	"hovercraft": {
		"name": "Hovercraft", "color": Color(0.16, 0.78, 0.78),
		"siren_base": 520.0, "siren_mod": 140.0, "horn_freq": 280.0,
		"siren_source": "mail_truck", "horn_file": "19_robot_beep.wav",
		"speed_mult": 1.24, "turn_speed": 7.4, "drag": 2.6, "bob_amp": 0.06, "pitch_scale": 1.12,
		"job": "slalom", "tagline": "Air-Cushion Drift!"
	},
	"mail_ferry": {
		"name": "Mail Ferry", "color": Color(0.16, 0.42, 0.86),
		"siren_base": 520.0, "siren_mod": 110.0, "horn_freq": 185.0,
		"siren_source": "mail_truck", "horn_file": "01_classic_honk.wav",
		"speed_mult": 0.96, "turn_speed": 6.2, "drag": 5.2, "bob_amp": 0.10, "pitch_scale": 0.88,
		"job": "mail", "tagline": "Island Mail Ramp!"
	},
}

const SPACE_CATALOG: Dictionary = {
	"moon_rover": {
		"name": "Moon Rover", "color": Color(0.96, 0.78, 0.22),
		"siren_base": 620.0, "siren_mod": 190.0, "horn_freq": 295.0,
		"siren_source": "police_car", "horn_file": "19_robot_beep.wav", "tagline": "6-Wheel Low-G Lunar Buggy!"
	},
	"space_shuttle": {
		"name": "Space Shuttle", "color": Color(0.95, 0.97, 1.0),
		"siren_base": 680.0, "siren_mod": 220.0, "horn_freq": 320.0,
		"siren_source": "helicopter", "horn_file": "18_magic_sparkle.wav", "tagline": "Orbital Rescue Thrusters!"
	},
}

const DINO_CATALOG: Dictionary = {
	"safari_jeep": {
		"name": "Safari Jeep", "color": Color(0.28, 0.74, 0.36),
		"siren_base": 540.0, "siren_mod": 180.0, "horn_freq": 210.0,
		"siren_source": "fire_truck", "horn_file": "13_dino_roar.wav", "tagline": "4x4 Prehistoric Dino Explorer!"
	},
}

var custom_builder = preload("res://scripts/CustomTruckBuilder.gd").new()

func is_boat(v_type: String) -> bool:
	return BOAT_CATALOG.has(v_type)

func is_space(v_type: String) -> bool:
	return SPACE_CATALOG.has(v_type)

func get_boat_vehicles() -> Array:
	return ["fire_boat", "police_boat", "coast_guard_boat", "tug_boat", "hovercraft", "mail_ferry"]

func get_space_vehicles() -> Array:
	return ["moon_rover", "space_shuttle", "custom_truck"]

func get_dino_vehicles() -> Array:
	return ["safari_jeep", "custom_truck", "fire_truck", "bulldozer"]

func get_vehicle_info(v_type: String) -> Dictionary:
	if v_type == "custom_truck":
		var rec: Dictionary = get_custom_truck()
		return {
			"name": str(rec.get("name", "My Super-Truck")),
			"color": Color(str(rec.get("paint", "ff3b30"))),
			"siren_base": 580.0, "siren_mod": 260.0, "horn_freq": 175.0,
			"siren_source": "fire_truck",
		}
	if DINO_CATALOG.has(v_type):
		return DINO_CATALOG[v_type]
	if SPACE_CATALOG.has(v_type):
		return SPACE_CATALOG[v_type]
	if BOAT_CATALOG.has(v_type):
		return BOAT_CATALOG[v_type]
	return VEHICLE_CATALOG.get(v_type, VEHICLE_CATALOG["fire_truck"])

func _ready() -> void:
	load_scenarios()
	load_profile()

func load_scenarios() -> void:
	var file := FileAccess.open("res://data/scenarios.json", FileAccess.READ)
	if not file:
		push_error("Could not open res://data/scenarios.json")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("scenarios"):
		all_scenarios = parsed["scenarios"]

func get_mode_vehicles() -> Array:
	if current_mode == "construction":
		return ["excavator", "bulldozer", "dump_truck", "crane","skycrane_helicopter"]
	return ["fire_truck", "police_car", "ambulance", "tow_truck","mail_truck","fire_helicopter","police_helicopter","medevac_helicopter","sar_helicopter","helicopter"]

func pick_next_scenario() -> Dictionary:
	var pool: Array = []
	for s in all_scenarios:
		if s.get("mode", "emergency") == current_mode and not completed_ids.has(s["id"]):
			pool.append(s)
	if pool.is_empty():
		# Reset cycle for endless play
		for s in all_scenarios:
			if s.get("mode", "emergency") == current_mode:
				pool.append(s)
	if pool.is_empty():
		return {}
	current_scenario = pool[randi() % pool.size()]
	scenario_loaded.emit(current_scenario)
	return current_scenario

func complete_current_mission() -> void:
	if current_scenario.has("id") and not completed_ids.has(current_scenario["id"]):
		completed_ids.append(current_scenario["id"])
	total_stars += 1
	if turn_taking:
		team_rescues += 1
	save_profile()
	mission_completed.emit(total_stars)

var kid="Ezra"
var slot="Ezra"
var custom_name=""
var turn_taking:bool=false
var team_rescues:int=0
var profile={}
var horns=[]
var toppers=[]
func load_profile():
	horns=JSON.parse_string(FileAccess.get_file_as_string("res://audio/horns/horns_catalog.json")).horns
	toppers=JSON.parse_string(FileAccess.get_file_as_string("res://data/toppers.json"))
	if FileAccess.file_exists("user://custom_name.txt"):
		custom_name=FileAccess.get_file_as_string("user://custom_name.txt").strip_edges().left(12)
	if FileAccess.file_exists("user://last_player.txt"):
		var saved=FileAccess.get_file_as_string("user://last_player.txt")
		if saved=="Liam" or (saved=="Custom" and custom_name!=""):slot=saved
	if FileAccess.file_exists("user://turn_taking.txt"):
		turn_taking=FileAccess.get_file_as_string("user://turn_taking.txt").strip_edges()=="1"
	read_save()
func read_save():
	kid=custom_name if slot=="Custom" else slot
	var path="user://save_"+slot.to_lower()+".json"
	profile={"hold":slot!="Liam","stars":0,"items":{},"all":false,"done":[],"jail":0,"haptics":true,"minimap":true,"coop":false,"defeated_bosses":[],"secret_zones":[],"stickers":[],"gp_trophies":{"bronze":0,"silver":0,"gold":0,"platinum":0},"gp_discovered_upgrades":[],"gp_best_gauntlet":0,"twin_stick":false,"custom_slot":0,"custom_trucks":[]}
	var data=_parse_save(path)
	if not (data is Dictionary):data=_parse_save(path+".bak")
	if data is Dictionary:
		profile.merge(_clean_profile(data),true)
	elif slot=="Ezra" and FileAccess.file_exists("user://stars.txt"):
		profile.stars=int(FileAccess.get_file_as_string("user://stars.txt"))
	if not profile.has("defeated_bosses") or not (profile["defeated_bosses"] is Array):
		profile["defeated_bosses"]=[]
	if not profile.has("gp_trophies") or not (profile["gp_trophies"] is Dictionary):
		profile["gp_trophies"]={"bronze":0,"silver":0,"gold":0,"platinum":0}
	if not profile.has("gp_discovered_upgrades") or not (profile["gp_discovered_upgrades"] is Array):
		profile["gp_discovered_upgrades"]=[]
	# JSON hands numbers back as floats, and [3.0].has(3) is false: normalise so upgrades aren't counted twice.
	var found_upgrades:Array=[]
	for uid in profile["gp_discovered_upgrades"]:
		if not found_upgrades.has(int(uid)):found_upgrades.append(int(uid))
	profile["gp_discovered_upgrades"]=found_upgrades
	if not profile.has("gp_best_gauntlet"):
		profile["gp_best_gauntlet"]=0
	if not profile.has("twin_stick"):
		profile["twin_stick"]=false
	if not profile.has("custom_slot"):
		profile["custom_slot"]=0
	if not profile.has("custom_trucks") or not (profile["custom_trucks"] is Array) or (profile["custom_trucks"] as Array).size()<3:
		profile["custom_trucks"]=[
			custom_builder.default_recipe(0),
			custom_builder.default_recipe(1),
			custom_builder.default_recipe(2),
		]
	if not profile.has("interactive_v16"):
		profile.hold=false
		profile.interactive_v16=true
	if not (profile.done is Array):profile.done=[]
	if not (profile.secret_zones is Array):profile.secret_zones=[]
	total_stars=int(profile.stars)
	completed_ids=profile.done
	if not (profile.stickers is Array):profile.stickers=[]
	# Missions finished before the sticker book existed still count
	for sc in all_scenarios:
		if completed_ids.has(sc["id"]) and not has_sticker("town",sc["vehicle_type"]):profile.stickers.append("town:"+str(sc["vehicle_type"]))

func has_sticker(world:String,id:String)->bool:
	return profile.stickers.has(world+":"+id)
func sticker_count(world:String)->int:
	return profile.stickers.filter(func(k):return str(k).begins_with(world+":")).size()
# True the first time a game is finished
func add_sticker(world:String,id:String)->bool:
	if has_sticker(world,id):return false
	profile.stickers.append(world+":"+id)
	save_profile()
	return true

func get_custom_slot()->int:
	return clampi(int(profile.get("custom_slot",0)),0,2)

func select_custom_slot(slot_i:int)->void:
	profile["custom_slot"]=clampi(slot_i,0,2)
	save_profile()

func get_custom_truck(slot_i:int=-1)->Dictionary:
	if not profile.has("custom_trucks") or not (profile["custom_trucks"] is Array) or (profile["custom_trucks"] as Array).size()<3:
		profile["custom_trucks"]=[
			custom_builder.default_recipe(0),
			custom_builder.default_recipe(1),
			custom_builder.default_recipe(2),
		]
	var idx:int=get_custom_slot() if slot_i<0 else clampi(slot_i,0,2)
	return (profile["custom_trucks"] as Array)[idx]

func set_custom_part(key:String,val:String)->void:
	var rec:Dictionary=get_custom_truck()
	rec[key]=val
	save_profile()

func randomize_custom_truck()->Dictionary:
	var cat:Dictionary=custom_builder.load_catalog()
	var rec:Dictionary=get_custom_truck()
	for k in ["chassis","wheels","roof","bumper","tail"]:
		var arr:Array=cat.get(k,[])
		if not arr.is_empty():
			rec[k]=str(arr[randi()%arr.size()]["id"])
	var ps:Array=cat.get("paints",[])
	if not ps.is_empty():
		rec["paint"]=str(ps[randi()%ps.size()]["id"])
	var acs:Array=cat.get("accents",[])
	if not acs.is_empty():
		rec["accent"]=str(acs[randi()%acs.size()]["id"])
	save_profile()
	return rec

func is_twin_stick()->bool:
	return bool(profile.get("twin_stick",false))

func toggle_twin_stick()->bool:
	profile["twin_stick"]=not bool(profile.get("twin_stick",false))
	save_profile()
	return bool(profile["twin_stick"])

func record_boss_defeated(boss_id:String)->bool:
	if boss_id.is_empty():return false
	if not profile.has("defeated_bosses") or not (profile["defeated_bosses"] is Array):
		profile["defeated_bosses"]=[]
	var arr:Array=profile["defeated_bosses"]
	if not arr.has(boss_id):
		arr.append(boss_id)
		save_profile()
		return true
	return false

func get_defeated_bosses()->Array:
	if not profile.has("defeated_bosses") or not (profile["defeated_bosses"] is Array):
		return []
	return profile["defeated_bosses"]

func record_gp_trophy(tier:String)->void:
	if not profile.has("gp_trophies") or not (profile["gp_trophies"] is Dictionary):
		profile["gp_trophies"]={"bronze":0,"silver":0,"gold":0,"platinum":0}
	var td:Dictionary=profile["gp_trophies"]
	td[tier]=int(td.get(tier,0))+1
	save_profile()

func get_gp_trophies()->Dictionary:
	if not profile.has("gp_trophies") or not (profile["gp_trophies"] is Dictionary):
		return {"bronze":0,"silver":0,"gold":0,"platinum":0}
	return profile["gp_trophies"]

func record_gp_upgrade(uid:int)->void:
	if uid<=0:return
	if not profile.has("gp_discovered_upgrades") or not (profile["gp_discovered_upgrades"] is Array):
		profile["gp_discovered_upgrades"]=[]
	var arr:Array=profile["gp_discovered_upgrades"]
	if not arr.has(uid):
		arr.append(uid)
		save_profile()

func get_discovered_upgrades()->Array:
	if not profile.has("gp_discovered_upgrades") or not (profile["gp_discovered_upgrades"] is Array):
		return []
	return profile["gp_discovered_upgrades"]

func record_gauntlet_race(race_n:int)->void:
	if race_n>int(profile.get("gp_best_gauntlet",0)):
		profile["gp_best_gauntlet"]=race_n
		save_profile()
func save_profile():
	profile.stars=total_stars
	profile.done=completed_ids
	# Write beside the save, then swap it in, so a crash or dead battery mid-write can't wipe progress.
	var path="user://save_"+slot.to_lower()+".json"
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return
	var stored:bool=f.store_string(JSON.stringify(profile))
	f.close()
	if not stored:return
	if _parse_save(path) is Dictionary:
		DirAccess.copy_absolute(path,path+".bak")
	DirAccess.rename_absolute(path+".tmp",path)
func _parse_save(path:String):
	if not FileAccess.file_exists(path):return null
	var json:=JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path))==OK else null
# Drop anything with the wrong shape, so a damaged or hand-edited save can't break the game.
func _clean_profile(data:Dictionary)->Dictionary:
	var out:={}
	for key in data:
		var v=data[key]
		var want=profile.get(key)
		if want is bool and not (v is bool):continue
		if want is int and not (v is int or v is float):continue
		if want is Array and not (v is Array):continue
		if want is Dictionary and not (v is Dictionary):continue
		out[key]=v
	if out.has("stars"):out.stars=clampi(int(out.stars),0,999999)
	if out.has("items"):
		var clean:={}
		for t in out.items:
			var x=out.items[t]
			if not (x is Dictionary):continue
			var looks:Array=(x.get("looks") if x.get("looks") is Array else []).filter(func(l):return l is Dictionary).slice(0,6)
			for l in looks:
				if l.has("parts") and not (l.parts is Dictionary):l.erase("parts")
			var num=func(k,lo,hi):return clampi(int(x[k]),lo,hi) if (x.get(k) is int or x.get(k) is float) else lo
			clean[t]={"looks":looks,"active":num.call("active",-1,looks.size()-1),"horn":num.call("horn",-1,horns.size()-1),"topper":num.call("topper",0,toppers.size()-1),"decal":num.call("decal",0,DECALS.size()-1)}
		out.items=clean
	if out.has("custom_trucks") and (not (out.custom_trucks is Array) or out.custom_trucks.any(func(r):return not (r is Dictionary))):out.erase("custom_trucks")
	return out

# One text code holds every player's progress on this device, so it can be sent to another phone or tablet.
const CODE_START:="SIREN1."
const UNDO_PATH:="user://before_import.txt"
func export_code()->String:
	save_profile()
	var bundle:={"custom_name":custom_name,"players":{}}
	for id in ["Ezra","Liam","Custom"]:
		var data=_parse_save("user://save_"+id.to_lower()+".json")
		if data is Dictionary:bundle.players[id]=data
	var packed:=JSON.stringify(bundle).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var body:=Marshalls.raw_to_base64(packed)
	return CODE_START+body.md5_text().left(8)+"."+body

# Returns {} unless the whole code arrived. Extra words or line breaks from a messaging app are fine.
func read_code(text:String)->Dictionary:
	var at:=text.find(CODE_START)
	if at<0:return {}
	var check:=text.substr(at+CODE_START.length(),8)
	var body:=""
	var whole:=false
	# Add one piece at a time until the checksum matches, in case an app wrapped the code or added a signature.
	for piece in text.substr(at+CODE_START.length()+9).replace("\r"," ").replace("\n"," ").replace("\t"," ").split(" ",false):
		body+=piece
		if body.md5_text().left(8)==check:
			whole=true
			break
	if not whole:return {}
	var raw:=Marshalls.base64_to_raw(body).decompress_dynamic(4000000,FileAccess.COMPRESSION_GZIP)
	var json:=JSON.new()
	if raw.is_empty() or json.parse(raw.get_string_from_utf8())!=OK or not (json.data is Dictionary):return {}
	var players=json.data.get("players")
	if not (players is Dictionary) or players.is_empty():return {}
	for id in players:
		if id not in ["Ezra","Liam","Custom"] or not (players[id] is Dictionary):return {}
	return json.data

func code_stars(bundle:Dictionary,id:String)->int:
	var data=bundle.get("players",{}).get(id)
	var stars=data.get("stars",0) if data is Dictionary else 0
	return int(stars) if (stars is int or stars is float) else 0

func import_bundle(bundle:Dictionary,keep_undo:bool=true)->bool:
	if keep_undo:
		var undo=FileAccess.open(UNDO_PATH,FileAccess.WRITE)
		if not undo:return false
		undo.store_string(export_code())
		undo.close()
	for id in bundle.players:
		var path:String="user://save_"+str(id).to_lower()+".json"
		var f=FileAccess.open(path,FileAccess.WRITE)
		if not f:return false
		f.store_string(JSON.stringify(bundle.players[id]))
		f.close()
		DirAccess.remove_absolute(path+".bak")
	var new_name:=str(bundle.get("custom_name","")).strip_edges().left(12)
	if new_name!="":
		custom_name=new_name
		var n=FileAccess.open("user://custom_name.txt",FileAccess.WRITE)
		if n:n.store_string(custom_name)
	if slot=="Custom" and custom_name=="":slot="Ezra"
	read_save()
	return true

func can_undo_import()->bool:
	return FileAccess.file_exists(UNDO_PATH)

func undo_import()->bool:
	var before:=read_code(FileAccess.get_file_as_string(UNDO_PATH))
	if before.is_empty() or not import_bundle(before,false):return false
	DirAccess.remove_absolute(UNDO_PATH)
	return true

func switch():
	choose("Liam" if slot=="Ezra" else "Ezra")
func get_turn_roster()->Array:
	var roster:Array=["Ezra","Liam"]
	if not custom_name.is_empty():
		roster.append("Custom")
	return roster
func next_turn_slot()->String:
	var roster:Array=get_turn_roster()
	var idx:int=roster.find(slot)
	return str(roster[(idx+1)%roster.size()])
func next_turn_name()->String:
	var nxt:String=next_turn_slot()
	return custom_name if nxt=="Custom" else nxt
func toggle_turn_taking()->void:
	turn_taking=not turn_taking
	var f=FileAccess.open("user://turn_taking.txt",FileAccess.WRITE)
	if f:f.store_string("1" if turn_taking else "0")
func advance_turn()->String:
	choose(next_turn_slot())
	return kid
func choose(id):
	if id not in ["Liam","Ezra","Custom"] or (id=="Custom" and custom_name==""):return
	save_profile()
	slot=id
	var f=FileAccess.open("user://last_player.txt",FileAccess.WRITE)
	if f:f.store_string(slot)
	read_save()
func set_custom(value:String):
	var clean=value.strip_edges().left(12).strip_edges()
	if clean.is_empty():return false
	var f=FileAccess.open("user://custom_name.txt",FileAccess.WRITE)
	if not f:return false
	f.store_string(clean)
	f.close()
	custom_name=clean
	choose("Custom")
	return true
func item(t):
	if not profile.items.has(t):profile.items[t]={"looks":[],"active":-1,"horn":-1,"topper":0,"decal":0}
	if not profile.items[t].has("decal"):profile.items[t]["decal"]=0
	return profile.items[t]
func skin(t):
	var x=item(t)
	return x.looks[int(x.active)].duplicate() if x.active>=0 and x.active<x.looks.size() else {}
func unlocked(entry):
	return profile.all or total_stars>=entry.stars
func save_look(t,look):
	var x=item(t)
	if not x.looks.has(look):
		x.looks.append(look.duplicate())
		if x.looks.size()>6:x.looks.pop_front()
	x.active=x.looks.find(look)
	save_profile()

const DECALS := [
	{"id": 0, "name": "No Sticker", "icon": "❌", "stars": 0},
	{"id": 1, "name": "Gold Star", "icon": "⭐", "stars": 0},
	{"id": 2, "name": "Lightning", "icon": "⚡", "stars": 0},
	{"id": 3, "name": "Red Heart", "icon": "❤", "stars": 0},
	{"id": 4, "name": "Flame", "icon": "🔥", "stars": 1},
	{"id": 5, "name": "Rainbow", "icon": "🌈", "stars": 2},
	{"id": 6, "name": "Dino", "icon": "🦖", "stars": 3},
	{"id": 7, "name": "Rocket", "icon": "🚀", "stars": 4},
	{"id": 8, "name": "Puppy", "icon": "🐶", "stars": 5},
	{"id": 9, "name": "Kitty", "icon": "🐱", "stars": 6},
	{"id": 10, "name": "Trophy", "icon": "🏆", "stars": 8},
	{"id": 11, "name": "Sparkle", "icon": "✨", "stars": 10},
]

func pick_scenario_by_id(sid: int) -> Dictionary:
	for s in all_scenarios:
		if int(s.get("id", -1)) == sid:
			current_scenario = s
			scenario_loaded.emit(current_scenario)
			return current_scenario
	return pick_next_scenario()

func get_mode_scenarios(m_name: String) -> Array:
	var list: Array = []
	for s in all_scenarios:
		if s.get("mode", "emergency") == m_name:
			list.append(s)
	return list

func haptic(ms: int = 25) -> void:
	if profile.get("haptics", true) and (OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]):
		Input.vibrate_handheld(ms)
