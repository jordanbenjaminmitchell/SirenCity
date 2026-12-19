# Siren City v1.9.7 — Physics Overhaul & Polish Update Handoff

- **Base:** Built on Siren City 1.9.6 (all 15 vehicles including Mail Truck, 105 missions, 50 toppers, 20 horns, 8 cozy music tracks, and 830 voice lines preserved).
- **Physics & Collision Overhaul:**
  - Named 5-layer 3D physics architecture (`WorldSolids`, `PlayerGround`, `TrafficAndTrain`, `WaterBarrier`, `WorldBounds`) isolating helicopters from ground traffic/train and blocking ground vehicles from driving into open ocean while keeping the Wooden Pier drivable.
  - Cleared all blocked highways (`Z = 0` Downtown side houses, 4 Downtown ring houses, `X = 0` trees, `X = -90` Suburbs houses, `X = 90` Quarry boulder) and added colliders for 24 Downtown ring houses, 24 ring trees, Carousel, Ferris Wheel, Farm Windmill, Lighthouse, Circus Tent, and HQ station pillars.
  - Converted Train to `AnimatableBody3D`, moved Convoy Buddy & HQ Convoy to `CharacterBody3D` in `_physics_process`, added safe yaw depenetration (`_apply_safe_yaw`) + kid-friendly corner glide assist, widened Car Wash pillars, fixed helicopter landing conflict, fixed Beach Ball / Inflatable / Fire HQ convoy spawns and 15 obstructed scenario targets, and flushed Downtown + outer ground slabs seamlessly.
- **10 Polish Updates + Auto-Retracting Touch HUD:**
  - Interactive railroad crossing stop-bars, beacons, bell chime, and gentle caution slowdown.
  - Biome-colored 3D wheel dust puffs & mud/wash/jump splash bursts.
  - Clickable 3×3 minimap fast-travel, sliding neighborhood welcome banners with 2-minute per-zone cooldown, and subtle zone ambience.
  - Animated 3D Fire Truck ladder, Dump Truck bed, Excavator arm, and Bulldozer blade; `🏆 X/9` star tracker with Golden Paint unlock; interactive animal & dolphin honk reactions; 4 new neighborhood emergent rescue chains; Paint Shop showroom turntable & test horn button; and smooth auto-retracting side HUD while steering.
- **Automated Testing:** Added `tests/collisions.gd` (16 headless regression checks) to `.github/workflows/android.yml`.
- **Version:** `1.9.7` (`version/code=19` in `export_presets.cfg`).
