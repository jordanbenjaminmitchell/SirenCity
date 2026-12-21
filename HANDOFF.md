# Siren City v3.0.0 — Major 3D World, Boating, Express Train, Voice & Soundscape Release

- **Live 3D Title Flyover, Upgraded Garage UI & 3.0 Vehicle Cards (`Main.gd`, `art/*.png`):**
  - Launch straight into a live orbital 3D flyover of Rescue Downtown & Harbor with quick launch shortcuts, translucent glass Garage menus, a brand-new in-world 3D app icon (`art/app_icon.png`), and refreshed 3.0 3D card renders for all 21 land, air, and sea vehicles.
- **Siren Bay Boating Level & 6 Bespoke Rescue Boats (`HarborWorld.gd`, `Toys.gd`, `VehicleController.gd`, `GameManager.gd`):**
  - Dedicated playable archipelago mode (`⛵ Boats`) featuring 5 sculpted islands (Marina HQ, Lighthouse Rock, Palm Atoll, Starfish Cove, Coral Sandbar), animated ocean water shader, foam boat wakes, jumping dolphins, 5 water mini-games, and 6 distinct playable boats (**Fireboat**, **Police Boat**, **Coast Guard**, **Tugboat**, **Hovercraft**, and **Mail Ferry**) with unique water-handling profiles and Boat Paint Shop drydock support.
- **Playable Steam Express Train Mode (`Main.gd`, `Soundscape.gd`):**
  - Drive the sculpted Steam Express Locomotive (`🚂 Train`) with kid-friendly speed controls, brass steam whistle + 3D steam puffs, automatic crossing bells & gates, and 3 interactive passenger stations.
- **Compact 4-Square Super-City, Storybook Architecture & Living Streetscape (`WorldZones.gd`, `District.gd`, `Streetscape.gd`, `Stations.gd`):**
  - Rebuilt into 4 richly detailed 90×90 districts (Rescue Downtown, Harbor & Funfair, Pinewood & Farm, Skyport & Suburbs) with real 3D elevation (hills, arch overpasses, Bay Bridge, stunt ramps), 24 streetscape props with working traffic lights & night streetlamps, 5 Drive-In HQ bays, dressed storybook houses, sculpted landmarks, dynamic city-wide events, and Pass-the-Phone Turn-Taking Mode.
- **Calibrated Day/Night Lighting & Custom Android-Safe Shaders (`shaders/ocean_water.gdshader`, `shaders/vehicle_paint.gdshader`):**
  - Balanced daytime brightness and cozy dark night skies with downward-aimed headlights, depth fog, drifting 3D sky clouds, wet rainy roads, and 8 role-matched vehicle material finishes.
- **Upgraded Natural Voice Pack & Living Soundscape 2.0 (`voice/`, `VoiceManager.gd`, `MusicManager.gd`, `Soundscape.gd`):**
  - Re-rendered all 887 voice clips (including Mail Truck, Boat Mode, and Pass-the-Phone lines) with `en-US-EmmaMultilingualNeural`, upgraded the Voice bus EQ for natural warmth, added proximity Ferris Wheel carnival calliope music (`audio/music/carnival_ferris.wav`), and replaced synthetic engine buzz with warm vehicle/boat/hovercraft/train WAV loops and biome ambiences.
- **Regression Suite (`tests/collisions.gd`):**
  - Expanded to 33 automated headless assertions covering physics, elevation, streetscape, shaders, HQ bays, Turn-Taking, 2×2 Super-City, storybook landmarks, carnival music, Siren Bay Boating, Express Train, Boat Paint Shop, and Soundscape 2.0.
- **Version:** `3.0.0` (`version/code=24` in `export_presets.cfg`).
