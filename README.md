# Siren City

Siren City (formerly Rescue City)

**[Download Siren City 1.9.6 for Android](https://github.com/jordanbenjaminmitchell/SirenCity/releases/download/v1.9.6/Siren-City-1.9.6.apk)** · [All releases](https://github.com/jordanbenjaminmitchell/SirenCity/releases)

Choose the Mail Truck in Rescue or Free Drive. Look for missions 100–105 on the Rescue board, or tap the parcel button in Free Drive to leave packages around town. The three signals are Chime, Beep and Ding-dong. New delivery lines use device speech when available, with recorded cues as a fallback.

Install the ARM64 APK over 1.7 to keep saved games. In Free Drive, choose the ambulance and collect a patient with a green face. Follow the hospital marker to finish the trip. Turn on your siren to watch people wave and move aside.

### December update

- All 830 spoken lines play offline, including new hospital, jail and station directions. Ezra and Liam hear their names. Custom players see their nickname and hear “Captain.” Tap **Voice ON** to mute dispatch and its chime.
- Smoother steering, suspension, rotating wheels and camera tracking. Traffic yields to sirens. Pedestrians anticipate your path across all nine districts.
- Navigation covers the expanded map. Buildings and tunnel walls have collision boundaries. Secret stars and truck photos stay with each player.
- Find **Battery saver** in Settings for a 30 fps cap. The default targets 60 fps.

![Painting a fire truck](docs/shop.png)

### Android releases

On main, bump both version/name and version/code in export_presets.cfg. The release workflow builds a new version, checks the game, signs with the existing Android certificate and publishes the APK and source. A manual run on main can retry an unpublished version. Keep the signing material in Actions secrets, outside the repository.
## Version 1.9 — 99 Missions & 6-Mode Weather Cycler (Full Living City)

- **24 Unique Neighborhood Missions (IDs 76–99, 99 Total!)** — Every one of the 8 new outer neighborhoods (Skyport Airport, Pinewood Forest, Sunstone Quarry, Sunny Suburbs, Turquoise Beach, Alpine Mountains, Meadow Farm, Funfair Park) now has 3 custom-crafted missions right inside its zone.
- **6-Mode Weather Cycler (Available in ALL Modes)** — Cycle between **Sunny (`🌞`)**, **Rainy (`🌧`)**, **Snowy (`❄`)**, **Starry Night (`🌙`)**, **Rainbow Sunshower (`🌈`)** (with a glowing rainbow arch and sparkling droplets), and **Auto Day/Night (`🔁`)** in Rescue, Build, and Free Drive.
- **Includes All 1.8a, 1.8b & 1.8c Features** — 9-neighborhood 3×3 world, Playable HQ stations with roll-up doors & convoy rollout, 10-pattern Paint Shop, unified Action button, live vehicle equipment, Police → Jail, Ambulance → green-faced patients → Hospital, 21 no-lose mini-games, 8 cozy music loops, 20 horns, and 50 toppers.

---

## Version 1.8c — The 9-Neighborhood Living World (Includes All 1.8a & 1.8b Features)

- **Massive 3×3 Open World (`scripts/WorldZones.gd`)** — Expanded the map ~9× (`-135` to `+135`) with connecting highways and **9 colorful, distinct neighborhoods**:
  1. **Rescue Downtown** (Center) — Playable Fire, Police & Medic HQ bays, Car Wash, Jail, Hospital, Toy Box.
  2. **Skyport Airport** (NW) — Glowing runway, spinning radar tower, terminal, and a flying 3D jet airplane.
  3. **Pinewood Forest** (N) — Layered pine trees, colorful camping tents, campfire, log cabin, and wandering bears.
  4. **Sunstone Quarry** (NE) — Terraced canyon walls, rock crusher, conveyor belt, and gravel mounds.
  5. **Sunny Suburbs** (W) — Pastel homes, backyard swimming pools, and playful neighborhood dogs.
  6. **Turquoise Beach** (E) — Golden sand, ocean, pier, striped umbrellas, spinning lighthouse, bobbing sailboats, and leaping dolphins.
  7. **Alpine Mountains** (SW) — Snow-capped peaks, drive-through 3D mountain tunnel, and a moving ski-lift cable car.
  8. **Meadow Farm** (S) — Red barn, silver silo, spinning farm windmill, golden wheat fields, and roaming sheep, cows & pigs.
  9. **Funfair Park** (SE) — Giant spinning 3D Ferris wheel, spinning carousel, and circus big-top tent.
- **Dynamic Day/Night Auto-Cycle** — Tap the Weather button past Night to enable smooth Dawn → Noon → Golden Sunset → Night auto-cycling with automatic headlights & glowing windows.
- **Emergent Multi-Step Rescue Chain & 9 Secret Golden Stars** — Clear the fallen tree on the North highway to uncover a stranded purple car for a bonus star, and hunt for 1 hidden spinning Golden Star in each of the 9 neighborhoods.
- **Color-Coded 3×3 Minimap & Neighborhood Banner** — Live top-bar zone name and color-coded 9-tile radar.

---

## Version 1.8b — Playable HQ Stations & Pattern Paint Shop (Includes All 1.8a Features)

- **Playable Fire, Police & Ambulance Stations (`scripts/Stations.gd`)** — Drive into the Fire HQ, Police HQ, or Medic HQ bay to roll open the animated garage doors, tap the big red **Station Alarm!** button, flash the station beacons, and roll out with a **2-truck flashing rescue convoy**.
- **Full Paint Shop Upgrade (All 15 Vehicles)** — Paint any individual piece by tapping/dragging, coat the whole vehicle with **Fill All** or **Rainbow**, or choose from **10 seamless patterns** (`Zebra`, `Leopard`, `Rainbow`, `Dots`, `Stars`, `Flames`, `Camo`, `Checkers`, `Tie-Dye`, `Hearts`) that wrap cleanly on every truck and helicopter and save/load in your 6 custom skin slots.
- **Includes All 1.8a Toy Box Features** — Unified Action button, Police → Jail patrol, Ambulance → green-faced sick patient → Hospital rescue, live vehicle equipment, gravity-dropped lifted props, erupting hydrants, box stacks, pumpkins, breakable fences, trampolines, inflatables, windmills, rainbow car wash, mud tracks, and 5-duckling parade.

---

## Version 1.8a — The Toy Box (Living City Phase 1)

- **Live Vehicle Equipment (`scripts/ToyBox.gd`)** — Every vehicle now has a live **Toy Equipment** button in Free Drive (and `E` on desktop) that works anywhere in town:
  - **Fire Truck:** Continuous 3D water cannon that spins windmills, boosts fire hydrants, and blasts boxes/pumpkins.
  - **Police Car:** Drops flashing roadblocks and spawns a silly pink/yellow getaway car to chase.
  - **Ambulance:** Deploys a 3D rear stretcher.
  - **Bulldozer:** Triggers a big physics shove wave that blasts nearby props.
  - **Crane & Tow Truck:** Latches onto any box or pumpkin with a live 3D cable to lift or tow around town.
  - **Helicopters:** Toggle Land / Take Off anywhere, or airlift physics props underneath.
  - **Excavator:** Dig 3D holes & dirt mounds anywhere in town.
  - **Dump Truck:** Fill the bed and dump tumbling 3D rock piles anywhere.
- **Ridiculous Physics Toys** — Added 6 erupting fire hydrants, 4 tumbling cardboard box stacks, 4 giant rolling pumpkins, 4 breakable picket fences, 3 bouncy inflatables, 3 launch trampolines, 3 spinning park windmills, a 15-second **Rainbow Car Wash**, mud tire tracks, a **5-duckling parade** (honk near the pond!), and a **Reset Toys (`✨`)** button.

---

## Version 1.7

- **21 Diverse No-Lose Mini-Games** — Expanded from 13 to 21 interactive mission mechanics, adding floating bubble pops, rub-to-clean scrubbing, rapid-tap power pumps, 1-2-3-4 counting circles, falling treat catches, spin-the-wheel cranks, green-light traffic waves, and gentle 2-pair picture matching (all with the corner Hold-to-Help toggle).
- **8 Cozy Instrumental Music Loops + Auto-Ducking** — New `MusicManager` autoload with 8 seamless calm genres in `audio/music/` that automatically duck `-8 dB` during voice lines and sirens, plus a quick Garage Music toggle and Settings track switcher.
- **Picture-Based Mission Select Board** — Tap the target (`🎯`) button in Rescue or Build mode to pick any of the 75 missions directly by picture.
- **Paint Shop Stickers & Photo Album** — Added a 4th **Decal** tab with 12 unlockable side stickers, a **Snap!** camera button to save painted truck snapshots to `user://photos/`, and a **My Truck Photos** (`🏆`) gallery viewer.
- **3D Town Landmarks, Glowing Night Windows & Siren-Yielding Traffic** — Added a Fire Station beacon tower, Hospital rooftop helipad, glowing night windows in Night weather, and AI traffic cars that smoothly pull over when sirens are active.
- **Interactive Physics Toys & Corner Minimap** — Added a giant bouncy park beach ball and knock-down safety cones in Free Drive, plus a toggleable corner minimap showing your vehicle, Car Wash, Jail, and active job.
- **Vehicle Feel, Haptics & 2P Helper** — Added windshield drivers, turn body lean, road suspension bounce, distinct engine pitch per vehicle class, Android haptic feedback, and a 2P Helper toggle in Settings.
- Run `python3 tools/validate_project.py` to check project assets and voice coverage before exporting.

---

## Version 1.6

Tap **Voice ON** in the garage or Settings to silence speech and dispatch chirps across all profiles. Horns and vehicle effects stay on. Tap the yellow police button to start patrol beside a passenger. Stop by a character with a gold star, tap Pick up, then follow the dots to the jail. The jail counter increases on arrival. Switching vehicles clears passengers.

Interactive missions are the new default on the first launch of 1.6. Tap the corner hand button for hold-to-help. The game remembers subsequent choices by player. There are 13 interaction types, including tracing, towing, matching supplies, copying patterns, and searching with a spotlight.

Fly a helicopter, put out fires, or take a freshly painted truck through the wash. Siren City is a touch-friendly Godot game with 15 vehicles, 105 missions and a free-drive town. There are no time limits or failed missions.

![Siren City garage](docs/garage.png)

## Add a player

Tap the player name in the upper left, choose **Add your name**, enter a nickname of up to 12 characters, and tap **Play**. The custom slot has its own stars, paint jobs, horns, toppers and settings. Renaming it keeps its progress. The game remembers the last player on this device.

Your custom name stays on the device. The offline dispatcher uses “Captain” for this profile.

![Player selection](docs/players.png)

## Play

- **Rescue and Build** — Pick a vehicle by picture. Hold a finger on the road or grass and slide to steer. Follow the arrow to the yellow circle. The speaker repeats the dispatch.
- **Mission controls** — Hold the large button for assisted play or tap and drag across targets. The corner button changes modes mid-rescue. Releasing a hold pauses progress.
- **Free drive** — Switch vehicles on the spot, change the weather, or start a convoy. New jobs appear ten seconds after a completed job. Take the police car to collect riders and follow the jail marker.
- **Sirens** — Tap the red beacon to switch the lights and sound on or off. The adjacent button cycles three patterns on each ground vehicle, including a fire truck wind-up, police yelp and ambulance high-low. Helicopters have individual rotor loops.
- **Paint** — Save six looks per vehicle. A seventh replaces the oldest. Original restores the factory colors. Choose among 20 horns and 50 roof options including a clean roof.
- **Family settings** — Hold the parent control for three seconds to toggle all unlocks for the current player without changing stars.

On desktop, use the arrow keys or WASD to drive, Space for the siren and H for the horn.

## Build

Open project.godot with Godot 4.8. For Android, install matching export templates and configure the Android SDK and Java paths. The signed ARM64 release uses package com.emergencydispatch.heroes and version code 12. Keep private signing files outside the repository. To build a local debug APK with the Android preset, run these commands from the repository root.

```sh
godot --headless --import
mkdir -p builds
godot --headless --export-debug Android builds/SirenCity-debug.apk
```

The included audio is ready to use. To rebuild the 24 ground-vehicle loops, install NumPy and SciPy and run `python3 tools/sirens.py` from the root. For offline speech, see [the recording checklist](tools/family_voice_checklist.csv). See [offline voice credits and rebuild instructions](tools/Lessac.md).

## Credits

Vehicle models are generated in scripts/Toys.gd. Offline speech uses Piper Lessac medium. Icons and character illustrations use [Twemoji 14.0.2](https://github.com/twitter/twemoji) by Twitter and other contributors, licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Graphics were resized, combined and animated. See [the license](Twemoji-LICENSE.txt).

### Individual paint pieces (v1.5)

Use the color wheel and brightness bar or pick a swatch. Tap or drag over a vehicle to paint each individual visible piece. Change the color to recolor the last selected piece. Use the left and right arrows to view other sides. The vehicle stays still until you choose to turn it. Save your design or choose Original to restore its factory look.
