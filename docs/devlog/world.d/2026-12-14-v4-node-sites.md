## 2026-12-14 — v4-node-sites

### Generator v4's first landing: the node spots (and the cold beach props)
Builder 3 of a four-builder round the owner started ("run them"); claim `claim/builder-v4-nodes`, not `builder`, so the other three could run. Builder 2 took client's return-landing timing; I stayed out of `_land3`, the scatter and the flora.

**Measured first** (4.3 headless, this 4-core box, seed 1126 at 3 km, `node_spots` alone after `_ensure`, two runs each): v3 about 760 ms, v4 about 1,035 ms. Split by step (a probe copy of the wild pass): the ground reads, biome and checks were about 300 ms on both; the walk of trees off the sand about 480 ms (v3) and 590 ms (v4) before, and the `_spot_ok` / `_off_sand_spot` ruin loops did the rest. v4 has 123 locations on this seed (v3: 32), and both loops looked at every one of them: once per kept candidate and once per probe of a tree's walk off the sand (up to 40 rings of 16).

**What changed** (`WorldGen`):
- `_on_site(p)`: one place for "within a location's radius plus `SITE_CLEAR` (6 m)". While `_place_nodes` runs it reads `_site_cells`, a grid (64 m, `SITE_CELL`) listing each location under every cell its cleared disc touches, padded 1 m; the same distance sum, so the same answer. Built at the start of `_place_nodes`, cleared at its end; never stored in `_L`, so the layout snapshot and the island file are unchanged in shape. Outside the pass it falls back to every location.
- `_off_sand_spot`: the checks are pure, so the cheap ones (road and river rasters, `_on_site`, `_crowded_but`) go first, and the ground (height, then `near_sand_at` with the two slope reads, which is exactly what `near_sand` did) only where they pass. It returns the same first spot.
- `_place_nodes` is now `_index_sites` + `_place_nodes_in` (the old body).

**Result:** `node_spots` alone v4 about 1,035 to 780 ms, v3 about 760 to 540-680 ms (timings swing 15% here). Node spots equal bit for bit (`var_to_str` sha256 of the whole list before and after) on v3 1126 3 km, v4 1126 3 km, v4 7 1.5 km and v4 42 2 km.

**The cold `BeachProps` (+0.5 s on v4 in the 2026-12-13 note):** gone as a v4 cost. Timed cold after the layout and node spots: `BeachGen.all` 105 / 135 ms, `CoastDress.parts` 1.7-2.1 s on both (threaded in #647), `BeachProps.build` 830 / 860 ms. `parts()` itself is 4 ms once CoastDress is rolled; the 850 ms is the first `MultiMesh` draw of the process (45 ms in `tools/time_first_landing.gd`, where other builds come first). Follow-up filed.

**Tests:** `test_world_node_sites_speed.gd` (7): node spots spot for spot against a frozen copy of the pass before (v3 1126 3 km, v4 7 1.5 km, v4 42 2 km, a kingdom); the site grid answers like every site on 4,000 random points plus points 1 mm either side of every site's edge and on cell corners; the grid is gone after placing and nothing new is in the layout snapshot; v4 quicker than the old pass. `test_world_node_place_speed.gd` still passes. The island file's key hashes `worldgen.gd`, so every player's island file re-rolls once after this lands (the same spots).

**Next self:** what is left of `node_spots` is the ground itself (about 9,000 height reads, 20% slower on v4 because of its pads) and the first `near_sand` on each of the ~2,700 trees (160 ms). No server or protocol change beyond the same spots faster, so no local bot test; CI runs it.
