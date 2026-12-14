### Road verge (2026-12-14)
- Item: "Make the roads read better at noon, the rest: a worn verge along the track". Taken as item 3 of a three-builder run the owner started; items 1 and 2 (landmarks bite back part 2, the prop scatter beach ring) went to the other two threads, agreed between the threads first.
- Before shots (`tests/client_smoke/road_shots.gd`, new, seed 1126 v3, first two roads, along/across/above): the track met the turf in the terrain's triangle staircase, and full-height grass started as a wall 1 m past the edge.
- Two parts, both looks only, so v3 too:
  - `Grass.growth`: past `ROAD_CLEAR` the density ramps up by smoothstep over `ROAD_THIN` (2.5 m). Fewer tufts, not more.
  - `RoadRuts.verges()`: patches 1.0-1.7 m wide, 1.2-1.9 x 3.5 m long, centred -0.3 to +1.2 m past the road's edge, 70% kept per side. Colour is `Palette.ground_at` of the turf one patch-width further out, lerped 0.45-0.7 toward `ROAD_TRACK` and lightened 0.03, so it matches the biome beside it. Lift 4-14 mm (random per patch, under the ruts' 20 mm) so overlapping patches don't z-fight. Own rng (`seed * 7411 + 67`): the ruts are unchanged.
  - Same `RoadRuts` layer and mesh, so no new draw calls or materials; the plan rides in WorldCache's file like the ruts (the cache key hashes the script, so old files re-roll).
- First try (wear 0.35-0.6, offset -0.5 to 0.9) was nearly invisible at noon; bumped to the numbers above. From 14 m up the edge now frays instead of stepping; at eye level it reads as a lighter band. The tapered hexagon's points still show up close.
- Tests: `test_world_road_ruts.gd`: the verge lies along the edge (90% of samples), on the ground, muted, between turf and track; the ruts are unchanged; the grass by the road is under 0.6 of the grass 2 m past the verge.
- Shots: `/mnt/project-files/world/road-verge/` (`verge-before-after.png`: before noon, after noon, after golden/night).
