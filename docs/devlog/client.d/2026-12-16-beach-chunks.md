# The beaches' chunks in the island file (ws/builder/beach-chunks)

Client backlog, "Basics 3, the rest of a return landing, after the decode", its first piece:
`BeachProps.build` (40 to 53 ms of a return landing) as a chunk plan in the island file, like
`Flora.world_plan`. Builder run, 2026-12-16 10:07 Chicago.

**What a player feels:** the beach is there a little sooner when you come back to your island.
Small on its own (about 45 ms), but it is the biggest draw step that was still worked out part
by part on every return landing.

**What changed:**
- `BeachProps.chunk_plan()` sorts the landing beaches' parts and then the coast (straight from
  `CoastPack` when held, else `CoastDress.parts()`) into each layer's 128 m chunks and fills the
  buffers with `Chunks.instance_buffer`, in exactly the order the old `build()` used, so every
  chunk holds the very instances in the very slots (held by a test: the file's plan equals a
  fresh plan from the packed coast and from the plain coast).
- `world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()` like Flora's. The
  plan is remade when the config, `BeachGen.all()` or the coast it came from is another object
  (`_now()` reads `CoastPack._world` or `CoastDress._parts` without rolling anything).
  `plan_fits` checks every layer is a whole `Chunks.plan_ok` plan and that parts are there
  exactly when the world has beaches.
- `build()` draws from the plan: same node names, positions, ranges (`Chunks.set_range` with
  BeachProps' own `RANGES` and `CHUNK`), shadows and materials as before. BeachProps keeps its
  own chunk size and ranges, so it does not use `Chunks.build_planned` (that reads the shared
  `Chunks` tables).
- `WorldCache`: `beach_chunks` in the snapshot, `beach_read` under the solids key (WorldSolids
  reaches BeachProps), planned in `roll()` and in `warm()`'s write-back. A file without it, or a
  broken one, is still a good island: planned fresh and written back once.
- This changes `solids_id` (BeachProps is in WorldSolids' reach), so every player's next landing
  rebuilds the solids and chunk plans once (about a second); the island is kept.

**Result** (seed 1126, 3 km, v4, this 4-core box, unbaked id): `BeachProps.build` 46 to 48 ms
on main against 3.4 to 5.1 ms with the plan. `WorldCache.warm` was about 1.0 s on both on this
box (it is noisy here, and the id isn't baked), so the extra 1 to 2 MB in the file didn't show.

**Held by** two new `test_client_world_cache` tests: the plan comes back from the file and equals
fresh plans from the packed and the plain coast, counts every beach and coast part once, and
`build()` puts a chunk per key at its centre with the old shadows; a file with none, a broken
one or an empty one keeps the island, plans fresh (the same) and writes back once.

**Next self:** per the backlog item, time `WorldCache.warm` (about 150 ms with a baked id) and
`Motes.build` (about 25 ms) with `tools/time_return_landing.gd` and cut the biggest.
