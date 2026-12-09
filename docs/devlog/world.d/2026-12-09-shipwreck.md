## Shipwreck (v4)

- `IslandGen.WRECK` (grade 2, radius 16, count 1.5) and `_place_wrecks` (seed*5227+151), placed after the burning grounds.
  - Like the fishing village it faces the sea (local +z toward the wet sand), but it picks the spot nearest the wet sand that still leaves `WRECK_WET` (4 m) past the pad, so it lies on the beach.
  - The first pass wants `shore` ground; the second takes any ground by the sea, for islands with narrow beaches. Seed 1126 takes the second pass: both its wrecks lie on the farmland just behind the beach.
- `RuinKit._wreck_hull` builds the hull in its own frame and then rolls and sinks it.
  - Pieces: a keel, stem and sternpost, and ribs every 1.05 m (a floor plus a futtock, some broken short).
  - Strakes over two ribs to a run: the sea side keeps 85% of its planking; the land side's upper strakes keep only 35%, so the ribs read from inland.
  - Also deck beams and a mast stump. About 120 to 160 parts; the test caps it at 220.
  - `_wreck_mast` is the fallen spar, its splinters, the yard and the rigging. The sail reuses `fallen_sail`.
- The plan has `bare` rects under the hull and in its lee. `Grass.growth`'s shore branch returned marram before checking `is_bare`, so it now checks first. That looks-only change applies on every generator, but no v3 plan has bare on a shore.
- Tried and dropped: the fishing village's "furthest back from the wet sand" put the first wreck in the forest.
- Test: `test_world_shipwreck.gd`.
- Next: `Loot.PLACES.shipwreck` (cloth, rope as plant fibre, waterskin, a stone maul).
