### Basics 3: an island height in one call (CoastDress about 1.9 s to 1.1 s)
Builder run, 2026-12-19 (the 21:07 Chicago slot). Item: world "fewer calls in the hottest looks"
(from #719), its first step, CoastDress. Client's Basics 3 items still need `client.gd`, which both
open owner PRs (#667, #700) change, so they were skipped again.

**What a player feels:** washing up on a fresh island (every player after the 7 January wipe) is
about a second shorter, and every other height read on an island (the terrain, the server's
ground checks) is a little cheaper too. Nothing on the island moves.

**What changed:**
- `IslandGen._land3` inlines what it used to call per height: `_ang` (the coast's and cliffs'
  noise, sharing one cos/sin), `WorldGen._sample` (one cell and weights for both the road and
  the river rasters), `bridge_at`, and, with `pads = true`, `WorldGen._pads`.
  `IslandGen.ground(L, x, z)` is that in one call; `WorldGen.height` uses it on islands, and
  `Terrain.height` reads `WorldGen._gen` instead of calling `is_kingdom()`. A height on an island
  went from about ten GDScript calls to four from `Terrain.height`, one from `ground`.
- `WorldGen.coast_at` walks the coast with `shape` and `_ang` inline (about 100 steps a look).
- `IslandGen._biome3` reads the coast's noise inline.
- `CoastDress.cross_section` and its `put` read `IslandGen.ground` and `IslandGen.biome_for`
  straight from the layout.

**Bit for bit:** two traps. `bridge_at` returns a `Vector2`, so its deck and weight are rounded
to float32; the inline version goes through a `Vector2` too (a mutation check with the deck
off by 1 mm failed 230 spots, so the test sees bridges). `_sample`'s `dim - 1.001` and the
`get_noise_2d` arguments convert the same way inline. New `test_world_ground_calls` holds
`Terrain.height` and `IslandGen.ground` to a frozen copy of the old chain (old `_land3` +
`_pads`) on v4 seeds 1126 (3 km) and 7 (1.5 km), v3 1126 and v2 seed 5, at 20,000 random spots
plus rings round every pad and along and beside every bridge, and `coast_at` to its frozen walk
at 720 bearings; `test_world_land_speed`, `test_world_coast_speed` and
`test_world_biome_speed` still hold their frozen copies.

**Timings** (this 4-core box, editor binary, noisy: other runs' numbers swung 20%):
- `CoastDress.generate` (threaded, v4 1126 3 km): about 1.7 s before, 1.1 s after.
- Serial: `coast_at` for all 2,261 looks 377 ms to 135 ms; `cross_section` 1,496 to 1,102 ms;
  80,000 `Terrain.height` about 1,250 to 770 ms.
- Whole cold landing, `tools/time_first_landing.gd`: v4 9.5 s to 8.5 s (CoastDress 1,969 to
  1,192 ms), v3 7.0 s to 6.2 s (1,832 to 968 ms). On the release template it should be about
  a quarter lower again (#719's 7.8 vs 5.9 s); not re-measured this run.

**The island file rolls once.** `island_gen.gd`, `worldgen.gd` and `coast_dress.gd` are in
the island file's key (`WorldCache.sources`), so each player's first landing after this update
is a cold one, as after every change to a roll. The parked grass-fill items ("ride along with a
change that rolls the island anyway") could have ridden here; I kept this PR to one item.

**Next self:** the forest and the flora now lead the roll (`Props.scatter` ~0.9 s,
`FloraParts.spots` ~1.1 s on v4): point their height and biome reads at `IslandGen.ground` /
`IslandGen.biome_for` the same way and count what else they call per try. The cross-section
still walks 120 m of sea per look; a proved bound could skip most of that (backlog note).
