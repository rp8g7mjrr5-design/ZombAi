Done: "Basics 3, `move_solids` packed" (the rest of the return landing's decode), and with it most of `MoveSolids.all`'s 90 ms (claude/project-thread-7epujl, claim `claim/builder-move-solids`)
Every movement solid (ruins, forest, flora, beach, nodes) and both of their grids ride in the island file packed; a solid is made only when a body comes near it. A return landing's movement solids went from about 125 ms to under 1 ms.

Follow-ups:
- [ ] `BeachProps.build` (about 40 to 53 ms on a return landing) as a chunk plan in the file, like `Flora.world_plan` (still open from the coast note). *Fun: you're swinging an axe the moment you land.*
- [ ] The next biggest pieces of a return landing after this (seed 1126, 3 km, v4, `tools/time_return_landing.gd`): `WorldCache.warm` about 150 ms and `Motes.build` about 25 ms; time them before picking.
