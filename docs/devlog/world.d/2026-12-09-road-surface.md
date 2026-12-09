### 2026-12-09: the roads show on the ground (all generated worlds, client only)

Found while dressing the roads (#380): the king's roads were only ever flattened
(`WorldGen._land`'s `road_k`) and drawn on the map (`MAP_ROAD`); the terrain colour never knew
about them, so you couldn't see one underfoot. `Palette._kingdom_ground_at` now lerps toward
`ROAD_TRACK` (packed earth and straw, muted) by `road_wear(x, z)`: `ROAD_WEAR` 0.75 on the track,
fading from a metre inside its edge to `ROAD_VERGE` 1.5 m past it. One raster sample per terrain
triangle. It applies to every generated world, the live v3 island included, because it is a
client-only look and the roads there are just as invisible. 4 m terrain cells make the edge
stepped on a diagonal road; in this low-poly ground it reads as a worn edge.
Test: `test_world_road_surface.gd`. Before and after: `/mnt/project-files/world/road-surface.png`.
