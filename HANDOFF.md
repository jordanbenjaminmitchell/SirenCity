# Siren City v1.9.8 — Architecture, Building Collisions & Performance Update

- **Building Visual Overhaul:**
  - Upgraded all 10 Downtown buildings with stone plinth foundations, ground shadow skirts, corner pilasters, mullioned framed windows, compact awnings, and pitched gable/hip roofs, chimneys, bell towers, cupolas, and civic domes.
  - Upgraded Downtown perimeter ring buildings into varied-height pitched-roof townhouses.
  - Upgraded outer-zone landmarks: pitched-roof Suburbs homes with porches & windows on all sides, stacked-log Pinewood Cabin with A-frame roof, gambrel-roof Red Barn & banded Silo, modern sloped-glass Airport Terminal, stepped Quarry Crusher, and striped conical Circus Big-Top.
- **Smooth Building Collisions:**
  - Replaced sharp 90-degree building `BoxShape3D` colliders with 8-sided chamfered `ConvexPolygonShape3D` prisms so vehicles glide around corners effortlessly.
  - Repositioned Downtown yard trees to eliminate tight U-shaped pockets behind parked cars.
  - Fixed wall-sticky yaw recovery (turning away from a wall is never blocked) and added a sustained-wall-contact latch so vehicles bounce once on fresh impact and slide smoothly with zero repeated thumping.
- **Mobile Smoothness & Performance:**
  - MultiMesh-batched all static outer-zone geometry in `WorldZones.gd` (~80% fewer mobile draw calls).
  - Shared primitive meshes in `Toys.gd` and object-pooled dust puffs, water drops, and mud tracks in `ToyBox.gd`.
  - Upgraded `AStarGrid2D` to a 2m throttled grid (4x fewer nodes, exact world-meter output).
  - Cached 2D `StyleBoxFlat` UI objects and burst/horn audio streams, toggled `visible = false` on inactive/distant `OmniLight3D` nodes, distance-culled far zone animations (>85m), and smoothed touch steering & camera follow.
- **Version:** `1.9.8` (`version/code=20` in `export_presets.cfg`).
