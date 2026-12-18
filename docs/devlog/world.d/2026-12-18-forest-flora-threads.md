### Basics 3: the forest's and the flora's tries on the worker threads, same spots
Builder run, 2026-12-18 (the 13:07 Chicago slot). Item: world backlog, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which both open owner PRs (#667, #700)
change, so they were skipped again.

**What a player feels:** a first landing on a fresh island (every new player, every wipe, and
every player once after this lands, because it rolls the island file) sets its scene about half a
second to a second sooner on a 4-core machine. Every tree, rock and flower is where it was.

**Timed first** (`tools/time_first_landing.gd`, 4.3 headless, 4-core box, seed 1126 at 3 km):
v4 roll 8.9 s + draw 0.8 s = 9.8 s; v3 7.4 + 0.6 = 8.0 s (down from 12.8 / 9.4 on 14 Dec). The
biggest steps now: CoastDress.parts 1.7 to 1.9 s (already threaded), FloraParts.spots 1.5 s,
Props.scatter 1.1 to 1.4 s, WorldSolids.all 0.5 to 0.7 s, the v4 layout 0.5 s, node_spots 0.5 s.

**What shipped**
- `TryRuns` (game/shared): a scatter's tries in batches. The rolls are drawn on the calling
  thread in the old order (every try draws all of its rolls before any look, in both loops), the
  pure looks of a batch run in jobs of 64 on `WorkerThreadPool`, each try into its own slot, then
  the caller walks the slots in order and stops where the old loop stopped. The first batch is
  1,024 tries; later ones are sized from the keep rate so far plus 10%, at most 8,192. `warm()`
  fills the lazy state the looks read first (layout, ResourceNodes and its grid, Ashgrove's
  noises, the island's coast floor via the new `WorldGen.warm_reads`), so the threads only read.
- `ForestScatter._scatter_kingdom`: the try is `_kingdom_try`, same looks, same order. Ashgrove's
  forest stays the old serial loop (small, and its frozen copies are many).
- `FloraSpots._scatter` (birches, boulders, flowers): the try is `_try`; the blockers ("flora
  doesn't stack on flora") are asked only in the ordered walk, on the calling thread, since they
  depend on the spots before. Palms and marsh are unchanged (serial).
- `TryRuns.SIDE_BY_SIDE` (static, default true) turns the threads off, for tests and timing.

**Result** (same process, interleaved, three reps; this VM's wall time swings ±30%): forest v4
1.34 to 1.95 s serial vs 0.99 to 1.03 s side by side; flora 2.1 to 3.2 s vs 1.27 to 1.48 s. In
whole-landing runs against a worktree of main: v3 Props.scatter 1.30 to 0.85 s, FloraParts.spots
1.71 to 1.12 s; v4 1.06 to 0.94 s and 1.46 to 1.29 s. So roughly 0.3 to 1 s off a landing here.

**Why not 4 times faster (the real finding).** A bench: 20,000 calls reading one FastNoiseLite
30 times each: serial 70 ms, four threads **106 ms**; reading it through a static Dictionary
(like `WorldGen._L`): 248 ms serial, **497 ms** threaded; pure maths: 394 to 87 ms. Every Variant
copy of a shared Object or Dictionary bumps its atomic reference count, and four cores fighting
over one cache line undo the threads. With each job reading its own copy of the noise, threaded
beat serial (110 to 83 ms). So the looks scale only as far as their pure maths does; CoastDress's
threads hit the same wall. Filed as the world follow-up "the threads that fight over one counter":
pass each job its own copy of the layout instead of reading `WorldGen._L`. Big, so not in this run.

**Rolls the island file once** (`forest_scatter.gd`, `flora_spots.gd`, `worldgen.gd` are in
`WorldCache`'s key, and the new `try_runs.gd` joins it). The server rolls the same forest on its
own worker threads now (MoveSolids reads `ForestScatter.scatter()` and `FloraSpots.spots()`), so a
server start is a little quicker too. No protocol, save or rule change.

**Tests:** new `test_world_try_runs.gd` (3): the forest and flora side by side equal one thread
walking every try on Ashgrove, v3 1126 1.5 km, v4 1126 2 km and v4 7 1.5 km; `each` answers in
order for 0, 1, 64, 65 and 1,000 tries; `batch` never runs past the tries left and stays in
[64, 8192]. The frozen copies of the old loops (`test_world_forest_rolls`, `test_world_flora_speed`,
`test_world_shore_probe`, `test_world_boulder_skip`) still hold spot for spot. Full unit suite:
2,617 passed. Shared world code with no rule change, so no local bot test (CI runs it).

**Next self:** the counter fight above is the lever for everything threaded (CoastDress 1.7 s too).
Measure it on one look first: `Terrain.height` with a per-job layout copy.
