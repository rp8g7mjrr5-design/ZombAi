Done: "Basics 3, the rest of the draw in about a second", the road ruts layer (ws/builder/road-ruts-cache)
`RoadRuts` draws from a chunk plan kept in the island's file; about 0.13 s down to 2 ms on a return landing (seed 1126, 3 km, v3).

Follow-ups:
- [ ] **Basics 3, the rest of the draw in about a second** (follow-up from the rut, wall and country dressing chunks caches): solids, resource nodes, flora, the scatter forest, the road ruts and v4's field walls and country dressing are cached now. Next on a return landing (seed 1126, 3 km): `TerrainStream.make` about 195 ms (not a chunk layer: measure heights against mesh building first, then cache whichever costs), then time a whole return landing on v3 and v4 to see what is left. *Fun: you're swinging an axe the moment you land.*
