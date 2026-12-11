## 2026-12-11 — solid-boulders (builder)

Part 2 of the weekly review's top gameplay item ("trees, boulders and the beach landmarks are
solid"): the flora's mossy boulders and lake-shore birches now stop players, walkers and arrows.
Part 3 (the beach landmarks: hulls, ribs, the fishing shack, bones) is next; it needs
`BeachProps.landmark_parts` moved to shared the same way.

- **`FloraSpots` (game/shared).** FloraParts' roll (spots, generate, the scatter, palms, marsh,
  `_Grid`, every placement constant) moved verbatim, the way `ForestScatter` went last run, so
  the server can read it (art-free lint). Only two edits inside: `Props.*` calls go straight to
  `ForestScatter`, and the bloom pick reads `BLOOM_COUNT` (5) instead of `BLOOMS.size()`, because
  the colours stay in procgen; a unit test holds the two equal. `FloraParts` keeps the parts,
  colours, layout and ranking, and forwards `spots`, `generate`, `is_solid`, `scale_for_world`,
  `count` and the constants other files read, so Flora, WorldSolids, Grass and the tests keep
  working. `WorldCache` writes `FloraSpots._spots` now; `test_world_flora_speed` reads the
  private scatter helpers from `FloraSpots`. The rolls hash changes, so every island file is
  rolled once more on first launch after this lands (same as the ForestScatter move).
- **`MoveSolids.flora_solids()` / `flora_box(spot)`.** A boulder's box is 0.85 of the drawn
  ellipsoid's 0.95 x 0.8 half (times scale), turned like the parts, top 0.95 x scale (0.71 to
  1.24 m, always over `RUIN_MIN_TALL`); its little companion rock is knee-high and stays stepped
  over. A birch is a 0.09 x scale half box (between the trunk's foot and top radius), 4.2 x scale
  tall; the slight lean is ignored. Flowers, reeds, lilies and palms are not solid (palm trunks
  curve: follow-up). Filed in `_ruin_grid` with the trunks, so `push_out`, `along` (arrows),
  `near` and `all` see them and `floor_at`/`off_ground` never roll the flora.
- Cost: the server now rolls the flora once a world in `use_world` (it already rolled the
  forest). The client has it from the island file.
- Bot: `gameplay_solid_boulders` (bot *_7) reuses the solid-trees walk aimed at the nearest
  boulder or birch; `gameplay_solid_trees` gained `_my_suffix()` so the walk can be reused.

Known: a body logged out where a boulder now stands is pushed out on its first step.
