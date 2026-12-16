Client backlog, "Basics 3, `move_solids` packed" (follow-up from the packed coast and flowers):
the movement solids were the biggest piece left of a return landing's file decode, and
`MoveSolids.all` the biggest step left of its draw. Builder 2 of a four-builder round the owner
started on 2026-12-16 (early morning, Chicago). Session branch `claude/project-thread-7epujl`;
claim `claim/builder-move-solids`.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, best of three):
`bytes_to_var` of `move_solids` about 38 ms (1.7 MB: 6,587 ruin solids and 3,839 node solids as
Dictionaries), then `MoveSolids.all` about 85 to 110 ms on the landing: the forest's trunks
24 ms (7,360 from the scatter's roll), flora 7 ms, beach 6 ms, filing the walls' grid 40 ms and
the nodes' grid 8 ms. So about 125 ms of every return landing.

**What changed** (`game/shared/move_solids.gd`):
- `world_plan()` packs every list the grids read (ruins, trees, flora, beach, nodes, in that
  order, `PK_KINDS`) as flat arrays (centre, axis and half as `PackedVector2Array`, y0 and y1 as
  float64 pairs, a palm flag byte, node ids as int64) plus both grids as sorted int64 cell keys,
  starts and ids. A cell's ids are in filing order, so push-outs run in the very same order.
- `set_world_plan()` checks it whole (types, lengths, sorted cells and starts, ids inside their
  own lists; native sorts, no GDScript loop over the solids) and takes it without making
  anything. `_ruin_cell` and `_node_cell` read a cell from the grid Dictionary, or under a plan
  find it by `bsearch` and make that cell's solids, memoised (misses aren't). Each solid is made
  once (`_pk_made`) so a cell and a list hold the very same Dictionary, key order and types as
  worked out (held by `var_to_bytes` equality in the test).
- The lists (`ruin_solids()` and the rest) make their whole list only when asked; `all()` makes
  everything. The client's landing now calls the new `ensure()` (files, makes nothing) instead
  of `all()`. The server never takes a plan (it has no world file), so its path is unchanged
  except that an empty cell is a shared read-only `_NONE` instead of a fresh `[]`.
- Any other world drops the plan (`_pk_drop` in every list's and grid's re-roll and in
  `reset_world`).
- An older file's `{ruins, nodes}` plan isn't taken (its `solids_id` is another anyway, since
  this script changed): worked out again and written back packed, once, with the chunk plans.
  This PR changes `solids_id`, so every player's next landing rebuilds the solids and chunk
  plans once (about a second); the island itself is kept (`ROOTS` don't reach `MoveSolids`,
  checked).

**Result**, best of three, same box and file: `MoveSolids` on the landing about 90 ms to 0.3 ms;
`WorldCache.warm` about 180 to 240 ms before against about 150 ms after; `== landing total`
about 800 to 975 ms before against 580 to 630 ms after (a noisy box; call it 0.15 to 0.2 s off).

**Held by** `test_gameplay_move_solids_packed.gd` (4 tests: a plan through bytes gives the
very lists, every grid cell's solids in order, and the same push-outs, near() and along() at
probes by every kind; the landing makes nothing and a query only what it finds; another world
drops the plan; 15 kinds of broken plan are never taken) and the reworked
`test_client_world_cache` test (a return landing pushes out at walls exactly as fresh solids).

**Timing note:** `tools/time_return_landing.gd` and `tools/time_first_landing.gd` now time
`MoveSolids.ensure()` (what the client does). A baked `world_rolls_id.txt` left in
`game/client` makes `test_client_world_cache` fail two tests: delete it after timing.

**Next self:** `BeachProps.build` as a chunk plan (40 to 53 ms), then time again and cut the
biggest; `WorldCache.warm` itself is about 150 ms now.
