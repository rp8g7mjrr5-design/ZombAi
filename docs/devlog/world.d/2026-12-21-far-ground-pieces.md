# 2026-12-21: the island's ground in 128 m pieces (ws/builder/far-ground-pieces)

**Picked** the draw call half of "v4 ready to freeze": it has a date (the 7 January wipe), and the
owner's open PRs hold `client.gd`, `server.gd` and `gloam.gd`, which most other top items need.

**Built.** `TerrainStream` still builds, streams and drops 64 m chunks. Once all of a 2 x 2 block's
chunks stand, `join_blocks` swaps them for one mesh holding the same triangles, one block a frame.
A joined block is dropped when all of it is past `DROP`. Ashgrove (built whole) is not joined, so
CI's render baseline doesn't move.

The gatherable trees' pieces went from 512 m to 384 m (`NodeProps.ISLAND_CHUNK_SIZES`). Bigger
ground pieces cull less finely, 15k to 40k more triangles a view, and that took seed 2026's charcoal camp
from about 592k to 621k, over the 600k ceiling. The smaller tree pieces give back more than that.

| Seed, view | Before | Ground only | Ground and trees |
|---|---|---|---|
| 7, woodcutter's hut, night (most calls) | 408 calls, 421k | 311 calls, 428k | 297 calls, 296k |
| 2026, charcoal camp, night (most triangles) | 310 calls, 592k | 249 calls, 617k | 246 calls, 479k |
| 1126, landing 0, noon | 346 calls, 397k | 282 calls, 424k | 290 calls, 376k |
| 1126, quarry, night | 301 calls, 508k | 240 calls, 532k | 245 calls, 453k |

The final sizes were measured on 9 views at noon and night (seeds 7, 1126, 2026): worst 297 calls
and 479k. With the ground alone, 144 sampled frames on seeds 7, 42, 2026 and 31337 had a worst of
290 calls; the final sizes were not rerun over all of those.

**Tried:** 256 m ground pieces: 14 fewer calls at the median, 4 at the worst view, up to 41k more
triangles. 256 m tree pieces: fewer triangles still, but about 20 more calls, four of the 18
frames back over 300.

**Notes to next self**
- `island_budget.gd` used to fill the ground only to 600 m, where the game goes to 680 m. It now
  fills like the game (`TerrainStream.fill`), so the "before" column is slightly kind and its
  shots had gaps on the horizon that players never saw.
- A join costs about 0.3 to 0.5 ms on the main thread (editor binary, software GL).
- Your own figure (about 29k triangles, plus its draw calls), walkers and UI are not in these counts, so 297 has no room to spare.
- `test_world_shore_probe::test_surely_above_is_never_wrong` fails on `main` too when its file runs alone, and passes in the whole suite: it leans on state an earlier test leaves behind. Filed for qa.
- The node plan's script changed, so the first landing after the update rolls the island once more.
- Counts come from software GL; frame time on a real GPU was not measured.
- Unjoined chunks keep their arrays in memory until their block is whole, then let them go.
