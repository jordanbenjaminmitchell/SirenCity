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
	save_profile()
	mission_completed.emit(total_stars)

var kid="Ezra"
var slot="Ezra"
var custom_name=""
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
	read_save()
func read_save():
	kid=custom_name if slot=="Custom" else slot
	var path="user://save_"+slot.to_lower()+".json"
	profile={"hold":slot!="Liam","stars":0,"items":{},"all":false,"done":[],"jail":0,"haptics":true,"minimap":true,"coop":false}
	if FileAccess.file_exists(path):
		var data=JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:profile.merge(data,true)
	elif slot=="Ezra" and FileAccess.file_exists("user://stars.txt"):
		profile.stars=int(FileAccess.get_file_as_string("user://stars.txt"))
	if not profile.has("interactive_v16"):
		profile.hold=false
		profile.interactive_v16=true
	total_stars=int(profile.stars)
	completed_ids=profile.done
func save_profile():
	profile.stars=total_stars
	profile.done=completed_ids
	var f=FileAccess.open("user://save_"+slot.to_lower()+".json",FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(profile))
func switch():
	choose("Liam" if slot=="Ezra" else "Ezra")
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
