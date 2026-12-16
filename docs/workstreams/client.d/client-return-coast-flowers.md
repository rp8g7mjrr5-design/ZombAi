Done (part): "Basics 3, the rest of the return landing's decode", `coast` and `flora_ranked` packed (claude/project-thread-7cli82)
The coast (`CoastPack`) and the wildflowers' ranked layout (`FloraRankPack`) ride in the file as flat arrays and BeachProps draws the coast straight from them; a return landing about 60 ms quicker.

Follow-ups:
- [ ] **Basics 3, `move_solids` packed** (the rest of the return landing's decode, now its biggest piece, about 20 to 45 ms on a 4-core box, 1.7 MB): the ruins' and nodes' movement solids as packed arrays with their grids, made Dictionaries only when a query reaches their cell (the way `WorldSolids.set_packed` did). It is shared code the server runs every step, so keep `push_out`, `near` and `along` answering the same, held by a test, and run a bot test. Then `MoveSolids.all`'s 90 ms. *Fun: you're swinging an axe the moment you land.*
- [ ] `BeachProps.build` (about 53 ms on a return landing) as a chunk plan in the file, like `Flora.world_plan`. *Fun: the same.*
