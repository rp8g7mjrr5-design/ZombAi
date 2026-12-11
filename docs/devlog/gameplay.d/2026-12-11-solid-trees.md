## 2026-12-11 — solid-trees (builder)

Trees are solid: the first part of the weekly review's top gameplay item ("trees, boulders and
the beach landmarks are solid", after the owner's walk-through-a-town playtest). Split in three
so it ships in one run: the scatter forest's trunks now; boulders and birches (FloraParts) and the
beach landmarks (BeachProps) next, both need their parts moved to shared first.

- **`ForestScatter` (game/shared).** `Props.scatter` and its helpers moved verbatim from
  game/procgen/props.gd (the server may not read procgen: art-free lint). `Props` is now a thin
  forwarder (same consts, same functions) so WorldBuilder, Flora and every test keep working.
  The roll is untouched: `var_to_str` of both is the same (unit test). `WorldCache` writes
  `ForestScatter._cache` now.
- **`MoveSolids.tree_solids()` / `tree_box(it)`.** One box per ash, pine and snag: half
  `TRUNK_HALF` 0.30 x scale (between the drawn six-sided trunk's flats 0.31 and corners 0.36),
  2.4 m x scale tall (a snag 0.6 as thick, 1.5 as tall), turned by the tree's rot. Rocks of the
  scatter are knee-high (top 0.38 to 0.66 m over the ground) and stay stepped over, the same
  rule as `RUIN_MIN_TALL`. Filed with the ruins in `_ruin_grid` (4 m cells) by
  `_refresh_ruins`, so `push_out`, `along` (arrows), `near` and `all` see them, and
  `floor_at`/`off_ground` (every bot, every position) still never roll the forest.
- Cost: the server's `use_world` already calls `MoveSolids.all()`, which now also rolls the
  scatter once a world (the client has it from the world cache or its own build already).
- Tried a dead-on walk test that wanted you stopped short of the trunk: a turned square deflects
  a head-on walk to one side and you slide round, which is fine in play (you go round a tree).
  The test now asks that you are never inside and never pass straight through.
- `test_gameplay_move_solids` counted `all()` as just the benches: it now subtracts the trunks.
- Bot: `gameplay_solid_trees` (bot *_6 walks at the nearest trunk and past it, never inside it);
  `gameplay_move_solids` already fails anyone standing in any solid, trunks included.

Known: a body standing where a trunk now stands (an old save logged out in a tree) is pushed out
on its first step, as with ruin walls. Birches, boulders and beach landmarks are still
walk-through; follow-ups in the backlog note.
