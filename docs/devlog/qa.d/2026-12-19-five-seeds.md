# Five seeds in CI (2026-12-19)

New `tests/unit/test_qa_five_seeds.gd`: generator v4 at 1.5 km on seeds 1126, 7, 42, 2026 and
31337, about 0.45 s a seed (2.3 s in all on the build box), so the CI cost is a couple of
seconds of the unit job. A unit test, not a bot-test island phase, because it is the cheap way
to cover five islands; it checks the static half of "the basics run's first steps" (a ruin, a
herd, starter nodes and bow scrub from every landing).

What it holds per seed: sea on the whole border and at least one river; every node kind 30+
(seen 47 to 363) and none in the water; 4+ roads with king's roads and tracks; 40+ ruins (seen
54 to 58) on dry land, every grade present, loot spots in every grade and each spot's
`Loot.roll` finds something within 6 tries; 3+ landings (all five have 4) on dry low ground by
the water with 4+ starter nodes inside 80 m; the nearest ruin within 220 m (seen 94 to 171);
a herd within `Wildlife.LANDING_HERD_REACH` (v4's promise); 4+ dry scrub within the basics
run's widest search of that ruin.

Found while measuring: at 1.5 km, seed 42's fourth landing has its nearest ruin 119 m off but
that ruin's nearest herd 357 m away, just past the basics run's `HUNT_REACH` (350). The
landing itself has a herd within 300 m, so players are fine; only the basics *bot*, which
hunts from its camp, would miss it. The test checks the game's promise (from the landing), not
the bot's route. If the basics run ever plays a 1.5 km island, let it hunt from the landing's
herd when its camp's is past reach.

Not done (follow-up): the basics run's first steps *played* on one of the other seeds in turn.
Rotating the bot test's seed makes a red PR depend on the day; a fixed second seed would add a
whole server phase of CI time. Left for a run that can weigh that against the CI budget.
