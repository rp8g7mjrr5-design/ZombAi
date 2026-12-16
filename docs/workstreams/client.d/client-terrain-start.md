Done: **Basics 3, the terrain's first chunks on a return landing** (follow-up from ws/builder/motes-pool): "`TerrainStream.make` is now the biggest draw step (200 to 340 ms ...)" (ws/builder/terrain-start)
The 19 chunks `make()` builds round the spawn ride finished in the island file (`TerrainStream.world_plan`, key `terrain_start`): `TerrainStream.make` 185 to 235 ms to about 15 ms on a return landing.

Follow-ups:
- [ ] **Basics 3, the island file's read** is now the biggest step of a return landing (`read_data` about 130 ms, `install` about 63 ms, seed 1126, 3 km, v4): find the biggest pieces of the snapshot by size and decode time before choosing (the terrain's piece is 1.2 MB plain, 1.5 ms to decode). *Fun: you're swinging an axe the moment you land.*
- [ ] The ground where you logged out, if it is not the spawn (TerrainStream.make always builds round `WorldGen.spawn_point()`, not round you): check on the real client whether a return landing far from the spawn waits on the streaming thread for the ground under you, and if so start `make()` at the saved position (and keep that start's chunks instead). *Fun: you never land on a missing ground.*
