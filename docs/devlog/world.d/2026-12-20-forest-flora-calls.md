## 2026-12-20 — forest-flora-calls

### Basics 3: fewer calls in the forest's and flora's looks
Builder run, 2026-12-20 (the 07:07 Chicago slot). Item: world "fewer calls in the forest's and
flora's looks" (follow-up from #725). Client's Basics 3 items still need `client.gd`, which the
owner's open #667 and #700 change, so they were skipped again; no owner branch touches the
scatters.

**What a player feels:** a fresh island (every player's after the 7 January wipe) lands a little
sooner. Honestly small: the forest gets about 0.1 to 0.3 s quicker, the flora within the noise.

**What changed:**
- `ForestScatter._island_try`: `_kingdom_try` written for islands. It reads `WorldGen._L` through
  `IslandGen.ground`, `biome_for`, `shape` (the open sea), `wood_or_field` and `surely_field`
  straight, samples the road raster inline (`WorldGen._sample`), takes `near_sand_at`'s two quick
  outs inline (only `_sand_within` is still called) and asks `ResourceNodes.any_near`.
  `_kingdom_try` stays for v1 kingdoms.
- `FloraSpots._island_try(mode, mask)`: `_try` for the three kingdom scatters on islands
  (birch, boulder, flowers), with each kind's `spot`, `ground` and `fits` callables written out
  (the birch's eight shore probes read `IslandGen.surely_dry` / `ground` straight). `_try` and its
  callables stay for Ashgrove and v1 kingdoms.
- `FloraSpots._place_marsh` (v3+ islands only, serial) checks `marsh_at`'s fen gate inline per
  cell and reads `IslandGen.marsh_at` / `ground` and `any_near`.
- `ResourceNodes.any_near(pos, r)`: `not near(pos, r).is_empty()` without `all()`'s config
  compare (which builds a Dictionary per call), the list or the sort; about half `near`'s cost.

**Bit for bit:** `test_world_forest_flora_calls` holds each island try to the general one,
try for try (`var_to_bytes` equal) on v4 1126 3 km, v4 7, v3 5 and v2 1126, `any_near` to `near`
at 20,000 points (half of them by a node), and the marsh walk to a frozen copy of the old one on
v4 and v3. Mutations (road clear +0.05, birch probe -0.3 m, flowers' slope 0.49) fail it. The
older whole-scatter tests (`test_world_props_speed`, `test_world_flora_speed`) still pass. A
`str()` fingerprint of `Props.scatter()` and `FloraParts.spots()` on five worlds was unchanged.

**Timings** (this 4-core box, editor binary, noisy: the same run swings 15%):
- Serial, 40,000 tries on v4 1126: forest 1.80 s to 1.35-1.65 s; boulders 1.30 to 1.17 s;
  flowers 0.47 to 0.38 s; birches 1.33 vs 1.50 s (noise; v3 1.49 to 1.27 s).
- Threaded, inside `generate()` on v4 1126: birches about 0.33 s, boulders 0.09 s, flowers 0.22 s,
  palms 0.08 s, marsh 0.31 to 0.26 s.
- `tools/time_first_landing.gd` GV=4, two runs each: `Props.scatter` 962/790 ms before, 676/661
  ms after; `FloraParts.spots` 865/979 before, 887/776 after. Whole landings 7.1-8.6 s either way
  (the noise is bigger than the gain).

**Why it's small:** with the calls round it gone, `IslandGen.ground` itself (`_land3`, about
16 µs a read here) is most of what a kept spot pays, three reads each (the spot and its slope),
and `biome_for` another 7.5 µs. The next lever is inside `_land3` (backlog note), or a bound that
skips the birches' inland tries (the birch scatter always runs all 12,740 tries on v4 1126: it
wants 637 and finds 133).

**The island file does not roll:** none of the changed files are in `WorldCache.sources`' key
(spots are unchanged anyway).

**No bot behaviour:** nothing a player does changed, only how fast the same island is rolled;
the bot test's island phases roll it as before.
