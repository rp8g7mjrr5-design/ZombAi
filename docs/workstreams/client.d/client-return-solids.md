Part done: "Basics 3, the rest of the draw in about a second: time a whole return landing on v3 and v4", its `MoveSolids.all` follow-up (claude/project-thread-twirpz)
The ruins' and resource nodes' movement solids ride in the world file (`MoveSolids.world_plan`, under `solids_id`): `MoveSolids.all` on a return landing about 300 ms to 80 ms (v4) and 155 ms to 72 ms (v3).

Follow-ups (keep in the same item):
- [ ] `MoveSolids.all`'s last 75 ms on a return landing: filing the ruin and node grids (about 37 ms) and the forest's trunks (18 ms). The grids could ride as cell -> index arrays into the kept lists (a Variant copy of the grid would duplicate every solid per cell).
