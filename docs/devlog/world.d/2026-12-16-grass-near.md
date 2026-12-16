### Basics 3: the grass's near cells, beach grass coloured from what growth() read
Builder 3 of a parallel round the owner started ("Lets get them going"); claim `claim/builder-grass-near`, not `builder`, so the others could run (item 1 took main's `gameplay_cowed` flake, item 2 `move_solids` packed, item 4 the hut lived in, the rest). Item: world backlog note "Basics 3, the grass's first fill, the near cells".

**Measuring.** Wall time on this shared 4-core box swung ±30% between runs (the other builders were compiling and testing), so timings could not tell a 5% change from noise. I counted instructions instead: `valgrind --tool=callgrind` on a script that configures the island, warms the world's lazy state on one inland cell, then runs 0 or 2 first fills at the landing (every cell at its field cap, a fresh `Ground` each); a fill = (run with 2 - run with 0) / 2. Exact and repeatable, about 7 minutes a run. (Toggling collection from the script with `callgrind_control -i on` collected nothing; the subtraction works.) Wall-clock samples for scale: the v3 fill is still roughly 200 to 250 ms here.

**Where the near cells go** (v3 1126 landing, 73 near cells, 4,672 points; 3,115 of them dry and every one of those "shore"): raw `Terrain.height` about 45 to 75 ms, `growth()` 27 ms, `Palette.ground_at` 21 ms on the 3,075 growing points; the per-point bookkeeping (`_at`'s Dictionary lookups, twice a point) the rest.

**What changed** (`Grass`, client art only, same tufts bit for bit):
- **Beach colour from the dune weight already read.** On an island's beach `growth()` reads the biome and `Palette.dune_weight`; `ground_at` then read both again. `growth()` now leaves the dune weight in `Grass._dune` (-1 anywhere else), and `Ground` colours such a point with `Grass.beach_colour(h, dw)`: `ground_at`'s shore branch (SAND, the wet band lerp, which is always 0 where marram grows, then DUNE_GRASS by `DUNE_BACK * dw`; jitter 0 is exact). A copy, not a `Palette` change, because `palette.gd` is in the island file's key. `test_beach_colour_is_the_palettes` holds it to `ground_at` on every growing beach point round three landings (v3 1126, v4 1126, v4 7) at two slopes; mutation check: `0.89` for `DUNE_BACK` fails it and three frozen-copy tests.
- **A near cell's ground in one pass** (`Ground.whole(c)`): the cell's and its east, south and south-east neighbours' slots looked up once, the 81 points and the normals' neighbours indexed straight; only the west and north edges go through the old lookup. `filled()` no longer looks its point up twice either.
- Tried and dropped: writing each tuft into a pre-sized buffer instead of `append_array` of a 20-float Array literal: 0.1% (1,858.6 to 1,856.5 M), not worth the lines.

**Result** (instructions a first fill at the landing, 3 km):
- v3 1126: 2,218 M to 1,859 M (-16.2%); the beach colour 13.8 points of it (whole() alone was 2,134 M, -3.8%).
- v4 1126: 2,851 M to 2,521 M (-11.6%).
- Heights read unchanged (8,174 at v3): the cut is in the colours and the bookkeeping.

**Tests** (`test_world_grass_ground`, now 10): the two above, plus `test_a_whole_cell_reads_what_point_by_point_reads` (30 cells at the v3 landing: same heights, growth and colours as `filled()` point by point, and the same number of heights read). The frozen-copy tests still hold every tuft on Ashgrove, v3 and v4. Full unit suite: 2,521 passed. Client-side art only: no server, protocol, save or island-file change, so no local bot test (CI runs it).

**Next self:** what is left is `Terrain.height` and `growth()`'s own lookups (biome, dune weight, the bare check), all in scripts in the island file's key. Don't touch them alone; ride along with a change that rolls the island anyway.
