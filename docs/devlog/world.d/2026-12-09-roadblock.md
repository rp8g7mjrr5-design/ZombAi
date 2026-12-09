### Roadblock (2026-12-09)
- v4 only. `IslandGen._place_roadblocks` runs after the tithe barns with its own rng (`seed * 5443 + 167`).
  - It picks a road vertex where the road turns less than `ROADBLOCK_BEND` (0.35 rad) at that vertex and across two segments. The pad's centre is the vertex, and local +x runs along the road.
  - Grade 2, radius 12, inland 0.15-0.85, at least 250 m from spawn, count 1.5.
- Spacing is `ROADBLOCK_GAP` (90 m), not `SPACING` (150 m). Roads run between the places, so with 150 m seeds 7 and 99 had no free stretch. With 90 m every seed tested gets one or two.
- The pad sits 1.6 to 2 m off `road_distance`'s centre line, inside the 3.5 m half width: the road polyline and the raster don't agree to the metre.
- `RuinLayout.roadblock` lays out a barricade turned across the road (reused town piece; its stakes face -x), two carts behind it, and the guards' camp on the -z verge (tent, fire ring, spear rack). Loot: a body at the barricade, a body out front, the guards' chest (a crate if the tent fell) and a food sack.
- `Loot.PLACES.roadblock`: spears, arrows, bandages, torches, food.
- Shots: `/mnt/project-files/world/roadblock/`.
- Seen in the along-the-road shot: up close at noon, the road ruts (#481) read as pale planks lying on the road. Next PR: make them darker than the track and flatter.
