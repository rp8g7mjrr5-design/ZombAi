### Drowned chapel (generator v4)

- `IslandGen.DROWNED` (grade 2, radius 16, inland band 0.08 to 0.9, 1 on 3 km). `_place_drowned_chapels` runs after the inns with its own rng (`seed * 4441 + 113`), 180 m or more from the landing. It tries marsh first, then forest or farmland if an island has too little marsh. Seeds 1126, 7 and 99 all place theirs in the marsh. A probe found 140 to 250 marsh spots per seed that pass `_site_ok`.
- `RuinLayout.drowned_chapel`:
  - The chapel piece (tower 11 to 12.5 m, drawn far), a 2 by 3 churchyard to one side, a boardwalk from the door, and the marsh pools.
  - Loot: the chest by the altar, a body in the aisle, a body off the boardwalk, a sack by the graves and a crate by the porch.
- New RuinKit pieces:
  - `_boardwalk`: cross planks on stringers, stakes, some planks gone or sunk. The planks are flat parts.
  - `_marsh_pools`: up to 7 dark pools of peaty water (MARSH toward WATER, darkened, flat, no solid) with reed clumps, kept off the boardwalk and the churchyard.
- What didn't work: without the pools, the flattened pad read as plain grass. The marsh only shows past its edge.
- Shot: `/mnt/project-files/world/drowned-chapel/`.
