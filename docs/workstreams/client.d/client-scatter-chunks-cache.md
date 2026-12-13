Done: "Basics 3, the rest of the draw in about a second", the scatter forest layer (ws/builder/scatter-chunks-cache)
The scatter forest (`WorldBuilder._props`) draws from a chunk plan kept in the island's file; about 0.22 s down to 0.035 s on a return landing (seed 1126, 3 km, v3).

Follow-ups:
- [ ] **Basics 3, the rest of the draw in about a second** (follow-up from the scatter chunks cache): solids, resource nodes, flora and the scatter forest are cached now. Next on a return landing (seed 1126, 3 km): `TerrainStream.make` about 195 ms and `RoadRuts.build` about 155 ms; on v4 also `FieldWalls.build` about 400 ms and `CountryDressing.build` about 230 ms. Road ruts, field walls and country dressing go through `Chunks.plan` / `Chunks.build_planned` like Flora and the forest, one layer per PR; they are files the owner's world thread works in, so check it is quiet first. *Fun: you're swinging an axe the moment you land.*
