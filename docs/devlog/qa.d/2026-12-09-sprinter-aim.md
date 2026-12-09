### 2026-12-09: the bot test's sprinter fight aims its haymakers

PR 365 (orchards) failed the long bot test in `gameplay_sprinter`: "sprinter 1 still standing after
6 haymakers: 14/14 health, 1.5 m from you, grab", with swipes=5. Every haymaker landed and hit
nothing. The orchard can't reach that phase (it runs on Ashgrove, not a v4 island), so this was a
bot bug, not a game bug.

Root cause: the bot swung every haymaker along `_face`, the yaw it had when it summoned. A bound
sprinter walks straight at us, but the crowd step (`Gloam` separation, other bots' walkers about the
same spot) can shoulder it in off that line. Bare hands have a 70 degree arc, so a sprinter that
arrives 40-odd degrees off is in reach and out of the arc, forever. The bot now turns to where the
wire last showed the sprinter before each haymaker, the same `atan2(dx, dz)` the night walkers use.
New stat `widest_turn` records the biggest turn, so the next failure (if any) says whether the aim
was the problem. Unit test: `test_bot_sprinter_aim.gd`.
