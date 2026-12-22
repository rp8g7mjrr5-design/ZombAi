Done: "Island draw calls under 300" (part of "v4 ready to freeze", which stays open) (ws/builder/far-ground-pieces)
The island's ground is joined into 128 m pieces as it streams in and its gatherable trees are in 384 m pieces: the worst views measured went from 408 calls and 592k triangles to 297 and 479k. Left of the item: landing times on all five seeds.

Follow-ups:
- [ ] **Room for you and the dead in the island's draw calls**: the island's scenery alone reaches 297 of 300 on its worst view (seed 7's first woodcutter's hut), without players, walkers or UI. `island_budget.gd --parts` says what leads (the ground is about 50, the nodes 40 to 50, the flora 25 to 30). *Fun: a steady frame rate with a pack on you.*
