### Basics 3: the grass's first fill skips tufts the clump turns down
Builder 2 of a parallel round the owner started ("lets run em again"); claim `claim/builder-grass-fill`, not `builder`, so the others could run (item 1 took the return landing's decode, item 4 the hut lived in). Item: world backlog note "Basics 3, the rest of the grass's first fill".

**Measured first** (4.3 headless, shared 4-core box, each landing's cells at their field cap; wall time on this box swung ±30% between runs, so the numbers below are child-process user CPU over 10 fills minus a run with none): v3 1126 3 km 249 ms a fill, v4 1126 330 ms, Ashgrove 102 ms. Per call at the v3 landing: `Terrain.height` 12 µs, `Grass.growth` 7.7 µs, `Palette.ground_at` 7.9 µs. 7,000 of the 10,800 lattice points round seed 1126's landing are beach ("shore"), 2,900 water. The 72 far cells (cap 0.1 and under) were 65 of the 249 ms.

**What changed** (`Grass`, client art only, the same tufts bit for bit, held by the frozen copy in `test_world_grass_ground`):
- **The clump first.** `tufts_on` reads the clump noise right after the rank check, before the ground: `growth()` is never over 1, so a tuft whose keep roll is past `clamp(0.55 + 0.9 p)` is turned down whatever the ground says (`CLUMP_MARGIN` 1e-5 keeps float rounding in the 32-bit lerp from ever mattering). The thin gaps between meadow clumps now read no ground at all in far cells. Far cells 65 to 40 ms.
- **No normal under the water.** `Ground.filled` returns "nothing grows" for a point below `water_level + WATER_CLEAR` without reading its four neighbours' heights (growth() says 0 there whatever the slope).
- `growth()`'s beach branch asks `dune_weight` before `RuinLayout.is_bare`: the lower beach has no dune, so the bare check (2.2 µs) is skipped there. Same answers (0 either way).

**Result:** heights read at the v3 landing 10,019 to 8,174; points worked out 8,271 to 7,323. CPU a fill: v3 249 to 210 ms, v4 330 to 276 ms, Ashgrove 102 to 89 ms. Tuft counts identical on Ashgrove, v3 1126, v4 1126 and v4 7.

**Tried, not kept:**
- Passing the biome and the dune weight from `growth()` into `Palette.ground_at` (both look them up; about 4.7 µs a growing beach point, maybe 20 ms a landing). It works, but `palette.gd` is hashed into the island file's key (`WorldCache.sources()` reaches it from CoastDress), so changing it rolls every player's cached island once: a slow return landing to save 20 ms. Filed as a follow-up to ride with a change that rolls the island anyway.
- `WHOLE_CAP` at 0.56, 0.86 and over 1 (lazy everywhere): 0.3 to 0.5% fewer reads, lost in the noise. Kept at 0.3.
- Building the far cells over the next frames under the shore cover: the cover is held full only for the two frames after the build (`HOLD_FRAMES`), so the work would only move inside the cover, not shorten it, and past it the tufts would pop in. Dropped.
- Reusing the terrain chunks' heights: they sit on a 4 m grid, one in sixteen of the grass's points.

**Tests** (`test_world_grass_ground`, now 8): a cell out at sea reads exactly its own 81 heights; every far cell at Ashgrove's spawn works out only points under tufts the clump could keep (and the clump spares over 200 corners); the first fill reads under 45% of the old way's heights (was 60%). The frozen-copy tests still hold every tuft. Mutation check: with the clump skip turned off the new far-cell test fails. Client-side art only: no server, protocol, save or island-file change, so no local bot test (CI runs it).

**Next self:** what is left of the first fill is the near cells, where every point is needed: about 100 ms of heights and 100 ms of growth and colour at a landing. The cheapest cut left is the beach's doubled biome and dune lookups, but only alongside another change that rolls the island file.
