Done: **Basics 3, the rest of a return landing, after the decode**, its first piece: "`BeachProps.build` ... as a chunk plan in the island file, like `Flora.world_plan`" (ws/builder/beach-chunks)
The beaches' and coast's chunk buffers ride in the island file: `BeachProps.build` 47 ms to about 4 ms on a return landing.

Follow-ups:
- [ ] **Basics 3, the rest of a return landing, after the beaches** (follow-up from ws/builder/beach-chunks): time `WorldCache.warm` (about 150 ms with a baked id) and `Motes.build` (about 25 ms) with `tools/time_return_landing.gd` (seed 1126, 3 km, v4) and cut the biggest. *Fun: you're swinging an axe the moment you land.*
