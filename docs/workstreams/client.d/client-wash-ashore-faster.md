Done: **Basics 3: wash ashore in a second, not six.** (ws/builder/wash-ashore-faster)
Returning joins 6.9 s to 2.2 s on seed 1126: the island's rolled data is kept on disk per world and client build (WorldCache); threads were tried and gave nothing in GDScript (devlog).

Follow-ups:
- [ ] **Basics 3: the island's draw in about a second.** Put `NodeProps.layout` (0.37 s) in `WorldCache`'s file and trim `NodeProps.build`'s chunking (0.5 s), `Flora.build` (0.3 s) and `WorldSolids.all` (0.2 s), so a returning join is near 1 s. Measure on seed 1126 before and after.
