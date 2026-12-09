### 2026-12-09: field walls and hedgerows (generator v4, client only)

New `game/procgen/field_walls.gd` (`FieldWalls`), added by `WorldBuilder.build` after the flora.
A grid of 62 m fields, each corner jittered 14 m and the whole grid turned by a seeded angle, is
laid over the island; 30% of the edges are kept; an edge is only walked if one of its ends or its
middle is farmland, and then probed every 6 m: a run stands while the ground is farmland, dry,
not steep, off the spawn plot (48 m), roads, river and every site's pad, and outside a 3.6 m gate
gap per edge. A low-frequency noise picks wall or hedge by region. Stones: a broad lower course
and a narrower upper course across the joints, ~9% tumbled into the grass; hedges are dark leaf
clumps with an old thorn standing out now and then. Each stone or clump also keeps off resource
nodes (2.2 m), roads and the river between probes. Chunked (`Chunks`), drawn to 220 m (walls) and
260 m (hedges).

Numbers on 3 km islands (seeds 1126, 7, 99): 6.2 to 7.1 km of wall and 2.9 to 4.1 km of hedge,
9.5k to 11.3k instances, about 0.36 s to generate at world build (most of it `biome_at`).

Tried first: 42% of edges and moor as well as farmland gave 18 km and 0.9 s, a maze. Single-course
1.5 m blocks read as a concrete barrier; two courses read as dry stone. The first run ended a
run half a probe past its last good look, which put wall ends on roads; runs now end at their
last good look. Test: `test_world_field_walls.gd`. Shot: `/mnt/project-files/world/field-walls.png`.

Not done: walls aren't camera solids (they are under the camera's height) and nothing collides
with them, like every other ruin piece.
