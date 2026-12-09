### Countryside dressing (generator v4)

- New `procgen/country_dressing.gd` (`CountryDressing`), client-only like the field walls and road dressing, v4 islands only (`enabled()`); v3 builds an empty node.
- `spots()` draws one candidate per 95 m grid cell (rng `seed * 7019 + 43`), keeps 60%, and picks a kind from the cell's biome table (`BY_BIOME`). Every draw happens per cell whether it's kept or not, so cells never shift each other. Seed 1126 gets about 230 spots and 1080 parts.
- `_ok` keeps each spot (by its `REACH`) clear of the spawn plot, roads, rivers, water, ruin sites, field-wall runs and resource nodes.
- Kinds: haycocks (a new cone mesh, `RuinCone`), scarecrow, plough, skeps, standing stone, barrow, stone circle, dead tree, fallen log. Colours come from Palette and RuinKit, all s < 0.45.
- `build()` chunks each layer as `Country*` with `Chunks.build`; `Chunks.RANGES` gained the five Country layers (180 to 280 m).
- What didn't work: haycocks as stacked boxes read as crates, so they became cones. The first barrow turf was lawn-green against the moor; it's now dry grass going to heath.
- Not solid: players walk through these, the same as field walls.
- Shots: `/mnt/project-files/world/countryside/`.
