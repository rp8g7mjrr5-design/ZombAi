# The walk back to your sack, on the real island (ws/builder/sack-town-edge)

Item: gameplay "Basics 2: the sack on the island in the bot test" (check `Sacks.come_to_spot`
on `--world=1126:2:3000`). I did the island half as a unit test on the real ground instead of a
bot, because the island phase's servers run `--dev-commands=0 --gloam=0`: an island bot has no
way to be knocked down there.

**Found a real bug.** A probe over the live island (v2), v3 and v4 at a 60 m grid (about 1,430
falls each) found every fall woke you on dry ground outside a ruin within 220 m, except falls
deep in a market town (radius 70 m): the one 60 m ring was all town, `Sacks.come_to_spot`
returned INF and the server fell back to `unstuck_spot`, the island's spawn beach: 613 m from
the sack on the live island, 1000 m on v3. That is where the guards are, so it was the likeliest
fall on the island to cost a long walk.

**Fix:** if the 60 m ring is all ruin or water, try rings `COME_TO_STEP` (30 m) further out, up
to `COME_TO_FARTHEST` (150 m, 25 s on foot). Falls that fitted at 60 m are unchanged (same
order of tries), so nothing moves for anyone the old rule already served. Ashgrove is untouched
(it uses the meadow arc). No protocol or save change. Not v3-frozen ground: it changes where
you wake, not the land.

**Tests:** `test_gameplay_sacks::test_deep_in_a_big_ruin_you_wake_just_outside_it` (pure);
`test_gameplay_sack_island.gd` falls at the middle of every ruin and on a 150 m grid on v2 and
v3 through the real `Server.come_to_spot` (dry, outside any ruin, short, walk back under 45 s
with wading), and walks a knocked-down player back from the live market town tick by tick and
opens the sack. With `COME_TO_FARTHEST` set back to 60 both new island tests fail with the 613 m
and 1000 m wakes; with the fix they pass (about 7 s together).

Not run locally: the bot test (no Ashgrove path changed; CI runs it).

Notes for next time:
- About 2% of falls wake you across a lake or river from your sack (the straight line back
  crosses water). Water doesn't block feet, so it is only slower; leave it unless playtest says
  it feels wrong.
- The bot half of the item (an island night bot that dies, walks back and opens its sack)
  still needs a way to fall on an island server: a seeded guard fight at a grade 1 ruin (qa's
  island part 2) is the natural place.
