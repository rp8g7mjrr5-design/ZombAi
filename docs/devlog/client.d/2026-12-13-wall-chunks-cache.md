# The field walls come back from the island's file (ws/builder/wall-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (21:07 run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open, no open owner PRs (only
the integrator's #625, test-only). The client backlog's top item names `FieldWalls.build` (about
400 ms on v4) as the biggest chunk layer left. Owner's world-thread files: every non-`ws/` branch
pushed since 2026-12-10 (tar kiln, bell pits, blows land, legged, compass camp, winded walk) leaves
`field_walls.gd` alone; its last change on `main` was #581 (2026-12-10). It only draws on v4, so
the gain lands with the 7 January wipe, not today; `TerrainStream.make` (about 195 ms, live on v3)
is next and needs measuring first (heights vs mesh building), which wouldn't fit beside this.

**Measured first** (headless, this box, seed 1126 at 3 km, v4): `runs()` 233 ms (walking every
kept field edge, a dozen ground looks per probe), `layout()` about 100-120 ms (7,929 stones,
1,401 hedge clumps), `Chunks.plan` 10 ms. The first `build()` in a fresh process also showed
0.45-1.3 s of one-off node and mesh set-up that a real landing has already paid elsewhere, so
I don't count it.

**What changed:**
- `FieldWalls.plan()` is `{"runs": runs(), "FieldWalls": Chunks.plan, "Hedges": Chunks.plan}`;
  `world_plan()` memoises it per `WorldGen.config()`, and `build()` draws it with
  `Chunks.build_planned` (the same nodes, and still no node for an empty layer).
- The runs ride in the plan because `CountryDressing` keeps its scatter off them:
  `set_world_plan` installs them into `runs()`'s cache too, so the dressing doesn't walk the
  fields again on a return landing either.
- `plan_fits`: both layers `Chunks.plan_ok`, every run a wall or hedge between two Vector2s, no
  runs on a world below v4, and no stones when there are no runs. No count check (counting means
  laying); the file's solids key covers the code (`WorldSolids` reaches `WorldBuilder`, which
  names `FieldWalls`) and the config is in the file name.
- `WorldCache` keeps it as `wall_chunks`, `walls_read` flags it. No `FORMAT` bump: older files
  are read and get the walls added once. On v2/v3 the plan is empty and still read.

**Result** (same box and seed, plan round-tripped through `var_to_bytes`): `FieldWalls.build()`
2 ms from the plan, `runs()` 0 ms after. So about 0.35 s off every return landing on a v4 island;
first landings unchanged.

**Tests:** `test_client_wall_chunks.gd` (the plan draws exactly the old split per layer, planned
once a world, the runs ride along, v3 plans nothing, bad plans refused, and a v4 1050 m island's
file round trip including an older file without walls). `test_client_flora_chunks` now forgets
the walls too and checks the (empty, v2) plan is read. Full unit suite locally: 2259 passed.
Client-only, nothing on screen changes, so no bot test locally; CI runs the full one and smoke.

**Next self:** left on a return landing: `TerrainStream.make` about 195 ms on v3 (measure
`WorldGen.height` vs mesh building first, then cache whichever costs), and on v4
`CountryDressing.build` about 230 ms (minus the field walk this saves; measure again), the same
`Chunks.plan` treatment, owner's world-thread file, check it is quiet first.
