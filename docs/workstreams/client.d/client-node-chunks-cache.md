Done (in part): "Basics 3, the rest of the draw in about a second" (ws/builder/node-chunks-cache)
The resource nodes' chunk buffers ride in the island's file: `NodeProps.build()` on a return landing went from about 230 ms to about 50 ms (seed 1126, 3 km, v3). The part index pass this item named is gone with it.

Follow-ups:
- [ ] The same for the next draw costs on a return landing (seed 1126, 3 km, this box): `Flora.build` about 270 ms, `TerrainStream.make` about 195 ms, the scatter forest (`WorldBuilder._props`) about 170 ms, `RoadRuts.build` about 155 ms; on v4 also `FieldWalls.build` about 400 ms and `CountryDressing.build` about 230 ms. Keep each chunk's buffer in the file the way `NodeProps.chunk_plan` does, under `solids_id` if the drawing script is in `SOLIDS_ROOTS`' reach. Flora, road ruts, field walls and country dressing are files the owner's world thread works in: check it is quiet first.
