## 2026-12-11 — solid-beach (builder)

Part 3 of the weekly review's top gameplay item ("trees, boulders and the beach landmarks are
solid"), which this finishes: the beach landmarks now stop players, walkers and arrows.

- **`BeachLandmarks` (game/shared).** `BeachProps.landmark_parts` and its five landmark builders
  (`_shipwreck`, `_lifeboat`, `_pier`, `_whale`, `_shack`) moved verbatim so the server can read
  them (art-free lint), the way `RuinParts` did for the ruins. Colours: like RuinParts, the shared
  file holds the nine palette colours it uses as static vars, plain grey until the client's
  `BeachProps._sync()` hands the palette over (`use_colours`); geometry never depends on a colour.
  Each part also carries `name` (its landmark's kind). Checked before landing: `var_to_str` of
  every landmark part (name left out) on islands 1126 v2, 1126 v3, 77 v4 and 5 v4 is byte for
  byte what it was (320 222 characters), so nothing on the live v3 island moves or recolours.
- **`MoveSolids.beach_solids()` / `beach_part_box(part)`.** Uses the ruins' rule
  (`ruin_part_box`: knee-high or more at its middle, within 0.42 rad of upright, thicker than a
  rope), so a new landmark part is solid with no more work. Never solid: `BEACH_NEVER` layers
  (bits, cloth, pools, the far wreck). Walked through on one landmark: the pier's planks (deck
  and stringers, like a ruin jetty's `boardwalk_plank`; its piles stop you) and the shack's rock
  layer (the shape under the sail, which is a loot spot). The whale's skull (a squashed sphere) is
  0.85 of its box, like a boulder. Filed in `_ruin_grid` with the rest, so `push_out`, `along`
  (arrows), `near` and `all` see them; `floor_at`/`off_ground` never roll them.
- What ends up solid (seed 1126 v3 wreck, checked by hand): three of the four planked strakes
  (the bottom one is under the knee line), the standing side timbers, and the raised floor
  timbers on the heeled-up side; the stripped side's short ribs are under the line, so you get
  into her through the ribs. The stem (0.5 rad lean) and the mast lying on the sand are not.
- Tests: `test_gameplay_solid_beach.gd` over five islands (v2, v3, v4): every landmark kind has
  solids, the wreck has a long wall, the shack has its walls; nets, sails, the deck and the
  shroud are not solid; **every beach loot spot is reached from the open beach** (a 0.25 m flood
  fill from the edge of a 30 m square round the landmark); no landing and no beach picking is
  boxed in; walking at the wreck's side you never enter it, and an arrow stops at it.
- Bot: `gameplay_solid_beach` in the island phase (every island bot, every snapshot: nobody
  stands inside a beach solid for 3 snapshots), added to run_bot_test.py's island list.

Known: a body logged out where a landmark wall now stands is pushed out on its first step, as with
the ruins and trees. The palms are still walk-through (follow-up from part 2).
