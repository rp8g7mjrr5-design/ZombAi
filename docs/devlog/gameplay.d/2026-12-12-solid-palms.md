# Beach palms are solid (ws/builder/solid-palms)

Follow-up from #617 (boulders and birches): a palm's trunk curves out to sea, so one upright box
would either miss the foot or block the open sand under the lean.

What shipped:
- The trunk's pieces moved to the shared roll: `FloraSpots.palm_trunk(spot)` (and `FloraSpots.vary`,
  the old `FloraParts._vary`, which now forwards). `FloraParts._palm_parts` draws from it, so the
  draw and the solid can never drift. Checked the draw is byte-identical: an md5 of
  `var_to_str(FloraParts.parts())` over 20 palms is the same before and after (cc7e305a...).
- `MoveSolids.palm_box(sp)`: one turned box round the lowest `FloraSpots.PALM_SOLID_PIECES` (2)
  pieces, about 2.1 m tall at scale 1, as wide as the flared foot (0.23 m half) and as long seaward
  as the two pieces lean (about 0.4 m of drift). Marked `"palm": true` as well as `"flora"`.
  `flora_box` hands palms to it, so `flora_solids()` (and the walkers and `ArrowPath`) get them.
- The palm arm is the first arm of `flora_box`'s match and `palm_box` sits at the end of the file,
  on purpose: #618 (beach landmarks) edits the lines just after `flora_box` and the constants by
  `BOULDER_TOP`, so this keeps the two PRs from colliding in `move_solids.gd`.
- Bot: `gameplay_solid_palms`, passive like #618's `gameplay_solid_beach`, in the island phase's
  `--only-behaviour` list: no player stands in a palm's foot for 3 snapshots. That list is the one
  line this PR shares with #618; whichever lands second merges main in and keeps both names.

Decisions:
- Two pieces, not one: a body is 1.8 m, so the second piece is still at head and chest height
  (where arrows fly). Above that the trunk has leaned out past a head.
- Not a round solid: same as trunks (parked "round trunks"), a turned box is fine at 0.23 m half.

Notes to next run:
- If #618 lands first, this PR conflicts on `tests/bot_test/run_bot_test.py` line ~702 only:
  keep both `gameplay_solid_beach` and `gameplay_solid_palms`.
- Didn't run the island bot phase locally (CI's full run does); unit suite 2234 green.
