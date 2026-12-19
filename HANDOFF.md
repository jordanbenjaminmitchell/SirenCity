# Siren City v1.9.5 — Merged Coder Handoff

- **Base:** `RescueCity-main.zip` (preserves `com.emergencydispatch.heroes` so Ezra & Liam saves stay intact)
- **Rebrand & Icon:** Display name set to `Siren City`; `art/app_icon.png` wired in `project.godot` and `export_presets.cfg` (`version/code=17`, `version/name="1.9.5"`)
- **Lower Audio:** Ground sirens (`-23.0` dB) and helicopter rotors (`-24.0` dB) reduced ~10 dB in `VehicleController.gd`
- **Collisions:** `safe_margin = 0.015`, rounded capsule, single `kick` into walls, tangent deflection on impact, softer bounce scaling
- **Zones & Buildings:** Non-overlapping outer ground slab Y-offsets in `WorldZones.gd`, specialty building trims in `District.gd`, and `get_heli_hq_target()` in `Main.gd`
