# Siren City

**[Download the latest Siren City for Android (ARM64 APK) and source](https://github.com/jordanbenjaminmitchell/SirenCity/releases/latest)** · [All releases](https://github.com/jordanbenjaminmitchell/SirenCity/releases)

Pick one of 25 vehicles and head out into town. Kids can answer a call, work on a construction site, or spend the afternoon delivering mail. Turn on the siren and watch traffic pull over as people wave from the sidewalk.

![Siren City garage](docs/garage.png)

## First trip

Choose **Rescue** or **Build**, tap a vehicle, and follow the arrow to the yellow circle. Hold a finger on the road and slide to steer. Tap the speaker to hear the directions again.

At the scene, tap or drag across the targets. For younger players, the corner button switches to assisted play. Hold the big button to keep going and let go to pause.

## Free Drive

- **Ambulance** — Pick up a patient with a green face and follow the hospital marker.
- **Police car** — Pick up a rider and follow the marker to the jail.
- **Mail truck** — Tap the parcel button to leave packages around town. For delivery missions, look for 100–105 on the Rescue board.
- Switch vehicles, change the weather, or start a convoy whenever you like.

Tap the red beacon to turn the siren and lights on or off. The button beside it cycles through three sounds. On desktop, drive with the arrow keys or WASD, press Space for the siren, and press H for the horn.

## Moon, Dinos, Siren Bay and trains

Every world has eight spoken mini-games that take turns: launch a rocket, wake sleepy dinosaurs, follow footprints, feed dolphins, hunt for treasure and more. In **Drive Train**, pick up passengers, carry cargo, collect stars and whistle ducklings off the track. Pictures at the top show how many are left, and a moving hand shows what to do if a child pauses.

## Sticker book

Finishing a mini-game or a town job for the first time earns a sticker. There are 47 to find. Tap any picture in the book to play that game straight away, and fill a page for 5 bonus stars.

## Paint shop

![Painting a fire truck](docs/shop.png)

Pick a swatch or mix a color with the wheel and brightness bar. Tap or drag over the parts you want to paint. The arrows turn the vehicle so you can reach the other side. Choose **Original** to restore the factory colors.

Tap **Surprise!** for a new color set, and **Undo** to step back.

Each vehicle has room for six saved designs. Saving a seventh replaces the oldest.

## Add a player

Tap the player name in the upper left, choose **Add your name**, enter a nickname of up to 12 characters, and tap **Play**. The custom slot has its own stars, paint jobs, horns, toppers and settings. Renaming it keeps its progress. The game remembers the last player on this device.

Your custom name stays on the device. The offline dispatcher uses “Captain” for this profile.

![Player selection](docs/players.png)

## Family settings

- Tap **Voice ON** to mute dispatch and its chime. Recorded directions work offline. Mail deliveries can also use device speech.
- Hold the parent control for three seconds to toggle unlocks for the current player without changing their stars.
- **Move progress** in Settings copies every player to another phone or tablet. Copy the code, send it to yourself, then paste it on the other device and hold for three seconds. You can undo a paste. Photos are not included.
- Tap the bin in **My truck photos** to delete a picture. It always asks first.
- Turn on **Battery saver** in Settings to cap the game at 30 frames per second.

## Build

Open project.godot with Godot 4.8. For Android, install matching export templates and configure the Android SDK and Java paths. The signed ARM64 release uses package com.emergencydispatch.heroes. Keep private signing files outside the repository. To build a local debug APK with the Android preset, run these commands from the repository root.

```sh
godot --headless --import
mkdir -p builds
godot --headless --export-debug Android builds/SirenCity-debug.apk
```

The included audio is ready to use. To rebuild the 24 ground-vehicle loops, install NumPy and SciPy and run `python3 tools/sirens.py` from the root. For offline speech, see [the recording checklist](tools/family_voice_checklist.csv). See [offline voice credits and rebuild instructions](tools/Lessac.md).

### Android releases

Update both `version/name` and `version/code` in `export_presets.cfg` on `main`. The release workflow checks the game, signs the build, and publishes the APK and source. You can rerun it manually for an unpublished version. Keep the signing credentials in GitHub Actions secrets.

## Credits

Vehicle models are generated in scripts/Toys.gd. Offline speech uses Piper Lessac medium. Icons and character illustrations use [Twemoji 14.0.2](https://github.com/twitter/twemoji) by Twitter and other contributors, licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Graphics were resized, combined and animated. See [the license](Twemoji-LICENSE.txt).
