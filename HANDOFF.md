# Siren City v1.9.6 — Mail Truck Update Handoff

- **Base:** Merged into Siren City 1.9.5 (all previous rebrand, Fire Truck app icon, `-10 dB` siren/rotor drop, collision physics overhaul, zone Y-offset fixes, helicopter HQ routing, and specialty building trims are preserved).
- **New Playable Vehicle — Mail Truck (`mail_truck`, 15th vehicle):**
  - Added to `GameManager.gd` (`VEHICLE_CATALOG` and dispatch list), `Toys.gd` (3D white postal truck with blue/red stripes & golden roof beacon), `VehicleController.gd` (3 gentle signal modes: `Chime`, `Beep`, `Ding-dong`), `ToyBox.gd` (live `📦 Deliver Mail!` button drops 3D parcels anywhere in Free Drive), and `Main.gd` (`EVENTS`).
  - Added `art/mail_truck.png` (`540×400` RGBA) and `audio/sirens/mail_truck0.wav`, `mail_truck1.wav`, `mail_truck2.wav`.
- **6 New Mail Truck Missions (IDs 100–105 → 105 Total):** Sunny Suburbs, Skyport Airport, Pinewood Forest, Turquoise Beach, Meadow Farm, and Funfair Park.
- **Version:** `1.9.6` (`version/code=18` in `export_presets.cfg`).
