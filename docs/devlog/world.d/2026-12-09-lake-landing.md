## Lake landing (generator v4)

- New grade 1 site `lake_landing` (`IslandGen._place_landings_v4`, `RuinLayout.lake_landing`, `RuinKit._jetty`). One per lake on a 3 km island, behind `ISLAND_FINDS`; v3 is unchanged (tested).
- Placement walks out from a lake's centre to the first point where the land rises out of the water (`land > water + 0.2`), then puts the pad `LANDING_SHORE` (6 m) past its edge, facing back down that line. The jetty (32 m) always reaches the water: tested on seeds 1126, 7 and 99.
- What didn't work: the first try placed off the nominal lake radius (1.15 R + 6) through `_site_ok`'s water gap rule. The real waterline sits well inside that (the lake bed lerp reaches 0 m around 0.78 R), so the jetty ended on land. Also, the usual 150 m spacing rejected every lakeshore spot on seeds 1126 and 99 (lakes are crowded), so landings use `LANDING_SPACING` 0.5, like smithies.
- `_site_ok` has a new `near == "lake"` mode that skips the gap rule; the caller measures the real shore. The pad blend is set to `LANDING_SHORE - 2` so it stops short of the water.
- Jetty deck: max(ground + 0.35, water + 0.5), planks every 0.47 m, posts every 3.2 m down into the bed, a few planks missing near the end.
- Next: the planks on the land half read a little sparse from far away; a far LOD strip might help.
