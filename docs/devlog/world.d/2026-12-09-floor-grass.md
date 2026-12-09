## Bare floors inside walled pieces (backlog: "Clear grass inside the village's cottages")

- `RuinLayout.floors(plan)` turns every house, barn, cottage, chapel and hut piece into a bare footprint, inset 0.35 m from its outer size. `is_bare` reads it next to a plan's own `bare` list, so every kind that uses those pieces is covered without touching its layout (no rng drawn, no loot index moved).
- Looks only (grass), so it holds on v3 as well. The town's `taken` footprints already covered its houses; the overlap costs a rect test or two.
- Before and after shots: most floors are half under fallen roof, so the change is small on screen. It shows most on the doorway side.
- Test: `test_world_floor_grass.gd`.
