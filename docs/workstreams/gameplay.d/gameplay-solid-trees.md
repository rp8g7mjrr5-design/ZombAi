Done (part 1 of 3): "Trees, boulders and the beach landmarks are solid" (ws/builder/solid-trees)
The scatter forest's trunks (ash, pine, snag) stop players, the Zombai and arrows; the scatter roll moved to shared `ForestScatter`.

Follow-ups:
- [ ] **The mossy boulders and lake-shore birches are solid** (part 2): `FloraParts.spots()` is in game/procgen and colours its parts; move its roll (spots, not the colours) to shared the way `RuinParts` and `ForestScatter` went, then add a `MoveSolids.flora_solids()` (boulder box from its 1.9 x 1.2 x 1.6 squash, birch trunk 0.2 x scale). *Fun: a boulder is a rock you put your back to.*
- [ ] **The beach landmarks are solid** (part 3): wreck hulls, ribs, the fishing shack and bones (`BeachProps.landmark_parts`, game/procgen) through the same path once their parts are shared. *Fun: a wreck is a wall on an open beach.*
- [ ] Round trunks: a trunk is a turned square box today, so a dead-on walk is turned to one side of it; a round solid kind in `MoveSolids._push` would let you stop square at the bark. Only if it reads odd in play.
