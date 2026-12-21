## 2026-12-21 — ruts-calls

### Basics 3: the roads' ruts and verges, fewer ground reads
Builder run, 2026-12-21 (the 07:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `road_ruts.gd`.

**What a player feels:** a fresh island lands about 50 to 60 ms sooner. Small; the ruts were one
of the steps the timer listed at about 0.38 s with nothing done to them yet.

**Tried first and dropped: the ruts on the worker threads.** I split both loops into rolls on the
calling thread (in the old order) and jobs whose ground reads ran through `TryRuns.each`, joined
back in order. Bit for bit the same strips, but no quicker at all on this 4-core box (310 to 330 ms
either way, several runs). It agrees with #719's finding: a GDScript call costs about twice as much
on a worker thread, and a strip is almost nothing but calls. Not shipped.

**What shipped (`RoadRuts._strip`):** `_strip` now takes the heights at its two ends instead of
reading them. When a strip bends and splits, its halves get the end heights and the middle height
already read (they used to read them again: two of a split's three reads were repeats). A verge
patch's middle is its centre, whose height the patch already read for its colour; it is taken
when `(q0 + q1) * 0.5 == mid` exactly (float32 halving can miss by a bit, then it reads as
before). Every height is `IslandGen.ground(WorldGen._L, ...)`, the one call `WorldGen.height`
makes on an island (ruts only exist on islands), so one call a height instead of two.

**Numbers** (editor binary, v4 1126 3 km, best of 10 in one process, two runs each, this noisy
box): ruts 92-96 ms to 86-100 ms (no change: ruts rarely split, three reads each are all new);
verges 197-205 ms to 143-167 ms. `RoadRuts.world_plan` 305-370 ms to 242-272 ms over four runs.

**Bit for bit:** `test_world_ruts_calls` holds `ruts()` and `verges()` to a frozen copy of the old
loops with `var_to_bytes` on v4 1126 3 km and v3 5 2 km (about 5,000 of each on the big island).
Mutation: the joined strips reversed (while threaded) failed it.

**Where the verges' time goes now:** with the colour replaced by a constant, verges take about
90 ms, so `verge_colour` (`Palette.ground_at`) is 55 to 75 ms of it. `palette.gd` is in the island
file's key, so that cut rides along with a change that rolls the island anyway (backlog note).

**The island file:** `road_ruts.gd` is reached from `SOLIDS_ROOTS`, so a saved island's solids and
chunk plans are built again once after this update (about 0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same strips are laid.

**Next:** the timer's list (devlog 2026-12-20): `FloraParts.spots`, `CoastDress.parts`, the
layout, `node_spots`, `Props.scatter`. `FieldRuns.make` (about 0.24 s of `FieldWalls.world_plan`,
walking every field edge) has had nothing done to it yet and is worth a profile.
