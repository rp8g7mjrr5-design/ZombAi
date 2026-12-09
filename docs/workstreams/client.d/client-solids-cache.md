Done (part): **Basics 3, the rest of the draw in about a second** (ws/builder/solids-cache)
`WorldSolids` kept in the island cache under its own key: about 0.32 s off each landing on the live island.

Follow-ups:
- [ ] Basics 3, the rest: `Flora.build` (measure on seed 1126 at 3 km first) and the part index pass (keep each part's node in `NodeParts.layout`).
- [ ] If the solids' 110 ms read matters, pack them flat (PackedFloat64Array columns) in the file.
