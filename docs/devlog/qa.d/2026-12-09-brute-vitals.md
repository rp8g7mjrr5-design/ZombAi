## 2026-12-09: the brute fight waits for the vitals check (combat thread)

Main went red on bot `_8` (`gameplay_brute`) at 46bd439 and 923eb7b, green again at 194d6b0,
with no brute code changed: "brute 3's slam landed through our dodge", then "never slammed our
guard", "never dodged", "never crushed". The same bot's `gameplay_vitals` showed `hurts=1`.

Cause: gameplay_vitals restarts on a login it didn't finish in, and fires "/hurt 30" 10 s in.
The brute starts 6 s into the second login, so when the vitals check had to start over, its
"/hurt 30" (and later the "/hurt 1000" knock-down) could land inside the dodge window: a 30 point
drop reads as the slam landing through the dodge, and the rest of the fight falls apart from
there. Whether it overlapped came down to timing, so it was red on some runs and not others.

Fix: `bot_behaviour.vitals_done()` (also used by `heal_for_fight`), and gameplay_brute's
`_others_done()` waits for it as it already waits for gameplay_sprinter and gather_v3. A brute
fight that can't start before the run's quiet end is counted as skipped, as before.
