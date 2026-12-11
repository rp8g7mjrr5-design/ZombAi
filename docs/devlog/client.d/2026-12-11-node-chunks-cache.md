# The resource nodes' chunks come back from the island's file (ws/builder/node-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-11.

**Measured first** (headless, this box, seed 1126 at 3 km, the island's file already read; ms
per call on a return landing): `Flora.build` 230-295, `NodeProps.build` 230-280,
`TerrainStream.make` 195, the scatter forest 160-180, `RoadRuts.build` 155, `BeachProps` 55,
`RuinKit` 14. On v4 also `FieldWalls.build` 400 and `CountryDressing.build` 230. Reading the
file itself is about 1.1 s here when run from source (the live `solids_id` and `rolls_id`
hashes are in that; an exported build reads them baked).

Flora, road ruts, field walls and country dressing were all touched by the owner's world thread
in the last three days, so I left them alone and took the node props (`node_props.gd` and
`world_cache.gd` are not theirs).

**Where the 230 ms went:** 79k parts (4,069 nodes) on the live island: 43 ms for
`part_index` and about 2.5 µs a part to find its chunk and write 16 floats into the chunk's
buffer, plus an `[mmi, slot]` Array per part for `where` and a String key per hidden part.

**What changed:**
- `NodeProps.chunk_plan(lay)`: every layer's chunks as plain data (sorted chunk keys, each
  chunk's ready buffer, parts shown per chunk, and by layout index which chunk, which slot and
  whether hidden, as packed arrays). `world_plan()` memoises it for the world's layout;
  `set_world_plan()` takes one read back (checked part for part against the layout by
  `plan_fits`, never trusted blind); `reset_world_plan()` for tests.
- `build()` draws straight from the plan: one `MultiMesh.buffer` per chunk, nothing per part.
  `where` is now `{layer: {chunks, chunk, slot}}` and `hidden` is `{layer: PackedByteArray}`;
  nothing outside `node_props.gd` read them except one test, which now asks `part_slot()` and
  `hidden_count()`.
- `WorldCache` keeps the plan as `node_chunks` under the solids' key (`SOLIDS_ROOTS` already
  reaches `NodeProps` and `Chunks`, so a change to how they chunk throws only the plan and the
  solids away, never the island). No `FORMAT` bump, no bake change: a file without the plan is
  still read and gets it added once, like the solids (`chunks_read`).

**Result** (same box and seed, three return landings): `NodeProps.build` 234-284 ms before,
48-69 ms after. The file grows from 7.0 MB to 9.8 MB on disk (zstd); its read time stayed
within the noise here (1.12-1.18 s before, 1.13-1.21 s after, from source). So about 0.18 s
off every return landing. First landings are unchanged (the plan costs what the old build did,
once, in `warm()`).

**Didn't do:** the same for Flora and the others (owner's files this week; follow-up filed
with the numbers). The remaining 50 ms of `NodeProps.build` is NodeFx's setup and the seep
lights.

**Next self:** the plan's buffers are shared between builds; `multimesh.buffer = buf` copies,
so the plan is never written through. If you ever hand a plan buffer to something that writes
in place, duplicate it first.
