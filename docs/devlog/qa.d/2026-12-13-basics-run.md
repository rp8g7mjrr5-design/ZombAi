**The basics run, part 1: one fresh bot plays the first hour (claude/project-thread-y5pxhi).** Owner's thread, 2026-12-13 (a Sunday of parallel builders).

What it is: `tests/bot_test/behaviours/qa_basics_run.gd`, active only with `--basics`, and a new
last phase of long bot runs, `run_bot_test.run_basics` (skip with `--no-basics`). One more server
boots on the live island (`1126:3:3000`, generator v3) with `--dev-commands=0` like Railway,
`--gloam=1` so the Zombai are out and the ruins guarded, and a clock offset to late morning
(`BASICS_AT_FRACTION` 0.40, so the whole run is in daylight; a unit test checks). One fresh bot,
one login, presses only what a player presses:

1. `look`: a new character has no look; it sends `c2s_set_look` (what the creation window sends)
   and waits for its own `s2c_look` echo, unchanged.
2. `ashore`: the island, within 40 m of a landing, on dry sand.
3. `pickaxe`: gathers the nearest wood it is short of (driftwood and the washed-up crate on the
   beach, ash or pine trees if the beach runs dry) until it holds a pickaxe's and a club's worth,
   then `c2s_craft("wooden_pickaxe")`.
4. `weapon`: `c2s_craft("wooden_club")`, then puts it in hand (`c2s_hand_set` / `c2s_hand`) and
   waits for `s2c_hands` to say it is held.
5. `ruin`: walks to the nearest ruin (`Ruins.nearest`) until it stands on the pad.
6. `fight`: any Zombai within 30 m is the fight, on the way or at the ruin: walk in, face it, light
   swings from 1.5 m (inside the club's 1.9 m reach) until `s2c_gloam_hits` says one is down. Every
   swing must be with the club.
7. `loot`: the ruin's loot spots nearest first, `c2s_place("search")` from 1.6 m after standing
   still 0.4 s, until one says yes; the pack must grow.

The phase fails on any step not reached (with the bot's own reason), on steps out of order (the
fight may come any time after the club is in hand), on a knock-down, or on any error line. Step
times go in `fun_report.basics_summary` and the fun table's "basics run" line, with "cook and
eat, night" listed as not played yet. The bot logs out 3 s after it is done, so the phase costs
CI only what it plays.

Runs here (4 cores, ENet, three landings by bot name): Woodcutter's Hut 249 m off, done in 70 s
(phase 193 s, before the early logout); Burned Farmstead 251 m, 139 s (2 walkers down, phase
162 s); Watchtower (Uneasy) 444 m, 107 s, the fight came on the way at 42 s (phase 129 s). So
expect about 2 to 3 more minutes on the long bot test.

Walking: straight lines, and every 1.5 s a walk that gained under 1.5 m steps round 75 degrees for
1.4 s, alternating sides. Enough for these three (0 to 3 detours); a far landing over hills is
where it would lose time (follow-up in the backlog note).

Tried and dropped: timing `ashore` as 0 s (where the login put us) made it come before `look` and
fail the order check; it is marked once the look is on, which is also where the real creation
window sits (on the beach). And the first order check failed a fight on the way to the ruin,
which is a real player's first fight as often as the guard is.

Not yet (item stays open): cook and eat (a fresh character is full, and meat needs a grazer, a
bench and a fire), and the first night. See the backlog note's follow-ups.
