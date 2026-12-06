## 2026-12-06 — night-wear

Item: first, `main` was red on 39381aa (#335's merge commit): the client smoke test's feedback check failed "gather press -> bar (pine): 633 ms (limit 621 ms = 100 + two 260 ms frames)". The answer came on the very next frame; that one frame on the software-rendered runner was just slow. #335's own PR run passed, so this is a flake, and a red `main` comes first. Then gameplay's "Wear in the night skirmish" (top of the gameplay backlog with the rest of Combat 6). No playtest reports, no open builder or owner PRs; the owner's branch pushed in the last 3 days (`claude/project-thread-mo4mub`) is character art and `client.gd`, nothing here.

**Fun:** the crack-before-the-break promise ("never a death the player couldn't have seen coming") is now proven every CI run in the dark, in a crowd, not only in a unit test: a cracked club tells you at login, snaps on its last blow, and you fight on with your fists.

What changed (test code only, nothing players see, so no changelog fragment):
- `tests/client_smoke/feedback_check.gd`: each sample also records the slowest frame it waited through, and its limit uses that frame when it was slower than the median, capped at `SLOW_FRAME_SLACK` (1.5) medians. The frame cap (`MAX_FRAMES`) is unchanged and is what catches a client that waits; the cap on the slack keeps a press that stalls a fast client for a long frame failing (unit tested: 300 ms in one frame at 60 fps still fails).
- Night phase: the second night bot (`*_night2`) is now seeded with a wooden club `NIGHT_WORN_LEFT` (2) landed blows from breaking (`seed_armed.gd --worn-left`, saved in `characters.wear` and read back, so it is also a saved-wear-loads check). `qa_night_walkers --worn`: the login's s2c_wear must show it cracked; a break must be told once, naming it; any club swing after the break fails; swings after the break are counted (`wear` stat). `run_bot_test.worn_night_problems` fails if it struck its last blows and never broke (unless knocked down first, since the sack takes the club), and prints a "night wear:" line.
- `defence_problems` (from #335) now counts only grabs that came to a raised guard (parried, blocked or through). My first local night run failed it with 9 raised guards, 8 of them "elsewhere" (the grab broke on a friend's blow or went to the next bot), which never tested the guard at all. That is #335's "only if the check flakes" follow-up, done the honest way: the check still fails if 4 grabs reach a guard and none holds.

Not done: **repair after the night.** A broken club is gone (repair mends a worn one, never a broken one), and the night phase never reaches dawn or a bench. Repair at the bench is proven by `test_gameplay_wear.gd` and the refusal probe in `gameplay_wear`. A follow-up is in the backlog note (a cracked spear that is repaired at Spawn Meadow's bench after the bot comes to).

Why seed in the save, not `/vitals wear`: the night server runs with `--dev-commands=0` like the live world, and a club lands only about 6 blows a night, so the 22 blows between the crack (15% of 150) and the break can't both happen in 60 s. Seeding it already cracked proves the warning is told before the fight; the break follows 2 blows later.

Local results: unit tests (see PR), `tests/bot_test/test_*.py` all OK. Night phase alone, two local WebSocket runs: both "cracked at login True, broke 1", then 7 and 4 bare-handed swings, 0 knockdowns; run 1 failed only the old defence check (fixed above), run 2 passed. Did not run the full 3-minute bot test or the client smoke test locally; CI does.

Watch: the worn bot's "broke after 1 blows" counts blows that struck a walker as heard in s2c_gloam_hits, while the server wears on every landed swing, so the numbers can differ by one; the check only uses the bot's own count as a lower bound.

**Second run (17:07):** CI went red on "night: no walker grabbed anyone all night" although two
bots were grabbed: every grab that night came from a sprinter, and the server logs those as
"walker N swiped ...". The server-log check now also takes "swiped" and a parried grab
("walker N's grab on ... was parried"); `test_night.py` covers both. Same flake would hit `main`.
