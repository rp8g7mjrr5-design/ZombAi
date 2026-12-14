Done: **Basics 3, the rest of the draw in about a second**, the `TerrainStream.make` part (ws/builder/terrain-near-shared)
The terrain around you builds about 20% quicker (seed 1126 v3: 172 ms to 140 ms here): the chunks built together share edge heights, and a chunk's triangles read packed arrays. Bit for bit the same ground.

Follow-ups:
- [ ] **The terrain's ground colours, the rest of `TerrainStream.make`** (about 60% of what is left is `Palette.ground_at` per triangle, mostly `IslandGen._biome3`): `_biome3` works out `shape()` twice (once in `inland` for the wobbled `inl`, again for `i`) and `_mount` twice on the marsh-shore path. Inline them once like `_land3` already does and hold it bit for bit to a frozen copy at 40 000 spots on v3 and v4 (`test_world_land_speed`'s way). World file (`island_gen.gd`): check the owner's world thread is quiet first. *Fun: you're swinging an axe the moment you land.*
- [ ] Measure the client's threads on a **release** export before trying them again: on the 4.3 editor binary two GDScript threads ran a pure loop 2x slower than one thread alone (see devlog 2026-12-14), so the near chunks on the WorkerThreadPool were no faster.
