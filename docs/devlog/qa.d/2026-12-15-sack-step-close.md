# Sack bots step onto the sack after a "none" (ws/builder/sack-step-close)

**Why:** `main` went red on 693d129 (#676, the owner's "no searching crates through walls"):
`gameplay_sack` on bot74514_6 failed "couldn't open our sack: none" (run 49664321645). #676 made
`Loot.nearest` ask `ReachSight.clear` by default, and `search_start` checks your own sack through
it too, so a trunk, boulder or someone's built wall between the bot and its sack now refuses
the open, rightly. The bot stopped at 1.4 m and retried three times from the same spot.
`gameplay_island_sack` (#673) and `qa_night_walkers` had the same habit: the island one would
even loop forever, because reaching the stop distance again resets `_opens`.

**What:** all three keep their 1.4 m first try; after a "none" they walk to 0.35 m (onto the
sack) and open from there. The server's rule is untouched: the walk round the tree is what a
player does. `gameplay_sack` counts it as `sack_stepped_close`. The new unit test
`test_bot_sack_step_close` pins why it works: with a built wall beside the sack, 1.4 m on the
far side is out of sight, and 0.35 m on any open side is in reach.

**Not done / notes to next run:**
- `gameplay_sack` walks straight; if a solid blocks the straight walk to 0.35 m the walk times
  out and is counted as cut short (not failed). If `sack_walks_cut` climbs in CI, give it the
  island sack's step-round (`_walk_to` with detours).
- Didn't run the full 3-minute bot test locally (CI does); ran the unit tests (no server change, so no local bot test).
- The next `main` run (ec65ec7, #673) went green, so the failure is intermittent: it needs bot_6's
  fall to land with a solid between the sack and the way back. This fix stops it coming back.
- My test's first version filtered "inside a solid" points and also dropped every point over
  the foundation (a floor is a MoveSolids solid seen from above); it now checks the open sides
  by direction instead.
