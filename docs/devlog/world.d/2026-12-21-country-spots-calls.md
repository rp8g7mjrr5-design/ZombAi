## 2026-12-21 — country-spots-calls

### Basics 3: v4's country spots, fewer calls
Builder run, 2026-12-21 (the 13:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `country_spots.gd` (#667 touches `gloam.gd`, which
calls `CountrySpots.spots_of`, but not this file). Picked it because the last note named it:
`CountrySpots._ok` measured every ruin site and every field wall run for each candidate spot.

**What a player feels:** a fresh v4 island lands about 70 ms sooner (editor binary). Small, but
one of the steps the timer lists with nothing done to it yet. The server's feeding-ground lookup
(`Gloam.feeding_grounds`) shares the code and gets a little quicker too (19 to 16 ms).

**Where the time went** (editor, v4 1126 3 km, this run's landing timer: `CountryDressing.world_plan`
154 ms of a 5.9 s editor landing): `CountrySpots.make` was about 110 ms of it. Every kept spot that
passed the spawn check measured all 123 sites and then all 327 wall runs (`_seg_dist` each), and
read the ground twice in calls through WorldGen (its own height, then `biome_at`'s and `_ok`'s).

**What shipped (`CountrySpots.make`, `_near_lists`, `_ok_at`):**
- Before the walk, every site's and wall run's keep-clear box (grown by `MAX_REACH` 9 m, the stone
  circle, plus a metre and a cell of slack) is listed on each cell of make()'s own 66 m grid. A
  spot is drawn inside its cell, so a site or wall left off the cell's list is farther than any
  kind's reach and could never turn it down. `test_the_near_lists_cover_every_kind` holds
  `MAX_REACH` to the widest `REACH`.
- One `IslandGen.ground(WorldGen._L, ...)` a look (spots only exist on v4 islands), handed to
  `IslandGen.biome_for` and the node check; the six dry-land reads call IslandGen directly.
- `ResourceNodes.any_near` instead of building and sorting `near()`'s list (make() calls
  `ResourceNodes.all()` first, since `any_near` doesn't).
- `_ok` became `_ok_at` (nothing outside the file called it).

**Numbers** (editor, three calls in one process, all within 1 ms of each other): 1126 3 km
109-111 ms to 41 ms; seed 7 2 km 33.6 to 17.4 ms.

**Bit for bit:** `test_world_country_spots_calls` holds `make()` and `spots_of("feeding_ground")`
to a frozen copy of the old walk with `var_to_bytes` on three v4 islands (1126 3 km, 7 2 km,
42 1.5 km). Mutation: dropping the walls' lists changes 1126 from 448 to 471 spots. Shrinking the
lists' slack to minus 6 m changed nothing on 1126, which says how much room the slack has, not
that it is loose.

**Unit run:** 2661 passed. One earlier full run had a timing flake in
`test_world_shore_probe` ("birches grow quicker", 298 against 270 ms on this busy box); nothing
here touches the birches, and it passed on the next run.

**The island file:** `country_spots.gd` is reached through `CountryDressing` from the solids'
roots, so a saved island's solids and chunk plans are built again once after this update (about
0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same spots are found.

**Next:** the timer's list: `FloraParts.spots`, `CoastDress.parts`, the layout, `node_spots`,
`Props.scatter` (this run's editor timings: 862, 893, 465, 388, 747 ms, a noisy first pass).
