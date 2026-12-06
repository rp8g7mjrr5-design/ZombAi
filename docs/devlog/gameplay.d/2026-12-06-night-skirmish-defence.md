## 2026-12-06 — night-skirmish-defence

Item: gameplay "Basics 2, Combat 6: the night skirmish in the bot test" (top of the gameplay backlog; integrator 2026-12-06 said it is next). No playtest reports, `main` green, no open builder PR, no open owner PR; the owner's branch pushed in the last 3 days (`claude/project-thread-mo4mub`) touches character art and `client.gd`, nothing here.

**Fun:** the block, the parry and the dodge (Combat 1 to 3) are now proven every CI run in the place players use them, a crowd of walkers and sprinters in the deep of the night, not only against one summoned walker by day (`gameplay_gloam`).

Sized down to fit one run: the bots defend; the before/after clip and wear in the night are follow-ups (backlog note).

What changed (test code only, nothing players see, so no changelog fragment):
- `qa_night_walkers.gd`: after the let-in grab, every `SWINGS_PER_DEFENCE` (2) haymakers the bot holds its fist up to `DEFEND_WAIT` (3 s) for the walker in front to wind up (`threat()`: state "grab", windup left, within 2.6 m), then meets it with the next of parry / block / dodge. The rotation starts by night number (`first_defence`), so night1 opens with a parry, night2 a block, night3 a dodge. A parry raises the guard `PARRY_LEAD` (0.14 s) before the grab closes, from the wire's `windup_left`; a block raises at once (the same frame, not the next); a dodge goes straight back. Each try settles as parried / blocked / dodged / through / elsewhere from s2c_block, s2c_dodge and s2c_vitals (`outcome()`; a block's lost share comes as vitals then s2c_block, and the block wins). Counted per defence and against sprinters (`vs_sprinter`). Fails on a parry with no guard of ours up, or a guard or dodge refused for a reason other than busy/dead (busy/tired/winded/dead for a dodge).
- `run_bot_test.py`: `night_defence` and `defence_problems`, printed as "night defence: ..."; fails if bots raised a guard for 4 or more grabs and none landed on it as a block or a parry. Parries alone and dodges are reported, not failed (a 0.25 s window read over a 5 Hz wire).
- Tests: `test_qa_night_walkers.gd` (rotation and helpers, a parry on time, a block then a dodge, a parry nobody tried) and `test_night.py` (`NightDefenceTest`, 4 tests).

Local results: unit tests all pass but one (fixed: the block went up a frame late), then the two changed unit files 14/14; `test_night.py` 17/17. Night phase alone, two local WebSocket runs, both PASSED: parry 2 of 5 and 2 of 7 parried, block 2 of 4 and 1 of 5 blocked, dodge 4 of 4 and 4 of 5 clean; the club still beats bare hands (0.88 vs 5.17, 1.75 vs 3.57 blows a down). Did not run the full 3-minute test locally; CI does.

Watch: most guard tries end "elsewhere" (a friend's haymaker staggers the walker mid-windup, or its grab goes to the bot next to us). Defending every 2 swings didn't stop downs (6 to 8 bare-handed downs, 4 to 8 club downs a run). If the new check ever flakes, see the backlog follow-up rather than loosening the parry.
