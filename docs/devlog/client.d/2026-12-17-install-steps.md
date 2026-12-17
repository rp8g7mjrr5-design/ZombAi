Client backlog, Basics 3, "`install`'s biggest step (follow-up from #702): `NodeProps.set_world_plan`
is about 19 ms of `install`'s 43 ... Measure what `plan_fits` itself costs before cutting."
Builder run, 2026-12-17 17:07 Chicago.

**What a player feels:** a return landing is about 30 ms quicker on this 4-core box (more on a
slow laptop): the camera's solids and the forest's plan are taken from the island file in a
fraction of the time. Small, but it is the biggest piece of `install` left, and it is free.

**Measured first, and the item's guess was wrong.** A fresh process per run, each of `install`'s
steps timed once in its order (`/tmp` script, seed 1126, 3 km, v4, a file written by
`tools/time_return_landing.gd`): `NodeProps.set_world_plan` 0.5 ms (its `plan_fits` 0.15 ms once
warm). The 19 ms in my last note must have counted something else on the first call (the node
layout being unpacked then, or the solids' script compile). The real order was:
`WorldSolids.set_packed` 27 to 33 ms, `WorldBuilder.set_scatter_world_plan` 7.5, `node_layout`
6, `Flora.set_world_plan` 3.5 to 4.3, `MoveSolids` 3, `RuinKit` 2.5, the rest under 1 ms each.

**What shipped**
- `WorldSolids._fits` (14 ms to 3 ms): the per-solid loop read `p.kind[i]`, `p.source[i]`,
  `p.kinds.size()` through the Dictionary every step. Now `_ascending` walks `col_at` and
  `grid_at` through typed locals, and `_within` checks `kind`, `source` and `grid_ids` by the
  first and last of a sorted copy (sorted in the engine). Same verdict for every case; the
  broken-list test gained five cases (runs out of order, an index below zero or past the end at
  the other end of the list).
- `WorldSolids.set_packed` no longer cuts an Array a grid cell (7,247 slices, about 6 ms): a
  packed cell keeps its number, `near()` slices that cell's run of `grid_ids` when the camera asks.
  `set_all` and `_build` still file Arrays; `near()` reads either. `_clear` forgets the runs.
- `WorldBuilder.scatter_counts` (7 ms to 3 ms on 9,000 items): plain int counters, one
  Dictionary read an item, instead of a `match` adding into a Dictionary.
- Totals: `set_packed` 27 to 33 ms down to 5 to 6 ms. Every `install` step summed, first call,
  two fresh runs each: before 48 and 59 ms, after 23 and 26 ms. About half of `install` gone.

**Not done:** `node_layout`'s 6 ms and Flora's 4 ms (follow-up in the backlog note).
`near()` now does one `slice` a cell for a packed grid: a few small allocations a camera query,
the same as the old Arrays cost to read; no change you can measure.

**Next self:** the island file's read behind the login screen is still the biggest return
landing win, and still waits on `client.gd` (owner PRs #667 and #700 both change it).
