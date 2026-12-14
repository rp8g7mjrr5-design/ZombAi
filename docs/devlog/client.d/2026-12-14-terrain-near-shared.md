# The terrain near you builds a fifth faster (ws/builder/terrain-near-shared)

Basics 3, "the rest of the draw in about a second", the `TerrainStream.make` part. Builder,
2026-12-14 (morning run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open (only the integrator's
#625, test-only). Owner branches pushed in the last 3 days (crouch, solid nodes, basics run,
ruin walls, blows land) are all merged and none touch `terrain_mesh.gd` or `terrain_stream.gd`.
The client backlog's top item names `TerrainStream.make` (about 195 ms, live on v3) next, with
"measure heights against mesh building first".

**Measured first** (headless editor binary, 4 cores, seed 1126 at 3 km, v3, 19 chunks within
`NEAR`): `make` 172 ms. Heights alone (21 x 21 per chunk, 441 `Terrain.height`) 68 ms. The rest
is the mesh, and most of that is `Palette.ground_at` per triangle (512 a chunk), about half of
which is `WorldGen.biome_for` (`IslandGen._biome3`). `SurfaceTool` itself (adds, normals, commit)
is about 9 ms for the lot. So: heights about 40%, ground colours about 45%, GDScript overhead the
rest. Caching in the island's file doesn't fit: the chunks near you depend on where you land
(a returning player's saved spot), and the whole island's terrain would be tens of MB.

**Tried and dropped: the near chunks on every core.** `TerrainStream.arrays_for` built the first
chunk on the main thread (to make the lazy tables) and the rest as a `WorkerThreadPool` group
task: 172 ms to 158 ms only. A bare test showed why: on this Godot 4.3 editor binary, a pure
GDScript loop (`x += sin(j)`) on 4 pool threads took 700+ ms against 195 ms on one thread, and
even one extra `Thread` beside the main thread made both slower than running them one after the
other. Whatever the lock is (the debug build's script bookkeeping, perhaps), it may not exist in
the release export the players run, but I can't measure that here, so I didn't ship it. Follow-up
filed to measure on a release export before trying threads again.

**What changed** (bit for bit the same ground, held by a test):
- `TerrainMesh.chunk_arrays` takes an optional `shared` Dictionary (grid point in cells from the
  world's corner -> height) and the chunk's corner grid point `at`. Chunks built together read
  and fill it, so a height along a shared edge (and in the AO margin) is worked out once. The
  spots are whole metres from whole-metre corners, so a neighbour asks for exactly the same
  `x, z` and gets exactly the same height. Without `shared` it is the old loop, so the stream's
  own thread is untouched (no unbounded dictionary on a thread that runs all session).
- The triangles read corner positions from one `PackedVector3Array` and their baked light by
  index (`_tri_at`), instead of a lambda making a small `[Vector3, float]` Array for every corner
  of every triangle. Same vertices, colours and order: the AO value goes through the same
  float32 -> float -> `Color` path as before.
- `TerrainStream.make` builds both the near chunks (island) and the whole small world
  (Ashgrove, same order) through `_add_built`, sharing one dictionary.

**Result:** `make` 172 ms to about 140 ms on this box (19 chunks); the unit test's nine chunks
by spawn 78 ms to 61 ms. Heights asked for vs worked out: about a quarter fewer.

**Tests:** `test_client_terrain_build.gd`: a frozen copy of the old `chunk_arrays` and `_tri`;
vertices, normals and colours equal bit for bit on v3 and v4 (spawn, beach, inland, sea) and
Ashgrove (plus a 5-cell chunk); every chunk near spawn built with sharing equals one built alone,
and the sharing really shares; the nine-chunk build is quicker than the old one.
`test_world_terrain_stream` still passes (order, counts, streamed = direct). Client-only, nothing
on screen moves, so no bot test locally; CI runs the full one and the smoke test.

**Next self:** the ground colours are the biggest piece left in `make` (follow-up in the backlog
note: `_biome3` works `shape()` out twice; inline it like `_land3`, held to a frozen copy). After
that, time a whole return landing on v3 and v4 again to see what is left of the second.
