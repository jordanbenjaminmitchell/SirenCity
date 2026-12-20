# Siren City v1.9.9 — Kenney CC0 3D Asset Kit Integration

- **33 Unified CC0 3D Models (`models/`):**
  - Added curated, self-contained GLB models (embedded colormap textures) from Kenney's CC0 3D packs (*City Kit Commercial*, *City Kit Suburban*, *City Kit Industrial*, *Car Kit*, and *Nature Kit*):
    - 10 distinct sculpted Downtown commercial buildings (`comm_a.glb` .. `comm_l.glb`).
    - 6 pitched-roof Suburban homes (`sub_a.glb` .. `sub_f.glb`) across Sunny Suburbs, Pinewood Cabin, and Downtown perimeter townhouses.
    - 4 industrial/landmark models (`ind_terminal.glb`, `ind_crusher.glb`, `ind_barn.glb`, `ind_silo.glb`) for Skyport Airport, Sunstone Quarry, and Meadow Farm.
    - 5 sculpted vehicle models (`car_sedan.glb`, `car_suv.glb`, `car_taxi.glb`, `car_hatch.glb`, `car_van.glb`) for parked cars and AI traffic.
    - 8 sculpted nature models (`tree_oak.glb`, `tree_detailed.glb`, `tree_pine_tall.glb`, `tree_pine_round.glb`, `tent_open.glb`, `campfire_stones.glb`, `rock_a.glb`, `rock_b.glb`).
- **Auto-Fitting Loader (`scripts/ModelKit.gd`):**
  - Caches `PackedScene`s, measures exact mesh AABBs, centers XZ, snaps bottoms flush to `y = 0.0`, and scales every model cleanly inside its chamfered building collider footprint.
- **Warm Daylight & Soft Shadow Polish:**
  - Tuned directional sun tint, soft shadow blur, and sky-tinted ambient lighting so the unified 3D models pop cleanly on mobile `gl_compatibility`.
- **Automated Verification:** Added GLB instantiation assertion (#19) to `tests/collisions.gd`.
- **Version:** `1.9.9` (`version/code=21` in `export_presets.cfg`).
