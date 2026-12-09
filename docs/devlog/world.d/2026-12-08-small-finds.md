## 2026-12-08 — generator v4: small finds between places (owner thread: "keep going")

**What:** `WorldGen.ISLAND_FINDS` (4), now `LATEST`, so the 7 January wipe rolls the next
island on it (`WorldWipe.roll`). Its land is version 3's; `IslandGen._place_finds` adds about 24
grade 1 sites on a 3 km island after every v3 site, with its own rng (`seed * 4877 + 61`), so
every v3 site, id, pad and rng draw is unchanged. Three kinds take turns (`IslandGen.FINDS`):
`travellers_rest` (firering, bedroll; body, sack), `lone_grave` (one opened grave, a spade;
body, crate) and `cairn_cache` (a stone cairn; crate, sack). Each keeps a 3 m patch clear of
grass (`bare`) so you can spot it. `Ruins.is_find` keeps them off the map (stumbled on) but
they are ordinary sites otherwise: loot, a grade 1 guard by day. On 1126 v4: 56 sites, loot
spots 179 → 227.

**Safety:** `test_world_finds` pins 1126 v3 and 7 v3 (terrain, nodes, biomes, sites and loot
spot count) bit-for-bit, and checks v4 keeps every v3 site where it was. The bot test's island
phase now runs a second wave after the v3 and v2 islands: a server on `1126:4:3000` with 4 bots (a wave of its own, because three island servers plus their bots at once starved a 4-core box: bots on v3 timed out). Bots in each wave now wait until every server in it has built its world.

**Note to the next v4 item:** v4 is open until the wipe. Old clients clamp an unknown version to
their own `LATEST`, so a client from before this change would draw a v4 island as v3 (no finds
drawn, but the server still serves their loot): the weekly release before 7 January covers it.
