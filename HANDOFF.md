# Siren City v4.3.0 - Sticker book, easier play and smoother town

- **Sticker book:** 47 stickers across town, Dinos, Moon, Siren Bay and trains. Tapping one starts that game. Text and voice lines live in `data/minigames.json`.
- **Free Drive in town:** spoken jobs (first two times per vehicle), a picture banner, and a hand that points at the button.
- **No-lose helpers:** waiting beside a job finishes it, the train parks itself at the right station, and rescue drags accept wider finger wobble.
- **Paint shop:** Surprise and Undo.
- **Feel:** screen fades, springy buttons, a sticker pop, and slow first-time loads moved to the title screen.
- **Android back swipe:** ignored while driving, steps back in menus, needs two swipes on the title to close.
- **Speed:** building lookups use a grid (`District._blocks_near`), hidden people and animals stop animating, and vehicle materials are shared.
- **Tests:** new `tests/play.gd`, plus `.github/workflows/tests.yml`, which runs every suite on each push.

# Siren City v4.2.0 - More mini-games, picture hints and progress transfer

- **Mini-games (`scripts/QuestKit.gd`, `data/minigames.json`):** 4 new on the Moon, 4 in Dinos, 3 in Siren Bay, all with spoken intros. To add one, add its text to the JSON and a `_quest_def` entry in the world script, then run `tools/voices.py`.
- **Drive Train (`scripts/TrainJobs.gd`):** passengers, cargo, track stars and ducklings take turns.
- **Sound:** new Moon and jungle loops, rebuilt with `tools/ambience.py`.
- **Hints:** picture counters, a hand that shows the next move after a pause, and a hop to a clear spot after pushing on a building for about two seconds.
- **Families:** Move progress (copy and paste code, with undo) and photo delete with a confirm step.
- **Rescue close-ups:** all 105 missions now show the scene and vehicle.
- **Tests:** new `tests/minigames.gd` plays all 28 games to the end.

# Siren City v4.1.1 - Bug-fix release

- **Saves:** stars and finished missions load again (4.0.0 and 4.1.0 reset them to 0). Saves are written to a temp file and keep a `.bak` copy.
- **Free Drive:** Super-Truck, Safari Jeep, Moon Rover and Space Shuttle now have jobs and a working action button.
- **Worlds:** effects show in Siren Bay, Moon and Dinos; turn-taking stays in the right world; the Moon keeps its black sky.
- **Screens:** button text shrinks or stacks instead of being cut off; rescue close-ups turn away from buildings that hide them.
- **Grand Prix:** laps, finishing order, parked train and traffic, acceleration, and unused upgrades and passives.
- **Tests:** new `tests/regressions.gd`, also run by the release workflow.

# Siren City v4.1.0 — Build-a-Super-Truck, Siren Moon Base, Dinosaur Park & Twin-Stick Controls

- **Toddler 1-Finger Assist (Default) + Optional Multi-Touch Twin-Stick Controls (`VehicleController.gd`, `GrandPrixMode.gd`, `GameManager.gd`, `Main.gd`):**
  - Keeps effortless Toddler 1-Finger steering & gentle Grand Prix road guide rails enabled by default (`assist_mode = true`, `twin_stick = false`).
  - Adds an optional **Twin-Stick Arcade Mode** toggle right on the Grand Prix Picker and Settings screen with true Android multi-touch finger tracking: Left Thumb floating steering joystick + Right Thumb 360° Aim & Drift-Spark stick across Free Drive, Boats, Moon, Dinos, and Siren Grand Prix.
- **Build-a-Super-Truck 3D Toy Creator (`CustomTruckBuilder.gd`, `data/custom_truck_parts.json`, `art/custom_truck.png`):**
  - Mix and match **6 Chassis Bodies**, **6 Drive/Wheel Rigs** (Monster Tires, Turbo Slicks, Tank Treads, Neon Hover Skids, Mega Springs, Aqua Pontoons), **6 Animated Roof Gadgets** (Fire Ladder, Mega Crane, Twin Jet Boosters, Rainbow Disco Party, Chopper Rotor, Royal Crown), **5 Front Bumpers** (including Dino Chomp!), **5 Rear Tails**, and **18 Paint & Accent colors** (432,000+ live 3D combinations) on a spinning golden garage turntable with cheering 3D crew, **3 persistent Save Slots**, `Surprise Me!` randomizer, and live dynamic Grand Prix stats & signature passives.
- **Siren Spaceport & Moon Base Low-Gravity Level (`MoonWorld.gd`, `Toys.gd`, `art/moon_rover.png`, `art/space_shuttle.png`):**
  - Dedicated isolated 3D lunar level (`🚀 Moon`) with sculpted craters, 4 glowing cyan **Low-G Jump Ramps**, towering **Siren Rocket Launchpad**, translucent **Glass Lunar Dome HQ**, **Crystal Spire Grove**, friendly waving 3-eyed **Moon Aliens**, rising Earth & ringed Saturn, slow-motion 2.2× high **Moon Hop** physics, automatic glass **Space Bubble Helmets** for city/custom trucks, **Moon Rover**, **Space Shuttle**, 4 Moon mini-games, and **Track 7: Crater Zero-G Grand Prix**.
- **Dinosaur Park & Prehistoric Safari Island (`DinoWorld.gd`, `Toys.gd`, `art/safari_jeep.png`):**
  - Dedicated isolated 3D jungle island (`🦖 Dinos`) with **Volcano Mt. Rumble** and rising lava-lamp bubbles, **Dino Park Arch Gate**, **Fossil Museum Lodge**, **Amber Waterfall Lagoon**, 4 friendly sculpted animated 3D Dinosaurs (**T-Rex, Triceratops, Brontosaurus, Baby Stegosaurus**) that jump and roar when you honk, 3 wooden log ramps, **Safari Jeep**, 4 Dino Safari mini-games, and **Track 8: Jurassic Canyon Loop**.
- **Regression Suite (`tests/collisions.gd`):**
  - Expanded to 44 automated headless assertions verifying Toddler Assist defaults, Twin-Stick controls, Build-a-Super-Truck 3D studio & dynamic passives, Siren Moon Base low-gravity physics & Track 7, Dinosaur Park animated dinosaurs & Track 8, plus all 40 prior checks.
- **Version:** `4.1.0` (`version/code=26` in `export_presets.cfg`).
