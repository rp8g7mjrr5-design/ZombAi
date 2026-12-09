### Two more small finds (generator v4)

- `IslandGen.FINDS` and `Ruins.FINDS` gain `hunters_blind` (loot: body and sack) and `charcoal_camp` (loot: body and crate). `FIND_COUNT` goes from 24 to 30, so each of the five kinds still gets about 6 per 3 km island. All of it is v4 only, and v3's fingerprints don't move.
- New RuinKit pieces:
  - `blind`: four poles, a plank floor at 2.2 to 2.7 m with planks missing, rails, and a leaning ladder.
  - `clamp`: 7 stacked earth discs narrowing to a dome, char patches, and a ring of turf sods.
  - The camp reuses `logpile` and `spade`.
- Shots: `/mnt/project-files/world/finds-2/`. The clamp still reads a little stepped up close. A real dome mesh would be smoother if it bothers anyone.
- Not done: a camera solid check for the blind's ladder beyond the generic landmark solids, which cover it.
