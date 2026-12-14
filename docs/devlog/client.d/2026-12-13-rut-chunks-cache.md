# The roads' cart ruts come back from the island's file (ws/builder/road-ruts-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (17:07 run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open, no open owner PRs (only
the integrator's #625). The client backlog's top item names road ruts as the next layer after
the scatter forest (#627). Road ruts are a file the owner's world thread works in, so I checked
it is quiet: every non-`ws/` branch pushed since 2026-12-10 (hay meadows, bell pits, tar kilns,
blows land, legged, compass camp, winded walk) leaves `road_ruts.gd` alone, and its last change
on `main` was #580 on 2026-12-10. Road ruts draw on v3, so the live island gets the gain today.
`TerrainStream.make` (about 195 ms) is bigger but not a chunk layer; it needs its own cache.

**Measured first** (headless, this box, seed 1126 at 3 km, v3): `RoadRuts.build()` 133-140 ms
warm, of it `instances()` about 118-125 ms (4,952 strips, each a height lookup or three plus
`_strip`'s bend splits) and the rest `Chunks.plan` and nodes. 208 chunks.

**What changed:**
- `RoadRuts.plan()` is `Chunks.plan(LAYER, instances())`; `world_plan()` memoises it per
  `WorldGen.config()` (the ruts come from the config alone: roads, bridges, ground, water), and
  `build()` draws it with `Chunks.build_planned`, the same nodes as before.
- `set_world_plan` takes a plan from the file only if `Chunks.plan_ok` and it has strips exactly
  when the world has roads. No count check like the forest's: counting the strips means laying
  them, which is the cost. The file's solids key already covers the code (`WorldSolids` reaches
  `WorldBuilder`, which names `RoadRuts`) and the config is in the file name.
- `WorldCache` keeps it as `rut_chunks` beside the other chunk plans, `ruts_read` flags it. No
  `FORMAT` bump: older files are read and get the ruts added once.

**Result** (same box and seed): 128-134 ms planning, 1-2 ms from the plan (headless; a real
renderer uploads the same 208 buffers it did before). So about 0.13 s off every return landing;
first landings unchanged.

**Tests:** `test_client_rut_chunks.gd` (the plan draws exactly the old split, no shadows still,
planned once a world, a new config plans again, Ashgrove's empty plan, bad plans refused); the
file round trip rides in `test_client_flora_chunks`' existing 1050 m island (1,632 strips there).
Full unit suite locally: 2255 passed. Client-only, nothing on screen changes, so no bot test run
locally; CI runs the full one and the smoke test.

**Next self:** left on a return landing (seed 1126, 3 km): `TerrainStream.make` about 195 ms
(heights or meshes would need their own cache; measure how much is `WorldGen.height` vs mesh
building first). On v4 only: `FieldWalls.build` about 400 ms and `CountryDressing.build` about
230 ms, the same `Chunks.plan` treatment, owner's world-thread files, check it is quiet first.
