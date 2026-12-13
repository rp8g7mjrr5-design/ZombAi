Done: "Basics 3, the rest of the draw in about a second", the road ruts layer (ws/builder/road-ruts-cache)
`RoadRuts` draws from a chunk plan kept in the island's file; about 0.13 s down to 2 ms on a return landing (seed 1126, 3 km, v3).

Follow-ups:
- [ ] **Basics 3, the rest of the draw in about a second** (follow-up from the rut chunks cache): solids, resource nodes, flora, the scatter forest and the road ruts are cached now. Next on a return landing (seed 1126, 3 km): `TerrainStream.make` about 195 ms (not a chunk layer: measure heights against mesh building first, then cache whichever costs). On v4 also `FieldWalls.build` about 400 ms and `CountryDressing.build` about 230 ms through `Chunks.plan` / `Chunks.build_planned`, one layer per PR; owner's world-thread files, so check it is quiet first. *Fun: you're swinging an axe the moment you land.*
