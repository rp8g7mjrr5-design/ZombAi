## 2026-12-18 — boulder-field-skip

### Basics 3: the boulders (and the forest's open-ground trees) skip fields that can't hold them
Builder run, 2026-12-18 (the 07:07 Chicago slot). Item: world backlog, "Basics 3, the boulders'
field skip" (follow-up from #674). Client's Basics 3 items above it in the other backlogs all
need `client.gd`, which both open owner PRs (#667, #700) change, so they were skipped.

**What a player feels:** a first landing on a fresh island (every new player, every wipe) sets
its scene about 40 ms sooner. Small; every boulder and tree is where it was.

**Measured first** (4.3 headless, 4-core box, seed 1126 at 3 km, a copy of the boulders' loop
with timers, not shipped). The boulders were 140 to 170 ms (v3, v4), 4,143 tries for 900
boulders on v4: 1,409 in the open sea (5 ms), 1,278 on land that is wood_or_field's "field" away
from the heart (every one turned away by `_is_kingdom_forest_ground`; 2,483 of 5,356 land tries
in a wider sample, none ever kept), 377 other biome no's, and the 900 kept, which cost **95 ms**
on their own (the slope's two heights 24 ms, `near_sand_at` 20 ms, nodes and blockers 13 ms, the
first height and biome most of the rest). So the field skip can only take the field tries'
ground reads, about 20 to 25 ms, not the "about 100 ms" the item hoped.

**What shipped**
- `IslandGen.surely_field(L, x, z)` (and `WorldGen.surely_field`): true only where `_biome3` can
  never say forest, pine hills, stone hills or snow. It is wood_or_field's "field" (same sums),
  `_mount` at most 0.25 (so the heart's own stone-hill rule can't fire, and only ground over the
  snow line could make stone hills), and a **ceiling** over `_land3` under `SNOW_LINE`: the sum
  with uplift, ridge and knolls at 1 and no road softening, plus a dune where the ridge reaches,
  then any bridge deck and pad height in reach (the marsh, beach, sea, lakes and rivers only pull
  it toward ground far under 38 m). About 3.5 us a call against about 20 us for a height and a
  biome. On the live island the highest sure-field ground sampled is 24 m.
- `FloraSpots`' kingdom boulders pass `_not_surely_field` as `_scatter`'s ground-free `spot`
  look. Same RNG draws, only tries the old order turned away skip.
- `ForestScatter`: a try whose keep roll is in [`KINGDOM_FIELD_KEEP` 0.16, `KINGDOM_OPEN_KEEP`
  0.32) is kept only in a wood or on the stony hills, so it skips a sure field too (about 2,000 of
  16,500 ground reads at seed 1126; the call is made only in that keep band, or it would cost
  as much as it saves). Tries at or over 0.32 keep the cheaper wood_or_field check.

**Result:** boulders, ten interleaved runs in one process: v3 median 127 to 122 ms, v4 154 to
145 ms (minimum 144 to 127). The forest's gain (about 2,000 reads times about 17 us, less the
calls) is lost in this box's ±20% wall-time noise; by counts it is about 25 ms. Spots identical:
the forest and flora frozen copies in `test_world_forest_rolls` and `test_world_flora_speed` and
`test_world_shore_probe` still pass on v3 1126 and v4 7.

**Rolls the island file once.** `island_gen.gd`, `worldgen.gd`, `forest_scatter.gd` and
`flora_spots.gd` are all in `WorldCache`'s key, so players' cached islands are rebuilt once after
this lands (a first landing instead of a return one). The key already rolled on 17 December
(#711), and nearly every world PR rolls it, so I didn't hold it back; but this is the kind of
small win the integrator might rather batch. Say so in the digest if it should wait next time.

**Tests:** new `test_world_boulder_skip.gd` (6): the promise against the real ground and biome
on v3 1126, v4 1126, v4 7 and v4 42 at 4 km (no wrong answer, ground always under the snow line,
about half the land answered); round every pad of v4 1126 and up the heart's slopes; no promise on
v2, a kingdom or Ashgrove; `KINGDOM_FIELD_KEEP` is the most `KINGDOM_KEEP` gives a non-wood,
non-stony biome; the same boulders with and without the skip; and the skip is taken on over a
third of the boulders' land tries. Mutation check: `surely_field` with the heart's limit at 0.9
and the ceiling's slack at -30 m fails three of them. Full unit suite run locally (see PR).
Shared world code only, no server rule, protocol or save change, so no local bot test (CI runs it).

**Not done:** calling `surely_field` on every forest try with keep >= 0.16. Most of those are
woods, where it answers false after one noise or several; by the per-call costs (about 12,000
calls) it would cost about what it saves. Estimated from counts, not timed.

**Next self:** the boulders' kept tries (95 ms) are what is left; the slope's two heights and the
beach ring there are the same reads the forest pays per tree. Batch with other first-landing work.
