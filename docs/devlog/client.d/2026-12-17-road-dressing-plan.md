Client backlog, Basics 3, "`install`'s next steps (measured 2026-12-17, seed 1126 v4, first call):
`NodeLayoutPack.packed_ok` plus `set_world_layout` about 6 ms, `Flora.set_world_plan` about 4 ms,
`MoveSolids` and `RuinKit` about 3 ms each. Measure each check's loop before cutting."
Builder run, 2026-12-17 (the 17:07 Chicago extra run's slot; ran after the last note).

**What a player feels:** on a v4 island (live from the 7 January wipe) a return landing no longer
walks every king's road again to place its milestones and crosses: about 35 ms off, on this
4-core box. Small, free, and the same shape as every other plan in the file.

**Measured first.** Fresh processes, seed 1126, 3 km, v4, a file from `tools/time_return_landing.gd`:
- `install` with every step timed in place (a local copy with prints, not shipped): node layout's
  `packed_ok` 5 to 7 ms, `WorldSolids.set_packed` about 5, `set_scatter_world_plan` 4 to 5,
  `Flora.set_world_plan` 3.5 to 4.3, `MoveSolids` 3.5 to 4, `RuinKit` 2 to 3, the rest under 1.
  Careful: running from source, `install`'s `solids_id()` and `path()`'s `key()` hash the
  sources again on every call (about 190 ms each here); a release reads them baked. Time the
  steps, not `install` or `read_data` whole, or you'll chase the hash.
- Inside `NodeLayoutPack.packed_ok`: the sort of a copy of 79,321 part indices is 4 of its 5 ms;
  the 18 `count()` passes 1.3 ms. A GDScript min/max loop was 2.5 ms and `Array(idx).max()/min()`
  3.2 ms, so neither beats the sort by enough to be worth it. Left; follow-up in the backlog note.
- Inside `Flora.plan_fits`: about 3,600 chunks over 15 layers, two type-checking passes each
  (`Chunks.plan_ok`, then the ranks); about 1 microsecond a chunk. No cheap C++ path for
  "every element is a Vector2i / PackedFloat32Array" on Godot 4.3 that doesn't log an error.
- The read itself (`_read_pieces` alone, no hashing): about 60 ms, the Arrays of Dictionaries
  (`props` 22 ms, `flora` 17, `node_spots` 16 to decode) setting the floor on 4 cores.
- The draw after it: `Flora.build` 44 ms, `_props` 40, **`RoadDressing.build` 36**, `NodeProps.build`
  16, `Motes.build` 11. Of those, only the road dressing was still rolled from nothing every
  landing (`spots()` 39 ms of height, river, road and node lookups along every road; 62 spots).

**What shipped**
- `RoadDressing.plan()` / `world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()`
  and `layout()`, the same as `CountryDressing`'s: `{spots, layers: {layer: Chunks.plan}}`;
  `build()` draws `Chunks.build_planned` from it (the old `Chunks.build` was that already, so the
  draw is identical; the test checks buffer for buffer). `LAYERS` names the four road layers.
- `WorldCache`: a `road_chunks` piece, `roads_read`, planned in `roll()` and in `warm()`'s
  write-back. No FORMAT bump: an older file has no `road_chunks`, so it is planned once and
  written back (tested). `solids_id` already hashes `road_dressing.gd` (WorldBuilder reaches it).
- `RoadDressing.build` on a return landing: 36 ms to 1.2 to 1.7 ms. Draw totals 187/204 ms
  before, 191/182 after (noisy; the step itself is the clean number).
- `tests/unit/test_client_road_chunks.gd`: the plan draws what the old build drew, v3 plans
  nothing, a broken plan is never taken, the file gives it back and an older file adds it once.

**Why not the item as written:** every `install` step left is a few milliseconds of GDScript type
checks over data the file's key already vouches for; I found no cut that kept the checks honest
and saved more than a millisecond or two. The road dressing was a bigger, plain win on the same
landing, so I took it and wrote the measured `install` numbers down for whoever comes next.

**Next self:** the island file's read behind the login screen is still the biggest return-landing
win and still waits on `client.gd` (owner PRs #667 and #700). After that, the draw's
`Flora.build` and `_props` (about 40 ms each) are the biggest left.
