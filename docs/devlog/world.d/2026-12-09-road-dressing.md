### 2026-12-09: road dressing (generator v4, client only)

New `game/procgen/road_dressing.gd` (`RoadDressing`), added by `WorldBuilder.build`. Walks every
road polyline, dropping a spot every 95 to 165 m on alternating sides, 1.6 m past the road's edge,
facing the road. Kinds by weight: milestone 4, dropped bundles 2, wayside cross, fallen signpost and
cart wheel 1.5 each. A spot is skipped in water, by the river, on the spawn plot (40 m), on a site
(pad + 4 m), on another road, by a resource node, or within 60 m of another (roads overlap near
sites). About 65 spots and 190 to 250 parts per 3 km island, under 10 ms to make; chunked as
RoadStone/RoadWood/RoadRound/RoadThatch at 120 to 200 m. No loot: they are there to be passed, and
the server never needs them. Test: `test_world_road_dressing.gd`. Shots: `/mnt/project-files/world/road-dressing.png`.

Tried: the landmark shot views went in at the end of `_views` first, but main's chapel-door view
now sits after the `FAR` block, so the first patch didn't apply; they now go just before the return.
The roads barely show in the shots: they're a soft colour change at this light. A worn verge or
ruts on the road surface would help both.
