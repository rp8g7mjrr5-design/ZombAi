## Plague hamlet (v4, grade 3)

- `IslandGen.PLAGUE` (grade 3, radius 26, one per 3 km island), `_place_plague_hamlets` (seed*4919+137, after the gallows). It goes in farmland or forest first, then any ground, at least 400 m from spawn, with no road within the radius. As a grade 3 it keeps the SPACING_HIGH gap from other grade 3/4 sites.
- `RuinLayout.plague_hamlet`: the cordon (PLAGUE_CORDON 15.5 m), a barricade in the gate gap (the market town's piece), a warning post outside, three graves by two opened outside, the well and the dead cart in the middle, and 3-4 cottages round it facing in. Doors are boarded where the cottage still stands. Every cottage with a whole roof holds a chest; the others hold a body.
- `RuinKit._cordon`: a ring of stakes leaning outward about every 1.6 m, 12% of them down, with rope between neighbouring standing stakes and a gap at the gate. `_warning_post`: a post, a blank board and a rag. There are no words in the world, per the art bible. `_door_boards`: three planks across the door.
- `angle_difference` (Godot 4.3 global) finds the gate gap.
