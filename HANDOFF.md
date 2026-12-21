# Siren City v2.0.1 — Unified Toon Shading & Rigged Skeletal Characters/Wildlife

- **Unified Cel/Toon + Rim Shading Pass (`ModelKit.gd`, `Toys.gd`, `District.gd`, `WorldZones.gd`):**
  - Applied cohesive `DIFFUSE_TOON` + `SPECULAR_TOON` + soft rim sheen across all bundled CC0 `.glb` buildings/props/characters/animals (via cached material cloning in `ModelKit._apply_toon_style`), player vehicles/toppers, and static MultiMesh terrain/landmarks.
- **Real Rigged Skeletal Characters & Wildlife (`models/char_*.glb`, `models/anim_*.glb`, `Walker3D.gd`, `WorldZones.gd`):**
  - Bundled 6 self-contained CC0 Kenney Mini Characters (`char_0.glb`–`char_5.glb`) with embedded textures and 32 skeletal animations (`idle`, `walk`, `sprint`, `emote-yes`, `jump`) driving all Downtown sidewalk walkers and mission pickups with smooth 0.18s `AnimationPlayer` crossfades and 60m distance pausing.
  - Bundled 7 self-contained CC0 Quaternius rigged animated animals (`anim_panda.glb`, `anim_deer.glb`, `anim_dog.glb`, `anim_cow.glb`, `anim_sheep.glb`, `anim_pig.glb`, `anim_dolphin.glb`) with looping skeletal `Walk`/`Swim` and excited honk-reaction `Dance`/`Jump` clips across Pinewood Forest, Sunny Suburbs, Meadow Farm, and Turquoise Beach.
- **Regression Suite (`tests/collisions.gd`):**
  - Expanded to 21 automated headless assertions verifying toon material unification and live skeletal `AnimationPlayer` rigs on citizens and wildlife.
- **Version:** `2.0.1` (`version/code=23` in `export_presets.cfg`).
