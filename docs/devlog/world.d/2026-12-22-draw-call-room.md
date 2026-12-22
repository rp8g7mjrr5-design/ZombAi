### The island's forest and flora in bigger pieces (ws/builder/draw-call-room)

**Picked** "Room for you and the dead in the island's draw calls": four views were over 300, two of
them on the live seed, and the owner's open PRs hold `client.gd`, `server.gd` and `gloam.gd`, which
most other top items need.

**Built.** `Chunks.ISLAND_CHUNK_SIZES`, used by `size_of` on an island only: the forest's trees 128 to
160 m, birches 128 to 256 m, rocks, moss and reeds 64 to 128 m. Ashgrove, and so CI's render
baseline, keeps its sizes. Drawing only: v4's land, props and nodes are the same.

**Measured** (`island_budget.gd`, software GL, Medium, scenery only):

| Seed, view | Before | After |
|---|---|---|
| 1126 ford, night | 313 calls, 462k | 271 calls, 461k |
| 1126 tannery, noon | 297 calls, 424k | 283 calls, 445k |
| 1126 watchtower, night | 268 calls, 500k | 255 calls, 554k |
| 2026 lone grave, noon | 313 calls, 398k (grass not full) | 280 calls, 440k |
| 7 woodcutter's hut, night | 297 calls, 313k | 282 calls, 323k |

Every view on seeds 1126, 7, 42, 2026 and 31337, noon and night, 674 frames at the final sizes:
worst 284 calls (2026 windmill, night), worst 554k triangles (1126 watchtower, night).

**Found:** `island_budget.gd` counted a meadow that was still filling. `Grass` builds a few ms of
cells a frame, and after a jump across the island five frames were not enough: up to 26k triangles
short on every view but the first. It now fills in one frame. Triangle counts in older notes are
that much too kind; their draw calls are right.

**Tried**
- Trees at 192 m: no fewer calls than 160 m and up to 37k more triangles. 256 m: up to 73k more than 192 m.
- Trees left at 128 m, only the small layers bigger: 295 at the ford and the lone grave.
- The gatherable trees at 320 m: fewer triangles on 1126, but 302 calls at seed 7's hut (with the
  forest at 192 m). 256 m: 10 to 20 more calls on 1126. Left at 384 m.

**Notes to next self**
- It is a trade: up to about 55k more triangles on a view for 13 to 42 fewer calls. Both have room now.
- On every preset the bigger pieces' padding draws the forest about 23 m farther, the birches about 90 m.
- `--parts=Flora` hides one part's own layers in turn.
- `chunks.gd` changed, so the first landing after the update rolls the island once more.
- Frame time on a real GPU was not measured.
