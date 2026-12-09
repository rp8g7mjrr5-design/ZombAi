## Ruins laid out once a landing (2026-12-09)

- `RuinKit.parts(r)` ran three times per ruin on every landing: `WorldSolids.landmark_solids`, then `layout` and `spin_layout` inside `build_ruin`. Over seed 5 at 1,500 m (5,426 parts) each pass was about 190 ms.
- It is now memoised per `[ruin, WorldGen.config()]` and cleared when the world changes; `_roll_parts` is the old body. The list is shared, so callers must only read it (none write today; checked every caller).
- `RuinKit.build` after `WorldBuilder.build` went from 260 to 395 ms down to about 15 ms headless. `WorldSolids.all()` is about 430 ms cold, of which the ruin parts are now paid once.
- Next on `WorldSolids`: the scatter solids (about 110 ms) and `part_solid` (about 95 ms, 22k columns) could ride in the world cache like the node and flora layouts.
