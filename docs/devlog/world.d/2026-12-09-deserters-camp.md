### 2026-12-09: deserters' camps (generator v4)

`IslandGen.DESERTERS` (grade 2, radius 16, two per 3 km island) is placed after the quarries with
its own rng (`seed*1847+71`). It wants forest or pine hills, at least 200 m from the landing, and
a spot where the road raster reads its cap (40 m): out of sight of every road, which is the
point of a deserters' hideout and makes the woods worth leaving the road for.

`RuinLayout.deserters_camp`: a palisade (new kit piece: a ring of stakes leaning outward with
axe-cut points, an inner binding rail, two tall gate posts, a few stakes gone or fallen), the
lookout (the hunter's blind piece, taller), three tents round a fire ring (existing pieces), a
spear rack (new piece). Loot is richer than a find's, as a grade-2 hideout should be: a chest,
a crate and a sack of plunder, and two bodies. First render's stake tips were small cylinders
that read as flat tops; a block turned on its edge and half sunk gives a chisel point from any
side at no extra cost. Test: `test_world_deserters_camp.gd`. Shot:
`/mnt/project-files/world/deserters-camp.png`.

Next: deserters' camps would be a natural home for a tougher night (more walkers rising near
the plunder), once the gameplay stream wants risk graded by place.
