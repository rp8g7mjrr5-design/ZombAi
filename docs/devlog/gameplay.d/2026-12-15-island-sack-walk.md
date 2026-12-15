# The walk back to your sack, played by a bot on the island (claude/project-thread-72ammv)

Item: gameplay "Basics 2: the sack on the island in the bot test, the bot half". The island half
(#608, `test_gameplay_sack_island.gd`) checked `Sacks.come_to_spot` on the real ground; this is
the bot that actually falls there and walks back. Picked as the 4th of four parallel builders on
2026-12-15 (the owner asked for four at once, past the week's cap): the first three basics items
(the island's shaders, the forest's beach ring, the return landing) went to the other three.

**How it falls with dev commands off.** The island phase's servers run `--gloam=0` and the basics
run's bot must never fall, so this is its own phase: `run_bot_test.start_island_fall` boots one
more server on the basics island (`BASICS_WORLD`, v4) with `--gloam=1 --dev-commands=0` at late
morning, side by side with the basics run's day (its own thread stops it when its bot is done,
so the basics night still has the runner to itself). `seed_armed.gd` grew `--world=<spec>`: the
character is created with that island applied, so it is new on its own beach landing
(`CharacterData.new_for`), carrying `NIGHT_FALL_CARRY` bare-handed.

**The bot (`gameplay_island_sack.gd`, `--island-fall`).** Walks to the nearest Quiet ruin (within
600 m, else the nearest of any grade), stands in front of the first Zombai past its first minute
ashore, and if that's within `LURE_OUT` (30 m) of the pad's edge it walks out from the ruin's
middle whenever the Zombai is within 6 m (a forward walk, never a backpedal: the backpedal is
capped), then stands and takes the grabs. After the fall: s2c_sack must come, the come-to must be
dry, outside any ruin and within `COME_TO_FARTHEST` (or at a landing within `COME_TO_LANDING`),
then the walk back, holding 25 m off while a Zombai stands within 12 m of the sack, then the open.

**What didn't work first time.** Without the lure the guard put the bot down 7 m from its ruin,
went home over the sack and put it down twice more on the way back (3 falls, 3 fetches, the sack
moving each time). The lure also missed at first because it only counted `hunt` as "after us": a
walker in its `grab` or `recover` state made the bot walk back up to it. `engaged()` now counts
all three. After the fetch the bot steps away from any Zombai within 15 m so a late grab doesn't
start the story over.

**Local run** (enet, JSON store, 330 s): ruin Burned Farmstead (Quiet) 247 m off; met walker 0;
lured 29.9 m; fell once at 92.8 s; came to 60 m off; waited 7.4 s for the walker to drift off
the sack; walked back 9.8 s; opened once; pack grew. Server log: "knocked down at ... came to
at ...".

Tests: `test_gameplay_island_sack.gd` (the lure, the wait, a come-to on every ruin of v4 against
the server's `come_to_spot`, a ruin from every landing, the whole flow on a fake bot);
`tests/bot_test/test_island_fall.py` (the verdict). Not run locally: the full 3-minute bot test
(CI runs it).

Notes for next time:
- The phase adds a server for about 330 s alongside the basics day. If CI time gets tight, it
  could share the basics server instead, but only once the two bots are sure to pick different
  ruins (the basics bot fails if its ruin's guard is already gone).
- `walk_secs` is per walk back (waits taken out); `waited_secs` adds up over every fall.

**CI's first run failed** (run 49652078532): at Burned Farmstead the bot met walker 0 and never
fell in 330 s. Reproduced locally with CI's bot name (same landing, same ruin). Two causes: the walk's
stuck check reset every frame because a wandering walker's front moves a little each frame
(`GOAL_MOVED`, 4 m now), and a walker after us but held up behind the farmstead's wall while the
bot stood waiting for it to close in (a deadlock). Now a walker after us that hasn't come 1 m nearer
in `STALL` (8 s) is gone to, and a walker that hasn't seen us in 6 s is called with a swing at the
air (fighting is loud). With both, the farmstead falls at about 150 to 180 s, so `ISLAND_FALL_PLAY`
is 420 s (still under the basics day's 480, so no wall time). 3 of 3 local runs passed, two of them
at the farmstead.
