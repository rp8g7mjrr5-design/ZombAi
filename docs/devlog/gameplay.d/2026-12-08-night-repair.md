## 2026-12-08 — night-repair

_Owner-approved extra run past the week's builder budget (project thread "Add repairing gear at night")._

Item: gameplay "Repair in the night phase" (follow-up from #336), taken with the round-boundary
half of qa's "the rest of armed nights". Open owner PRs #343 (market town) and #344 (clumsy dead)
touch `run_bot_test.py` and `server.gd`; this PR stays off their lines (the island phase's bot
command and the doc paragraph above it in `run_bot_test.py`; no server change at all).

**Fun:** the fix-up between waves (the wave ends, you run home, mend the cracked spear, go back
out) is now proven every long CI run where it really happens: at night, with walkers about, in a
lull, at the bench in Spawn Meadow.

What changed (test code only, nothing players see, so no changelog fragment):
- `seed_armed.gd --spare=<item> --spare-left=N`: the pack also holds that item saved cracked
  (N uses from breaking) and exactly `Wear.repair_cost` of parts (2 pine wood for a wooden spear).
  It refuses a spare that isn't cracked, is broken, or would go in hand before the weapon (a
  stone spear would), and reads the save back to check all of it. Static helpers `spare_problem`,
  `pack_for` and `wear_for` are unit tested.
- `qa_night_walkers --repair=<item>` (only with `--worn`): keeps the world clock from
  s2c_world_time like the client; once `Gloam.night_round` says lull, it stops hunting (even with
  a walker in view), walks back to `Crafting.workbench_xz()`, stops inside `REPAIR_REACH` (3.5 m;
  the bench reaches 6) and asks `c2s_craft("repair_wooden_spear")`. The login's s2c_wear must show
  the spear cracked; a yes must come with an s2c_wear that has no crack left; a refusal other than
  "bench" fails. Knocked down first: the sack holds the spear, so it stops (reported). Stat `repair`.
- `run_bot_test.py`: `NIGHT_INTO_WAVE` 5 -> 105 (45 s of wave left at boot), `NIGHT_PLAY` 60 -> 75,
  the night log must say "night round N is over: a lull", the worn bot is seeded with the spare
  (`NIGHT_REPAIR`, 20 uses left) and `repair_night_problems` fails a bot that played
  `NIGHT_REPAIR_LULL` (20) seconds of lull, wasn't knocked down and never repaired. A new
  "night repair:" line. `test_night.py` keeps the timing honest (enough wave for the fight, enough
  lull for the repair, never into round 4's wave).

Why the lull, not dawn: dawn is ~600 s away from round 3; the lull is the game's own "between
waves" and nothing new rises in the open then, which is exactly when a player would go mend.

Local results: all unit tests (1425, then the night file again after a fix: 19 ok). Night phase
with 4 bots on WebSocket (`--bots 4 --duration 120`, other phases off): PASSED. Lull from 41.7 s,
walk to the bench 8.9 s, one ask, repaired at 50.5 s, spear whole after; the rest of the night
held up with 45 s of wave: 16 walkers seen per bot, grabs and downs, club 1.25 blows a walker vs
fists 3.71, guard held, the cracked club broke after 1 blow. Did not run the full 3-minute bot
test or the client smoke test locally; CI does.

Watch: the wave is shorter now (45 s at boot instead of the whole 60 s), so the armed and defence
checks see a few fewer fights. They stayed well clear locally; if `defence_problems` starts
reporting fewer than 4 guard tries, that is why. Fights also continue into the lull with walkers
already up.
