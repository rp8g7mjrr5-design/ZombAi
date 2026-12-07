## 2026-12-07 — market town (owner thread: "I feel like im running around in a field of nothing")

**What:** the owner asked for towns, places to loot and randomly generated places. Two findings
drove this PR:
1. **21 of the 32 sites on the live island (seed 1126, v3) are bare pads.** `IslandGen.LOCATIONS`
   places 17 kinds but `RuinLayout` only had plans for 4, so the market town (one per island, a
   must-have), watchtowers, mills, folds, the barber-surgeon, carts and the rest are flat, empty
   circles of grass. That is most of the "field of nothing".
2. **Every ruin vanished when the camera stood inside it.** `RuinKit.build_ruin` set
   `VISIBILITY_RANGE_FADE_SELF` on its MultiMeshes; with the camera inside a layer's AABB
   (walking into a village) the whole layer stopped drawing while its shadows stayed. Seen in
   lavapipe Forward+ standing by a village well on `main` (shot `village-noon-before-after.png`).
   Fade disabled; a test pins it. I didn't check a real GPU, but the camera is inside a
   village's AABB in normal play, so this very likely hit players.

**How (town):** `RuinLayout.town()` from the site's `layout_seed`: a market place (well, hall on
the second widest gap between streets, 2-5 stalls), 3-4 streets 46-56 m long, houses walked down
both sides of every street front-to-street with SAT checks against everything placed
(`_fits`, `rects_overlap`), 13% burned plots, a barricade across one street, bodies, rubble, and
the church (the village chapel piece, bigger, tower 15-17 m) in the widest gap. Houses are 65%
`townhouse` (new: stone ground storey, jettied timber-and-plaster upper storey, shake roof,
chimney; "whole" drawn far, "half" gutted to a frame and rafters, "gone" a shell) and 35% the
village `cottage`. New pieces: `hall`, `stall`, `barricade`, `plot`, `street` (flat trodden earth,
no camera solid: `RuinKit.FLAT_PARTS`). Loot order: strongbox, stalls, houses, barricade,
bodies, church (last two). About 30 spots on seed 1126, grade 3 table.
`RuinLayout.is_bare()` keeps grass off the town's streets, square and floors (cached per config,
one circle test per site off-pad).

**Live island:** additive. The town's pad already exists on v3 (nothing about the land moves),
props, flora and nodes already keep off pads, and no other ruin's loot index changes (the town
had no spots before; a test checks every other key is unchanged in count and unique).

**Tried:** 25% standing houses first: from outside the town read as footings and a tower. 45%
whole / 33% gutted / 22% shells reads as a town. Street earth was too orange at noon; greyed it.

**Numbers:** seed 1126's town is about 1,300 parts in 7 MultiMeshes (boxes, ~16k triangles
near), `RuinKit.parts` 21 ms; `WorldSolids.landmark_solids()` 1.65 s to 1.76 s on that island.

**Next:** the other 13 empty kinds, cheapest first: wrecked carts (on roads, 3-4 an island),
watchtowers (a far landmark), shepherd's fold, barber-surgeon, watermill, fisher's hut, old
meadow; then the bigger grade 3-4 sets (abbey, mine, fort, castle). Small finds between places
(camps, lean-tos, graves) need new sites, so they go behind generator v4 for the 7 January wipe.
