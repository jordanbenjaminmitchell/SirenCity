# Siren City v2.0.0 — Full Visual & Animation Overhaul

- **Lighting, Atmosphere & Contact Grounding:**
  - Enabled ACES Filmic tonemapping (`exposure 1.08`), warm sunlit saturation/contrast tuning, soft directional shadow blur, and dynamic weather/day-night horizon fog.
  - Added shared procedural soft-alpha contact blob shadows beneath player vehicles (dynamically scaling with jump/helicopter altitude), AI traffic, convoy/buddy trucks, articulated 3D walkers, and all wildlife.
  - Added crisp toy-sheen rim lighting on painted vehicle materials and raised Downtown sidewalk curbs framing the sculpted Kenney CC0 3D buildings.
- **Articulated 3D Toy Walkers (`scripts/Walker3D.gd`):**
  - Replaced flat 2D screen-space stick figures with depth-sorted, articulated 3D toy characters featuring swinging arms/legs, smooth directional turning, excited overhead siren waving, floating 3D pickup badges, and distance culling.
- **Vehicle & Wildlife Animation Juice:**
  - Added front-wheel steering knuckles (`steer_wheel`) on ground vehicles so front wheels visibly turn into corners.
  - Added critically damped squash-and-stretch springs (`pulse_squash`) on jumps, landings, bumps, and horn honks.
  - Upgraded Forest bears, Suburbs dogs, and Meadow Farm animals with articulated legs, ears, wagging tails, and eased leaps.
- **Real `CPUParticles3D` Systems:**
  - Added soft billboard wheel dust/biome spray, sparkling Fire Truck water mist stream, 3D rainbow celebration confetti bursts, and rising Pinewood campfire smoke—100% compatible with mobile `gl_compatibility`.
- **Version:** `2.0.0` (`version/code=22` in `export_presets.cfg`).
