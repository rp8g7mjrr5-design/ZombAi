## 2026-12-21 — field-runs-reads

### Basics 3: the field walls' runs, fewer reads
Builder run, 2026-12-21 (the 10:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `field_runs.gd`. Picked `FieldRuns.make` because the
last note named it (about 0.24 s of `FieldWalls.world_plan`, nothing done to it yet).

**What a player feels:** a fresh v4 island lands about 0.1 to 0.2 s sooner (editor binary, this
noisy 4-core box). The server's first feeding-ground lookup (`Gloam.feeding_grounds`) gets the
same cut, and on Ashgrove and v2/v3 worlds it no longer walks the fields at all.

**Where the time went** (editor, v4 1126 3 km): one look along a field edge read the ground three
times (`_ground_ok`'s own `WorldGen.height`, `biome_at`'s, and the loop's `last_h` for the next
look's slope), at about 9 to 11 µs each. Worse, every look that passed the other checks measured
all 123 ruin sites, about 53 µs a look, more than everything else together.

**What shipped (`FieldRuns.make`, `_cut`, `_ground_ok`):**
- One `IslandGen.ground(WorldGen._L, ...)` a look (what `WorldGen.height` calls on an island),
  handed to the slope, the water line and `IslandGen.biome_for`. The look at t = 0 stands exactly
  on corner `a` (`a + dir * 0.0`), so it takes the corner's height.
- A corner's height is read once into a dictionary; up to four edges look at each corner.
- Each edge keeps only the sites whose keep-clear ring comes within a metre of the segment
  (`Geometry2D.get_closest_point_to_segment`); a look lies on the segment to within float noise,
  so a dropped site can never turn a look down. The kept ones run the exact old test.
- The checks are pure, so their order changes no answer: the spawn ring, road and river (about
  2 µs each) now go before the biome.
- `make()` returns `[]` where `enabled()` is false. Its only other reader, Gloam, passes it to
  `CountrySpots.spots_of`, which returns `[]` under the very same condition.

**Numbers** (editor, best of 4 in one process, old copy loaded beside the new): 1126 3 km 300-350
ms to 126-160 ms; seed 7 2 km 86-130 to 46-65; seed 42 1.5 km 59-63 to 31-34. The first cut (one
read a look plus the corner cache, no site filter) alone was only about 20% off; the site loop was
the real cost.

**Bit for bit:** `test_world_field_runs_reads` holds `make()` to a frozen copy of the old walk with
`var_to_bytes` on three v4 islands (1126 3 km, 7 2 km, 42 1.5 km; 327, 167 and 84 runs).
Mutation: shrinking the site filter's slack to -3 m fails all three.

**The island file:** `field_runs.gd` is reached from `SOLIDS_ROOTS` (through `FieldWalls`), not
the rolls' `ROOTS`, so a saved island's solids and chunk plans are built again once after this
update (about 0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same walls are found.

**Next:** the timer's list (devlog 2026-12-20): `FloraParts.spots`, `CoastDress.parts`, the
layout, `node_spots`, `Props.scatter`. Worth a look for the same pattern: any other pass that
loops over all of `WorldGen.ruin_sites()` per look (`CountrySpots._ok` does, per candidate spot).
