## Hermitage (v4)

- `IslandGen.HERMITAGE` (grade 1, radius 11, band 0.4-0.95, pine_hills or moor, count 1.5) and `_place_hermitages` (seed*5153+149), placed after the burning grounds. The first pass wants the road raster at least `HERMITAGE_ROAD` (30 m) away; the second pass drops that for small islands.
- `RuinLayout.hermitage`: a small cottage (the cell), a shrine as the cross, facing away from the cell toward whoever comes, a bench, a full graves row, a run of fence posts for the garden, and rubble. It is built entirely from existing kit pieces, so it needs no RuinKit changes.
- Loot: a chest in the cell (a crate if the roof is gone), the hermit before the cross, and a sack by the garden. A `Loot.PLACES.hermitage` entry can follow (bandages, berries, cloth).
- Test: `test_world_hermitage.gd`. Shot: the landmark_shots `hermitage` view.
