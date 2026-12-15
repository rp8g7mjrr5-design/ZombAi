Part done: "Generator v4's first landing, the layout", its `node_spots` and cold `BeachProps` follow-ups (claude/project-thread-93gdc9)
Node spots read only the locations near each spot (a 64 m grid) and the walk off the sand reads the ground last: v4 1,030 to 780 ms, v3 760 to about 600 ms, spot for spot the same. The cold `BeachProps` is no longer a v4 cost (same on v3 and v4 since #647).

Follow-ups:
- [ ] **Basics 3, the first MultiMesh build of a landing** (found here): `BeachProps.build()` takes about 850 ms when it is the first draw in the process and 45 ms after the others, on v3 and v4 alike, so the cost is the first draw's one-off, not the beach. Find what the first `MultiMesh` or `layer_material` pays (a shader compile, the rendering server's first buffers) and whether it can start while the rolls run.
- [ ] `node_spots`' tree walk off the sand: its first `near_sand` on every ash and pine (about 2,700 on seed 1126, about 60 us each, 160 ms) is most of what is left; `IslandGen.surely_dry` over the whole `SAND_CLEAR` disc could answer most of them without the ring.
