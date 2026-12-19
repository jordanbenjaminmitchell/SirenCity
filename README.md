# Rescue City

**[Download Rescue City 1.7 for Android](https://github.com/jordanbenjaminmitchell/RescueCity/releases/download/v1.7/Rescue-City-1.7.apk)** · [Source ZIP](https://github.com/jordanbenjaminmitchell/RescueCity/releases/download/v1.7/Rescue-City-1.7-Source.zip)

Drive, fly and rescue in a toy city. Choose from 14 vehicles and 75 missions, or take a free drive through town.

![Rescue City garage](docs/garage.png)

## What’s new in 1.7

- Pedestrians dodge approaching vehicles and wave when they hear sirens. Traffic slows and pulls over. Steering eases into turns, the camera follows smoothly, and the suspension bounces after landings.
- Tap **Missions** in Rescue or Build to replay a favorite. The game has 21 activities, including bubbles, scrubbing, a hand crank, counting, catching, and matching. Switch to hold-to-help during a job to simplify the controls.
- Tap the yellow police button for patrol. Pick up people marked with stars and follow the dots to the jail. Switching vehicles clears passengers.
- Try the beach ball, cones, train crossings and night lights. The minimap shows nearby roads and destinations.
- Use **Paint → Decal** to add a sticker. **Snap!** saves a picture to the current player’s **My truck photos** album on this device.
- Voice and music have separate switches. Eight instrumental tracks automatically get quieter during dispatches and sirens.
- Settings include haptics, a 30 fps battery saver and a same-screen helper mode. A second finger can operate the dashboard while the driver steers.

![Police patrol with siren reactions](docs/patrol.png)

![Mission board](docs/board.png)

## Add a player

Tap the player name in the upper left, choose **Add your name**, enter a nickname of up to 12 characters, and tap **Play**. The custom slot has its own stars, paint jobs, horns, toppers and settings. Renaming it keeps its progress. The game remembers the last player on this device.

The custom slot uses your phone’s speech engine to read the name. Select **Offline voice** in Settings to use the bundled recordings instead. Those recordings call the custom player “Captain.” The phone’s speech engine may use a network voice depending on device settings.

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

Open project.godot with Godot 4.8. For Android, install matching export templates and configure the Android SDK and Java paths. The signed ARM64 release uses package com.emergencydispatch.heroes and version code 8. Keep private signing files outside the repository. To build a local debug APK with the Android preset, run these commands from the repository root.

```sh
godot --headless --import
mkdir -p builds
godot --headless --export-debug Android builds/RescueCity-debug.apk
```

The included audio is ready to use. To rebuild the 24 ground-vehicle loops, install NumPy and SciPy and run `python3 tools/sirens.py` from the root. For offline speech, see [the recording checklist](tools/family_voice_checklist.csv). Run `python3 tools/voices.py` with FFmpeg and Flite to rebuild the checklist and fill missing files. Reimport after changing assets.

## Checks

Run `python3 tools/validate_project.py` to verify the asset catalog. After importing, the scripts in tests exercise missions, motion and free drive. Run each in a separate temporary user directory to keep test saves away from player profiles.

## Credits

Vehicle models are generated in scripts/Toys.gd. Offline speech uses CMU Flite. Icons and character illustrations use [Twemoji 14.0.2](https://github.com/twitter/twemoji) by Twitter and other contributors, licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Graphics were resized, combined and animated. See [the license](Twemoji-LICENSE.txt).

### Individual paint pieces (v1.5)

Use the color wheel and brightness bar or pick a swatch. Tap or drag over a vehicle to paint each individual visible piece. Change the color to recolor the last selected piece. Use the left and right arrows to view other sides. The vehicle stays still until you choose to turn it. Save your design or choose Original to restore its factory look.
