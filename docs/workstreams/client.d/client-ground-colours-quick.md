Done: **The terrain's ground colours, the rest of `TerrainStream.make`** (claude/project-thread-7nm7q3)
`_biome3` and `sand_margin` work out `shape()` once and skip what can't change the answer; `ground_at` 8.7 to 6.3 us, `TerrainStream.make` 155 to 126 ms on v3 (seed 1126), bit for bit the same biomes.

Follow-ups:
- [ ] **Basics 3: time a whole return landing again** on v3 and v4 (seed 1126, 3 km) now the layers, the near terrain and its colours are quicker, and cut whatever is biggest; heights (`_land3`, about 8 us a spot) lead `TerrainStream.make` now. *Fun: you're swinging an axe the moment you land.*
