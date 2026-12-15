Fix on PR #671 (client-only change), whose bot test went red in the basics run: "nothing left in
reach to gather (short plant_fibre 2)" at the bow step. Not the PR's code: the bot's landing is
picked by its name's hash and the name carries the run tag (last 5 digits of the clock), so each
CI run plays one of seed 1126 v4's seven beaches. Run tag 69131 lands on the east beach
(1361, 273), whose camp (Lone Grave, 193 m off) has only two or three dry scrub within the
bot's widest search of 140 m. The pickaxe, club and berries strip them, and the bow had nothing.
#669 checked every landing for a herd, not for fibre.

Fix: `SEARCH_RADII` gains 220 and 320 m (every camp on seeds 1126, 7 and 42 has at least four
dry scrub within 320 m; eight or more on 1126), and a far node gets `walk_allowance` (1.6 times
the straight walk at `WALK_SPEED`, never under the old 25 s) before it counts as unreachable.
Replayed with the run tag pinned to 69131 locally (basics only, two main bots): bow at 185 s,
hunt and cook at 215 s, night passed, PASSED in 714 s. New unit tests:
`test_every_camp_has_scrub_for_the_bow_in_reach` and `test_a_far_node_gets_time_to_walk_to`.

Next self: if a basics run ever stops for another item, count that item's nodes per camp the
same way before widening anything.
