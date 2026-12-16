# The ground's first chunks ride in the island file (ws/builder/terrain-start)

Client backlog, the follow-up from ws/builder/motes-pool: "the terrain's first chunks on a return
landing: `TerrainStream.make` is now the biggest draw step (200 to 340 ms)". Builder run,
2026-12-16 10:07 Chicago (extra run).

**What a player feels:** the island is there about a fifth of a second sooner when you come back
to it. With the motes, beaches and solids already cut, the draw of a return landing on seed
1126's 3 km v4 island went from about 400 ms to about 190 ms on this box.

**Choice.** My last note offered two ideas: keep the heights round where you logged out, or
cache `Palette.ground_at` per chunk. Measured first: `make()` only ever builds round
`WorldGen.spawn_point()` (WorldBuilder calls it with no start), 19 chunks on that island, and
wrapping 19 finished chunks' arrays in meshes is 1.4 ms. So the simplest thing that is bit for
bit the same is to keep the **finished surface arrays** (vertex, normal, colour; 61.5 KB a chunk,
1.17 MB plain, 413 KB zstd) rather than heights or colours and rebuild the rest: no new maths to
keep in step with `TerrainMesh`, and nothing left to work out. Decoding the piece costs about
1.5 ms of `read_data`.

**What changed:**
- `TerrainStream.world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()`, the
  same shape as the other chunk plans: `{config, cells, arrays}`, worked out together sharing
  edge heights exactly as `make()` does. `plan_fits` checks the config, that the cells are the
  ones `make()` would build first now, and that each chunk has whole vertex, normal and colour
  arrays. A world built whole (Ashgrove) plans no cells.
- `make()` with no start and a plan that fits wraps the plan's arrays; any start given, or no
  plan, works them out as before.
- `WorldCache`: `terrain_start` in the snapshot, `terrain_read` read under `solids_read`
  (`SOLIDS_ROOTS` reaches `TerrainStream` and `TerrainMesh` through `WorldBuilder`, checked),
  rolled in `roll()` (so a first landing's `make()` reuses it, no double cost) and added to the
  write-back-once list. **The key doesn't change:** nobody's island rolls again; a file from
  before gets the piece added once, like the beaches' chunks did.

**Timed** (`tools/time_return_landing.gd`, GV=4, seed 1126, 3 km, three runs): `TerrainStream.make`
14.3 to 14.9 ms (was 185 to 235 ms here, 200 to 340 ms in my last note); draw total 188 to 198 ms.
The 14 ms left is the spawn point, `_start_cells`' check and the material.

**Held by** `test_client_terrain_start` (the plan is each chunk's own build bit for bit; `make()`
from the plan builds the same chunks in the same order, under a quarter of the time; a plan for
another world, other chunks, a short or broken chunk is refused; Ashgrove plans nothing) and two
new `test_client_world_cache` tests (the chunks come back from the file and equal a fresh plan;
a file without them, or with a broken one, keeps the island and adds them once).

**Next self:** the biggest step of a return landing is now the file read itself (`read_data`
about 130 ms, `install` 63 ms). Also unchecked: a return landing far from the spawn. `make()`
builds round the spawn, not round you, so the ground under a player who logged out inland
comes from the streaming thread; the shore cover probably hides it, but look on the real client
(follow-up in the backlog note).
