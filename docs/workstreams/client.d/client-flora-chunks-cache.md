Done (part): "Basics 3, the rest of the draw in about a second", the flora layer (ws/builder/flora-chunks-cache)
`Flora.build` draws from a chunk plan kept in the island's file: about 300 ms to 50 ms on a return landing (seed 1126, 3 km).

Follow-ups:
- [ ] **Basics 3, the next layer:** `TerrainStream.make` (about 195 ms), the scatter forest (`WorldBuilder._props`, about 170 ms), `RoadRuts.build` (about 155 ms), and on v4 `FieldWalls.build` (about 400 ms) and `CountryDressing.build` (about 230 ms). The scatter forest, road ruts, field walls and country dressing can go through `Chunks.plan` / `Chunks.build_planned` the way Flora does now (one layer per PR, biggest first; check the owner's world thread is quiet in those files).
