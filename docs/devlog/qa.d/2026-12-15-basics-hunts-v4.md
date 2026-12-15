**Item:** The basics run hunts every run (qa backlog, top item; follow-ups from #648 and #650).

Why this one: the builder budget had one PR left this week (34 of 35), no open builder PRs, `main` green, nothing new in `docs/playtest.md`. The top qa item is a basic (zombie survival's first meal) that CI checked about one run in seven. The owner's open #667 (head blows) touches server, client and `gameplay_brain`, not the basics run's files.

What shipped:
- `run_bot_test.BASICS_WORLD` is `1126:4:3000` (generator v4, the island players get at the 7 January wipe). The night leg reads the same constant, so it moves too.
- `qa_basics_run.HUNT_REACH` 700 m to 350 m, and a camp with no herd in reach now `_stop`s the run (a failure) instead of skipping the hunt and the cook. The `skipped` field and the Python/fun-report handling of skipped steps stay (empty today), so a later step a world can't play can still be reported rather than failed.
- `test_qa_basics_run.test_every_landing_has_a_herd_in_reach`: for every landing on seeds 1126, 7 and 42 (v4), the camp is the ruin `Ruins.nearest()` picks from the landing (what the bot does), and a herd home lies within `HUNT_REACH` of it. `test_no_herd_in_reach_fails_the_run_and_says_why` replaces the skip test.

Probe numbers (camp = nearest ruin to the landing, distance to the nearest herd home):
- 1126 v4: 100, 99, 159, 124, 219, 92, 98 m. v3 for comparison: 217, then 860 to 2213 m.
- 7 v4: at most 339 m (Wrecked Cart at landing 1). 42 v4: at most 298 m.
So 350 m holds on all three with a margin on 1126; seed 7 is close, which is why the test checks it (a v4 change that moves its landing herds would show up here first).

Local run (websocket, json store, the basics phase alone through `run_basics`): ruin Burned Farmstead 254 m off; pickaxe 19.4, fight 42.2, loot 67.3, camp 143.7, eat 156.1, bow 199.8, hunt 231.4 (1 shot, 1 hit, 2 raw meat), cook 231.7 s; night leg fire 299.5, night 429.6 s; no problems. Unit tests: 2436 passed. One local run sees one landing only; the unit test covers the rest.

What didn't work first: my first local run failed to connect, because a driver that calls `run_basics` directly must set `AIMMO_TRANSPORT` itself (`main()` does it for the full run).

Next self: after the 7 January wipe v4 is the live island; only the comments calling it "the next wipe's island" need changing (backlog follow-up). If CI fails with "no herd within 350 m of the camp", the bot picked a ruin other than `Ruins.nearest()` from its landing (it walks from where it stands after the pickaxe, a few tens of metres off): check the log's `ruin=` line against the probe.
