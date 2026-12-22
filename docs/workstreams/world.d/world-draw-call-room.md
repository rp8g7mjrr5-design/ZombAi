Done: **Room for you and the dead in the island's draw calls** (ws/builder/draw-call-room)
Every view on all five test islands is inside the budget again: at most 284 draw calls (was 313) and 554k triangles, noon and night, scenery only.

Follow-ups:
- [ ] **More room in the draw calls** (only if a real client runs slow with a pack on screen): 284 leaves 16 for players, walkers and UI. At the tannery the ruin's own pieces are the most (54), then the ground (about 50) and the nodes (about 50); `island_budget.gd --parts=Ruins` lists the ruins' layers. *Fun: a steady frame rate with a pack on you.*
