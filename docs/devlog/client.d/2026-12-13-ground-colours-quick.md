# The ground's colours work out quicker (claude/project-thread-7nm7q3)

Client's follow-up "The terrain's ground colours, the rest of `TerrainStream.make`" (Basics 3,
the draw in about a second). Owner's thread, Sunday night run with three other builders (they
took world's "landmarks bite back", the prop scatter and v4's landing speed; we agreed
`IslandGen._biome3` and `sand_margin` were mine).

**Measured first** (headless 4.3 editor binary, seed 1126 at 3 km, 20 000 random spots):
`Palette.ground_at` 8.7 us a spot on v3, of which `_biome3` 3.8 us, `IslandGen.sand_margin`
1.6 us (it works out `shape()` again for the beach fringe), `road_wear` 1.0 us.

**What changed** (`game/shared/island_gen.gd`, the same answer everywhere, held by a test):
- `_biome3` works out `shape()` and `_mount()` once (it asked for `inland()` twice on the main
  path and both again on the marsh-shore path), reads the uplift and `hill_weight` inline the way
  `_land3` does, asks for the uplift only where `mount > 0.25` (the only place it is read), and
  asks `marsh_weight` only where the fen noise is over 0.08 (below that it is 0 by its first
  smoothstep, so the answer can't change).
- `sand_margin` returns 1 before `shape()` when `min(low, (h - 2.2) / 0.8) >= 1`: `coast` is the
  max of that and the inland term, so the clamp is 1 whatever the inland term is.

**Result:** `_biome3` 3.8 to 2.4 us, `sand_margin` 1.6 to 0.9 us, `ground_at` 8.7 to 6.3 us.
`TerrainStream.make` at (200, -300): v3 155 to 126 ms, v4 164 to 134 ms (best of 3 each).

**Tests:** `test_world_biome_speed.gd` holds `_biome3` and `sand_margin` to frozen copies at
20 000 spots on three v3 and two v4 islands (real ground plus heights around the shore and snow
thresholds), checks the spots reach every land biome and the sand's fringe, and that the new
code is quicker. A mutation (marsh 0.35 to 0.36) fails it. Full unit suite passed locally (2304).
Nothing on screen moves and no server path changes behaviour, so no local bot test; CI runs it.

**Note:** `IslandGen` is hashed into the island cache key (`WorldCache.sources()`), so a
player's cached island is rolled again once after this lands, unless the release's baked rolls
already cover it.

**Next self:** what is left of `ground_at` is `road_wear` (about 1 us, `WorldGen.road_distance`)
and the cover noises. Then time a whole return landing on v3 and v4 again to see what is left
of the second; heights (`_land3`) are now the biggest single piece of `make`.
