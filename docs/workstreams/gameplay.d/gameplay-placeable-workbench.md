Done: **Basics 2: a workbench you build on the island** (ws/builder/placeable-workbench)
A hand recipe (4 ash, 4 pine, 2 stone) you set down with B; works like the spawn bench for everyone, one per player, saved on the character (migration 0009), protocol v15.

Follow-ups:
- [ ] **Placed benches as camera solids** (world): `WorldSolids` for each placed bench, so the action camera never ends inside one.
- [ ] **A smoke shot of a placed bench at noon and night** (qa/client): a `--place-bench` hook like `--open-workbench`.
- [ ] **Load every saved bench at server start** if a bench that only comes back with its owner feels wrong (a world-level read of `characters.bench` on the current world).
