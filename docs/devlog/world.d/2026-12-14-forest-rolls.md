# The forest and the wildflowers skip the ground where a wood or a field can't be (claude/project-thread-9z41sl)

World backlog, "Basics 3, the forest and flora rolls without threads" (follow-up from the shore
probe, #656). Builder 1 of a four-builder round the owner started late on Monday (past the
week's 35-PR cap, on the owner's word); claim `claim/builder-forest-rolls`, not `builder`.

**Timed first** (4.3 editor binary, headless, 4 cores, seed 1126 at 3 km; this box is noisy, so
every number is best of four or five): `Props.scatter` about 980 ms (v3) and 1,170 ms (v4),
`FloraSpots.generate` 1,160 and 1,335. Per step inside the forest on v3 (v4): open sea 89 (109),
the first height 188 (282), the biome 71 (86), the road 13, the slope's two heights 166 (247), the
beach ring 242 (336), nodes 71 (87). Inside the flora: birches about 360, boulders 100, flowers
430, palms 135, marsh 180.

**The idea:** in `_biome3` every rule that reads the height ends in water, shore, marsh, snow or
stone hills; only the hills weight and the moisture bands pick forest, pine hills, farmland or
moor, and they don't read the ground. So `IslandGen.wood_or_field` answers "wood" (never
farmland or moor, at any height) or "field" (never forest or pine hills), with `_biome3`'s own
sums in its order, moisture first (over 0.22 is a wood in every band, the cheapest exit).
- The forest: a try whose keep roll is at or over `KINGDOM_OPEN_KEEP` (0.32, the most any biome
  but the two woods keeps) grows only in a wood, so on "field" it skips the height and biome:
  about 9,100 of the 25,400 land tries on v3.
- The wildflowers: the meadow mask never needed the ground, so it moved ahead of the height read
  (new optional `spot(x, z)` look in `FloraSpots._scatter`), with "not a wood" after it.

Result, best of five: forest 980 to 930 ms (v3), 1,170 to 1,065 (v4); flora 1,160 to 1,045 (v3),
1,335 to 1,165 (v4). About 0.17 s off a first landing on v3 and 0.27 s on v4. The forest's gain
is smaller than the reads it skips because the look itself costs about 2 to 3 us a try (four
noises and an angle) on every land try.

**Tried and dropped:** the birch's own spot skipped where `surely_above(x, z, wl + 5)` proves it
over its band (exact, same birches): 136 to 153 ms, slower, as #656's note said. The floor costs
as much as the read it saves. Don't try it again.

**Held by** `tests/unit/test_world_forest_rolls.gd`: wood_or_field against the real biome on
v3 1126, v4 1126 and v4 42 (12,000 points each, and at nine heights from -1 to 60 m on 3,000
more), "" on v2, a kingdom and Ashgrove; `KINGDOM_OPEN_KEEP` against `KINGDOM_KEEP`; the forest
and the whole flora against frozen copies of the old rolls, spot for spot, on v3 1126 (3 km) and
v4 7 (1.5 km); and the skip really taken on over a quarter of the forest's land tries. No timing
check (this box swings 20% run to run; the frozen copies are what matters). The island file's key
hashes the scripts, so every player's file re-rolls once after this lands, as with #647 and #656.

**Next self:** what's left in the forest is the kept trees' own work, the slope's two heights and
the beach ring (about 400 ms v3, 580 ms v4). The ring asks `surely_dry` 16 times for most trees on
low ground; one exact floor for the whole disc would beat that. See the backlog note.
