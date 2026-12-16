Done (part): "Basics 3, the rest of a return landing", the nodes' layout (`node_layout`), the biggest piece left of the file's Variant decode (claude/project-thread-p276j6)
The resource nodes' layout rides in the file as flat packed arrays (`NodeLayoutPack`); its decode went from about 129 ms to 7 ms on a 4-core box, a return landing about 60 ms quicker.

Follow-ups:
- [ ] **Basics 3, the rest of the return landing's decode** (after the packed layout): `coast` (35 ms on the same box, 19,778 {layer, xform, color}), `move_solids` (31 ms) and `flora_ranked` (19 ms), packed the way `NodeLayoutPack` and `WorldSolids.packed()` did (the reader keeps the packed arrays; `CoastDress` and `FloraParts` are `WorldCache.ROOTS`, so keep the packing outside them or the island file is rolled again), then `MoveSolids.all`'s 75 ms. *Fun: you're swinging an axe the moment you land.*
