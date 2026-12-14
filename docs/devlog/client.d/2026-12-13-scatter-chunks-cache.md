# The scatter forest's chunks come back from the island's file (ws/builder/scatter-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13.

**Picked because:** no playtest bugs, `main` green, no builder PRs open and no open owner PRs.
The load is still on the brief's list of unfinished basics, and the client backlog's top item
named the scatter forest as the next layer, biggest first among those outside the owner's
world-thread files (road ruts, field walls and country dressing are theirs; their branches
pushed since 2026-12-10 touch `loot.gd`, `ruin_kit.gd`, `island_gen.gd`, `gloam.gd`,
`zombai_view.gd`, never `world_builder.gd`, `world_cache.gd` or `chunks.gd`). It is on the live
v3 island, so players feel it today.

**Measured first** (headless, this box, seed 1126 at 3 km, v3, the forest already rolled):
`WorldBuilder._props()` 218-240 ms over four builds, about 115 ms of it `scatter_layout()`
(every trunk, crown lobe, pine tier and rock of 1,800 items) and the rest splitting and filling
chunk buffers.

**What changed:**
- `WorldBuilder.scatter_plan()` is `Chunks.plan` per scatter layer; `scatter_world_plan()`
  memoises it and makes it again if the config or the rolled forest changed. `Props.scatter()`
  hands out a *copy*, so the identity check is against `ForestScatter._cache` (the first try
  compared copies and re-planned every call; caught by the "planned once a world" check).
- `set_scatter_world_plan` takes a plan from the file only if every layer is whole and holds
  exactly as many parts as `scatter_counts(Props.scatter())` says (ash 1 trunk + 2 lobes, pine
  1 + 3 tiers, snag 2 trunks, rock 1), a count, not a re-roll.
- `WorldCache` keeps it as `scatter_chunks` under the solids' key (`WorldSolids` already
  reaches `WorldBuilder`). No `FORMAT` bump: a file from before is read and gets the forest
  added once (`scatter_read`), like the flora and node chunks.

**Result** (same box and seed): `_props()` 218-240 ms before; from the plan 82 ms on the first
build of the session (mesh bakes and materials warming) and 35-36 ms after. So about 0.15-0.2 s
off every return landing; first landings unchanged (planning costs what the old build did).

**Tests:** `test_client_scatter_chunks.gd` (the plan draws exactly the old split, counts match
the layout, a re-roll plans again, cut-short plans refused). The file round trip went into
`test_client_flora_chunks`' existing one instead of a second 1050 m island roll: as its own
test it cost 18 s of unit time, folded in it costs about nothing.

**Next self:** the remaining big costs are `TerrainStream.make` (about 195 ms, not a chunk
layer, would need its own cache of heights or meshes) and the owner's world-thread layers. The
35 ms left in `_props()` is mostly `scatter_meshes()` (four `Emberlight.bake` calls) and
`Props.scatter()`'s 1,800-entry copy; not worth chasing.
