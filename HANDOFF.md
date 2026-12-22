# Siren City v4.0.0 — Siren Grand Prix Roguelite Racing Expansion

- **Siren Grand Prix Racing Mode (`GrandPrixMode.gd`, `RacerAI.gd`, `GPUpgrades.gd`, `data/gp_*.json`):**
  - Full Mario-Kart–style kid-friendly roguelite racing mode built directly over Siren City's 3D world and all **21 playable vehicles** (15 land/air vehicles + 6 rescue boats), each with unique Speed/Accel/Handling/Weight stats and a distinct **Signature Passive** (`data/gp_vehicles.json`).
  - Supports **Little Driver Assist** (gentle road guide rails & kid-friendly rubber-banding) and **Pro Cup Mode**, plus **Pass-the-Phone Turn-Taking** between races.
- **12 Mario-Kart–Style Playful Items & Rainbow `?` Item Cubes (`data/gp_items.json`):**
  - Position-weighted roulette featuring Turbo Siren, Splash Bubble, Homing Rubber Ducky, Bouncy Cone, Soap Suds Cloud, Star Magnet, Rainbow Shield, Tow Hook Grapple, Mystery Parcel, Mini Storm Cloud, Mega Spring, and Convoy Air Horn — with 3D projectiles, traps, auras, grapple cables, and Mail Truck 2-slot support.
- **100 Roguelite Upgrades & Between-Race 3-Card Draft (`data/gp_upgrades.json`, `GPUpgrades.gd`):**
  - 100 unique upgrades across 10 synergy families (36 Common, 27 Rare, 31 Epic, and 6 golden Boss Relics including Emperor's Crown), weighted by vehicle affinity with live 3D scaling, multi-shot spreads, Echo Item, Nitro Horn, Auto-Cone/Star/Item timers, Reroll Dice, and a live Stacked Build bar.
- **All 6 Distinct Race Circuits & 5 Chaos Forecast Weather Modifiers (`data/gp_tracks.json`):**
  - Race across **Downtown Siren Loop**, **Boardwalk & Ferris Fairway** (with proximity Ferris Wheel carnival music!), **Pinewood & Alpine Rally**, **Skyport Tarmac Sprint**, **Siren Bay Wave Grand Prix** (water circuit on Siren Bay with glowing cyan float-pontoons for land vehicles!), and the **Grand Super-City Cup** crossing both arch overpasses and stunt ramps — paired with 5 live **Chaos Forecast** weather modifiers, Track Picker, and auto-framing Circuit Minimap.
- **All 10 Sculpted Boss Cars (`data/gp_bosses.json`, `RacerAI.gd`):**
  - 7 Mid-Bosses on Race 3 and 3 Final Bosses on Race 6 (culminating in 3-phase **Emperor Siren**), each rendered at 1.45× scale with custom royal paint, a spinning 3D Golden Crown, orbiting Neon Halo Ring, and 10 telegraphed playful signature hazards.
- **Cup Trophies, Endless Turbo Gauntlet, Drift Sparks, Air Tricks, Trophy Room Museum & 4.0 Logo (`Main.gd`, `GameManager.gd`, `art/app_icon.png`, `voice/`):**
  - Earn persistent Bronze, Silver, Gold, and Platinum Crown Cup trophies, continue builds into **Endless Turbo Gauntlet (Race 7+)**, charge Blue/Gold/Rainbow **Turbo Drift Sparks** and **Air-Time Trick Boosts**, browse your 10/10 Boss & 100-Upgrade collection in the **Trophy Room Museum**, enjoy 3D finish-line fireworks, radial boost speed-lines, 18 new natural Grand Prix voice clips (905 total), and a refreshed 4.0 in-world Grand Prix app icon.
- **Regression Suite (`tests/collisions.gd`):**
  - Expanded to 40 automated headless assertions verifying all 21 Grand Prix profiles, 12 items, 100 roguelite upgrades, 6 circuits, 5 Chaos Forecasts, 10 Boss Cars, Cup Trophies, Endless Gauntlet, Trophy Room Museum, and all 905 voice clips.
- **Version:** `4.0.0` (`version/code=25` in `export_presets.cfg`).
