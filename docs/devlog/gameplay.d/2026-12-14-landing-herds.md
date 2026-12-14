**Generator v4: a herd near every landing** (ws/builder/landing-herds; the "Game near every landing" follow-up from the basics run's hunt, claude/project-thread-wlg5io).

The basics run found that on v3 only the first landing has herds (the ring round `WorldGen.spawn_point()`); v4's wild herds helped, but the nearest grazer to some landings was still 470 to 650 m off (seed 1126: 63 353 478 409 331 633 407 m; seed 7: up to 636; seed 42: up to 652).

What shipped: `Wildlife._add_landing_herds`, v4 only. For each landing with no herd home within `LANDING_HERD_REACH` (300 m), one herd of 3 or 4 is placed 70 to 220 m from it on good ground, off every ruin pad and `HERD_SPACING` from other homes. Its own rng (`SEED_OFFSET + 2`) and appended after the wild herds, so the landing ring and the wild herds keep their homes and ids. After: seed 1126 63 163 186 76 73 154 94 m; seed 7 at most 293 m; seed 42 at most 257 m. 64 to 85 grazers on 1126.

Why I picked it: the brief's basics are nearly all proven; this is a basic (zombie survival's first meal) that a player who washes up at six of seven landings couldn't do in their first hour. It is v4-only, so the live v3 island is untouched (its "18 grazers in 5 herds" test still holds), and v4 is open until the 7 January wipe.

Didn't do: anything for v3 (frozen and live); the qa follow-up that makes the basics run's hunt a failure rather than a skip waits for `BASICS_WORLD` to move to v4. `qa_basics_run.HUNT_REACH` (700 m) could drop to about 350 m then.

Unit tests: `test_world_wild_herds.gd` gains a herd-within-300 m check on every landing on seeds 1126, 7 and 42, and an order/determinism check. Locally 2378 passed. Bot test not run locally (v3 and Ashgrove herds are unchanged; CI runs it).
