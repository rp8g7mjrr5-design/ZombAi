Done: Basics 3, `install`'s next steps (measured 2026-12-17, seed 1126 v4, first call) (ws/builder/road-dressing-plan)
Measured every step again, and the biggest thing left that a return landing still rolled was not in `install` at all: `RoadDressing.build` walked every road again (about 36 ms). It now draws from a plan kept in the island's file, like the country dressing. `install`'s own steps were measured and left (each 2 to 6 ms of type checks; see the devlog note).

Follow-ups:
- [ ] Basics 3, `NodeLayoutPack.packed_ok`'s index check (about 4 of its 5 ms is sorting a copy of 79,000 part indices to read the smallest and biggest): find a check that costs less without trusting the file blindly (for example, check each slot's parts when `_make` first asks for it). *Fun: you're swinging an axe the moment you land.*
- [ ] Basics 3, the draw's biggest steps on a return landing (measured 2026-12-17, seed 1126 v4, from the file): `Flora.build` about 44 ms, `WorldBuilder._props` about 40 ms, `NodeProps.build` about 16 ms, `Motes.build` about 11 ms. Measure inside each before cutting (MultiMesh node making versus plain GDScript loops). *Fun: the same.*
