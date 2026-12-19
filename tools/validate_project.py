#!/usr/bin/env python3
"""Pre-build validation script for Rescue City 1.7."""
import json, os, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
errors = []

def check(cond, msg):
    if not cond:
        errors.append(msg)

# 1. Core scripts & autoloads
for rel in [
    "project.godot", "export_presets.cfg",
    "scripts/Main.gd", "scripts/GameManager.gd", "scripts/VoiceManager.gd",
    "scripts/MusicManager.gd", "scripts/Toys.gd", "scripts/VehicleController.gd",
    "scripts/District.gd", "data/scenarios.json", "data/toppers.json",
    "audio/horns/horns_catalog.json",
]:
    check((ROOT / rel).exists(), f"Missing required file: {rel}")

# 2. Check 8 cozy music tracks
music_files = [
    "01_lofi_chillhop.wav", "02_acoustic_folk.wav", "03_bossa_nova.wav",
    "04_cozy_music_box.wav", "05_soft_jazz_waltz.wav", "06_ambient_kalimba.wav",
    "07_marimba_tropics.wav", "08_classical_harp_strings.wav",
]
for mf in music_files:
    check((ROOT / "audio" / "music" / mf).exists(), f"Missing music track: {mf}")

# 3. Validate scenarios.json (75 scenarios) & art icons
scenarios = json.loads((ROOT / "data" / "scenarios.json").read_text(encoding="utf-8"))["scenarios"]
check(len(scenarios) == 75, f"Expected 75 scenarios, found {len(scenarios)}")
for s in scenarios:
    pic = s.get("pic", "")
    if pic:
        svg = ROOT / "art" / f"{ord(pic[0])}.svg"
        check(svg.exists(), f"Scenario #{s['id']} missing SVG for {pic} ({svg.name})")

# 4. Validate toppers.json (50 toppers) & horns_catalog.json (20 horns)
toppers = json.loads((ROOT / "data" / "toppers.json").read_text(encoding="utf-8"))
check(len(toppers) == 50, f"Expected 50 toppers, found {len(toppers)}")
for tp in toppers:
    svg = ROOT / "art" / f"{ord(tp['icon'][0])}.svg"
    check(svg.exists(), f"Topper #{tp['id']} missing SVG {svg.name}")

horns = json.loads((ROOT / "audio" / "horns" / "horns_catalog.json").read_text(encoding="utf-8"))["horns"]
check(len(horns) == 20, f"Expected 20 horns, found {len(horns)}")
for h in horns:
    check((ROOT / "audio" / "horns" / h["file"]).exists(), f"Missing horn WAV: {h['file']}")

# 5. Validate new v1.7 UI/Decal/Minigame emoji SVGs
v17_glyphs = ["🎵", "🎶", "✨", "⚡", "❤", "🔥", "🦖", "🌈", "⭐", "🎯", "🏆", "🚀", "🐶", "🐱", "🔍", "❌", "💧", "🎈", "🛞", "👦", "🧒", "📦", "🩹", "🧊", "🪨"]
for g in v17_glyphs:
    svg = ROOT / "art" / f"{ord(g[0])}.svg"
    check(svg.exists(), f"v1.7 UI glyph {g} missing SVG {svg.name}")

import csv, hashlib, wave
check(len({s["id"] for s in scenarios})==75,"Duplicate scenario ID")
for sc in scenarios:
    check((ROOT / "art" / (sc["vehicle_type"]+".png")).exists(),"Missing vehicle "+sc["vehicle_type"])
for clip in (ROOT/"audio").rglob("*.wav"):
    with wave.open(str(clip)) as stream:check(stream.getnframes()>0,"Empty WAV "+str(clip))
with (ROOT/"tools/family_voice_checklist.csv").open(encoding="utf-8") as source:
    for row in csv.DictReader(source):
        name=hashlib.md5(row["text"].encode()).hexdigest()+".mp3"
        check(name==row["file"] and (ROOT/"voice"/name).is_file(),"Missing voice "+name)
if errors:
    print("VALIDATION FAILED:")
    for e in errors:
        print("  -", e)
    sys.exit(1)
else:
    print(f"VALIDATION PASSED! 75 scenarios, 50 toppers, 20 horns, 8 cozy music tracks, and all v1.7 SVGs verified.")
