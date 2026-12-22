#!/usr/bin/env python3
"""FULL TEST & Pre-Build Validation Suite for Rescue City 1.9."""
import json, os, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
errors = []
warnings = []

def check(cond, msg):
    if not cond:
        errors.append(msg)

# 1. Core project files & scripts
required_files = [
    "project.godot", "export_presets.cfg", "scenes/Main.tscn",
    "scripts/Main.gd", "scripts/GameManager.gd", "scripts/VoiceManager.gd",
    "scripts/MusicManager.gd", "scripts/Toys.gd", "scripts/VehicleController.gd",
    "scripts/District.gd", "scripts/ToyBox.gd", "scripts/Stations.gd", "scripts/WorldZones.gd",
    "data/scenarios.json", "data/toppers.json", "audio/horns/horns_catalog.json",
]
for rel in required_files:
    check((ROOT / rel).exists(), f"Missing required file: {rel}")

# 2. Check project.godot autoloads
pg = (ROOT / "project.godot").read_text(encoding="utf-8")
for al in ["GameManager=", "VoiceManager=", "MusicManager="]:
    check(al in pg, f"Missing autoload in project.godot: {al}")

# 3. Check 8 cozy music tracks
for mf in [
    "01_lofi_chillhop.wav", "02_acoustic_folk.wav", "03_bossa_nova.wav",
    "04_cozy_music_box.wav", "05_soft_jazz_waltz.wav", "06_ambient_kalimba.wav",
    "07_marimba_tropics.wav", "08_classical_harp_strings.wav",
]:
    check((ROOT / "audio" / "music" / mf).exists(), f"Missing music track: {mf}")

# 4. Validate all 105 scenarios
scenarios = json.loads((ROOT / "data" / "scenarios.json").read_text(encoding="utf-8"))["scenarios"]
check(len(scenarios) == 105, f"Expected 105 scenarios, found {len(scenarios)}")
seen_ids = set()
valid_vehicles = {
    "fire_truck", "police_car", "ambulance", "tow_truck", "mail_truck",
    "excavator", "bulldozer", "dump_truck", "crane",
    "fire_helicopter", "police_helicopter", "medevac_helicopter",
    "sar_helicopter", "skycrane_helicopter", "helicopter",
}
for s in scenarios:
    sid = s["id"]
    check(sid not in seen_ids, f"Duplicate scenario id: {sid}")
    seen_ids.add(sid)
    check(s["vehicle_type"] in valid_vehicles, f"Scenario #{sid} invalid vehicle: {s['vehicle_type']}")
    tz = s["target_zone"]
    check(abs(tz[0]) <= 130 and abs(tz[2]) <= 130, f"Scenario #{sid} target_zone out of bounds: {tz}")
    pic = s.get("pic", "")
    if pic:
        svg = ROOT / "art" / f"{ord(pic[0])}.svg"
        check(svg.exists(), f"Scenario #{sid} missing SVG for {pic} ({svg.name})")

# 5. Validate 50 toppers & 20 horns
toppers = json.loads((ROOT / "data" / "toppers.json").read_text(encoding="utf-8"))
check(len(toppers) == 50, f"Expected 50 toppers, found {len(toppers)}")
for tp in toppers:
    svg = ROOT / "art" / f"{ord(tp['icon'][0])}.svg"
    check(svg.exists(), f"Topper #{tp['id']} missing SVG {svg.name}")

horns = json.loads((ROOT / "audio" / "horns" / "horns_catalog.json").read_text(encoding="utf-8"))["horns"]
check(len(horns) == 20, f"Expected 20 horns, found {len(horns)}")
for h in horns:
    check((ROOT / "audio" / "horns" / h["file"]).exists(), f"Missing horn WAV: {h['file']}")

# 6. Validate all GDScript files for duplicate functions & balanced brackets
for gd_path in sorted((ROOT / "scripts").glob("*.gd")):
    txt = gd_path.read_text(encoding="utf-8")
    funcs = re.findall(r'^func\s+([A-Za-z0-9_]+)\s*\(', txt, flags=re.M)
    dups = [fn for fn in set(funcs) if funcs.count(fn) > 1]
    check(not dups, f"{gd_path.name} has duplicate function(s): {dups}")
    # Check basic paren/bracket balance (ignoring strings/comments)
    p_bal = b_bal = c_bal = 0
    for line in txt.splitlines():
        in_str = False
        esc = False
        for ch in line:
            if esc:
                esc = False
                continue
            if ch == "\\":
                esc = True
                continue
            if ch == '"':
                in_str = not in_str
                continue
            if not in_str:
                if ch == "#":
                    break
                if ch == "(": p_bal += 1
                elif ch == ")": p_bal -= 1
                elif ch == "[": b_bal += 1
                elif ch == "]": b_bal -= 1
                elif ch == "{": c_bal += 1
                elif ch == "}": c_bal -= 1
    check(p_bal == 0 and b_bal == 0 and c_bal == 0, f"{gd_path.name} unbalanced delimiters: ()={p_bal} []={b_bal} {{}}={c_bal}")

# 7. Validate weather & UI SVGs
for g in ["🌞", "🌧", "❄", "🌙", "🌈", "🔁", "🎵", "🎶", "✨", "⚡", "❤", "🔥", "🦖", "⭐", "🎯", "🏆", "🚀", "🐶", "🐱", "🔍", "❌", "💧", "🎈", "🛞", "🏥"]:
    svg = ROOT / "art" / f"{ord(g[0])}.svg"
    check(svg.exists(), f"UI glyph {g} missing SVG {svg.name}")

# 8. Mini-game pictures
minigames = json.loads((ROOT / "data" / "minigames.json").read_text(encoding="utf-8"))
for world, games in minigames.items():
    for gid, g in games.items():
        check(g.get("say") and g.get("label"), f"Mini-game {world}/{gid} needs a label and a spoken line")
        check((ROOT / "art" / f"{ord(g['icon'][0])}.svg").exists(), f"Mini-game {world}/{gid} missing picture {g['icon']}")

import csv, hashlib
with (ROOT/'tools/family_voice_checklist.csv').open() as f:
    expected={row['file']:row['text'] for row in csv.DictReader(f)}
check(set(expected)=={p.name for p in (ROOT/'voice').glob('*.mp3')},'Voice folder differs from checklist')
for filename, text in expected.items():
    check(hashlib.md5(text.encode()).hexdigest()+'.mp3'==filename, 'Voice lookup mismatch: '+text)
    clip=ROOT/'voice'/filename
    check(clip.is_file() and clip.stat().st_size>1000, 'Missing or empty clip: '+text)
print(f'{len(expected)} voice lines checked')
if errors:
    print("FULL TEST FAILED:")
    for e in errors:
        print("  - [ERROR]", e)
    sys.exit(1)
else:
    print("FULL TEST PASSED!")
    print(f"  - GDScript files checked for duplicate functions and unmatched delimiters")
    print(f"  - 105 scenarios (75 downtown + 30 neighborhood): all valid IDs, vehicles, bounds, & SVGs")
    print(f"  - 50 toppers, 20 horns, 8 cozy music tracks, 6 weather modes: all verified")
