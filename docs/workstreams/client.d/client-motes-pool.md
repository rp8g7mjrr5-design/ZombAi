Done: **Basics 3, the rest of a return landing, after the beaches** (follow-up from ws/builder/beach-chunks): timed `WorldCache.warm` and `Motes.build`, cut `Motes.build` (ws/builder/motes-pool)
`Motes.build` 50 ms to 15 ms from packed arrays and one buffer; the timing tool now times `WorldSolids.ensure` (what the client calls), which takes a false 140 ms off its draw total.

Follow-ups:
- [ ] **Basics 3, the terrain's first chunks on a return landing** (follow-up from ws/builder/motes-pool): `TerrainStream.make` is now the biggest draw step (200 to 340 ms on seed 1126, 3 km, v4): about half `Terrain.height`, half `Palette.ground_at` per triangle. Keep the near chunks' heights around where you logged out in the island file, or the ground colours per chunk, and measure with `tools/time_return_landing.gd`. *Fun: you're swinging an axe the moment you land.*
- [ ] Basics 3, the island file's read (follow-up from ws/builder/motes-pool): `WorldCache.read_data` is 170 ms (zstd and `bytes_to_var`) and `install` 63 ms with a baked id; find the biggest pieces of the snapshot by size and decode time before choosing. *Fun: the same.*
