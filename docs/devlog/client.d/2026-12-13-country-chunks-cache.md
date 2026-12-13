# The country dressing comes back from the island's file (ws/builder/country-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (17:07 extra run).

**Picked because:** no playtest bugs, `main` green (its last red, ee978c5, was the Zombai grab
check the integrator's #625 fixes), no builder PRs open. The owner's open PRs are the crouch
(#631) and the basics run bot (#632), and claude/project-thread-39jwzl (move solids) is pushed:
none touch `country_dressing.gd` or `world_cache.gd`, and the owner's world-thread branches all
merged by 2026-12-10 (`country_dressing.gd` last changed in #584). The client backlog's top item
names `CountryDressing.build` (about 230 ms on v4) as the last chunk layer; it follows the field
walls' pattern exactly, so it fits a run. `TerrainStream.make` (live on v3) is next but needs a
measure of heights against mesh building first.

**What changed:**
- `CountryDressing.layout()` is the old build's instances by layer; `plan()` is
  `{"spots": spots(), "layers": {layer: Chunks.plan}}`; `world_plan()` memoises it per
  `WorldGen.config()`, and `build()` draws it with `Chunks.build_planned` (the same nodes: one
  per layer that has parts, sorted, as before).
- The spots ride in the plan, so `spots()` after a return landing doesn't roll the cells again.
- `plan_fits`: every layer one of `LAYERS` (new const: the five `Country*` layers the parts can
  land in) with `Chunks.plan_ok`, every spot a known kind with a Vector2 pos, float yaw, int seed;
  nothing on a world below v4; spots and layers both empty or both not.
- `WorldCache` keeps it as `country_chunks` (after the walls in `roll()` and `install()`, since
  the dressing keeps off the walls' runs), `country_read` flags it. No `FORMAT` bump: older files
  are read and get the dressing added once. The file's solids key covers the code
  (`WorldSolids` reaches `WorldBuilder`, which names `CountryDressing`); `CountryDressing` is not
  in the rolls hash (now checked in `test_client_world_cache`).

**Result** (headless, this box, seed 1126 at 3 km, v4, walls planned first, plan round-tripped
through `var_to_bytes`, 448 spots, 318 KB uncompressed): the old path (roll spots, dress, chunk)
286 ms; `build()` from the plan 9 ms. The first `build()` in a fresh process again showed about
0.68 s of one-off mesh set-up a real landing pays elsewhere; not counted. First landings
unchanged; the gain lands with the 7 January wipe (v4 only).

**Tests:** `test_client_country_chunks.gd` (the plan draws exactly the old split per layer,
planned once a world, spots ride along, v3 plans nothing, eight kinds of bad plan refused, and a
v4 1050 m island's file round trip including an older file without the dressing). The flora and
wall chunk tests now forget the dressing too; the flora one checks its (empty, v2) plan is read.
Client-only, nothing on screen changes, so no bot test locally; CI runs the full one and smoke.

**Next self:** on a return landing the chunk layers are all cached now. Left: `TerrainStream.make`
about 195 ms on v3 (measure `WorldGen.height` vs mesh building first, then cache whichever
costs). Then measure a whole return landing end to end on v3 and v4 to see what else is left of
"about a second".
