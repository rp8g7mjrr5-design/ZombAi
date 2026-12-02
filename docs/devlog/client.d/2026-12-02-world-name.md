# World name in the HUD (ws/builder/world-name, 2026-12-02)

Item: client backlog "The HUD names the world you are on" (follow-up from #246), taken
now because the 3 December wipe puts everyone on a new island tomorrow and the HUD's first
word still said "Ashgrove". Fun: the first thing you read on screen is true, and a fresh
island after a wipe feels like a new place with its own name.

- The config (`seed`, `size_m`, `gen_version`) has no name and the server has no name
  setting. Decision: no protocol change and no new env var. `WorldGen.name_for(cfg)` makes
  one from the seed (own RNG, `seed * 4099 + 71`), head + ending from three fixed lists:
  island endings are sea-side (holm, ey, ness, sey, wick, by, stack, mouth), kingdom
  endings are inland (ford, stead, ley, dale...). Ashgrove stays "Ashgrove". When the head
  ends with the ending's first letter it drops one ("Hare"+"ey" = "Harey"), so no
  triple letters. Changing the lists renames live worlds: add new lists, don't edit these.
- `WorldGen.world_name()` caches it per `configure()` (the HUD calls it every frame).
- Used by: the HUD line (`client.gd`), `MapWindow.title_text()` (was "The Island"),
  `TimeDial` ("A day in <name> lasts 40 minutes"), the new-player welcome (`server.gd`)
  and the "nothing to gather nearby" hint (`gathering.gd`). The login panel and updater
  title drop "· Ashgrove" and say "ZombAi": before login the client doesn't know the world.
  `/help` no longer says "time of day in Ashgrove".
- Tests: `test_client_world_name.gd` (Ashgrove, the live island's name and map title,
  stable per config, 40 seeds give 20+ names, no triple letters). Bot: `gameplay_world_v9`
  checks every s2c_world gives a one-word name (Ashgrove on Ashgrove) and reports it as a
  stat.

Not done: saying the name when you wash ashore (follow-up in the backlog note).
- Sample names: the live island (1126) is **Wrenby**; other seeds give Orrby, Ellwick, Skerstack, Yarness, Kelholm, Saltmouth, Rookwick. First pass had Grey/Cold/Hol heads, which made "Greyey", "Coldness" and "Holey"; swapped for Gull, Cran and Holt in place (same list positions, so no live world is renamed).
