# The basics run, part 3: the first night (ws/builder/basics-first-night)

**What a player feels:** nothing new on screen. The promise is that the first night (make a fire
in the dusk, hold it through the first wave) can never silently break, because one bot plays it
every run, straight after its first day.

**How.** The clock can't be wound on a server with dev commands off, so the night is a second
leg (the backlog item's "a second server leg"): once the day leg has eaten, `run_basics` calls
`run_basics_night`, which starts a new basics server on the same `AIMMO_DATA_DIR` with the clock
`BASICS_DUSK_LEAD` (65 s) before nightfall. The same bot logs back in (`--basics-night`,
behaviour `qa_basics_night.gd`, one login) where it logged out, by its camp:
- `fire`: campfires are not saved (`Campfires`: "a restart puts every fire out"), so it gathers
  a campfire's wood and stone in the dusk, walks to `BENCH_STAND` (3.5 m) from its own bench
  (s2c_benches, the nearest within 250 m of where it logged in), makes the campfire there and sets
  it down facing away from the bench.
- `night`: in round 1's wave (`Gloam.night_round` on the synced world clock) it keeps to its
  fire and puts down every walker within `FIRE_GUARD` (9.5 m) of it, stepping out to the ring's
  edge to swing. The step is played once the wave turns to its lull with nothing left at the
  fire. Knocked down, `LULL_CLEAR` (30 s) into the lull with walkers still there, or a wave where
  no walker came: fail.
- The harness folds the night's step times into the day row as the day's "eat" plus seconds into
  the night leg (`merge_night`), so the fun report's basics line reads on: `... eat, fire, night`.
  Its stats sit under the row's `first_night`. Cooking is the only pending step left.
- `qa_basics_night.gd` extends `qa_basics_run.gd` to reuse its gathering, crafting, placing,
  walking and fighting. It overrides `_on_placed`, `_on_struck` and `_on_gloam`.

**What didn't work first.** The first local run lit the fire 22 s in, saw the wave come and go,
and not one walker came to the fire. The dead rise 26 to 40 m from you (`RISE_MIN`, `RISE_MAX`)
and see 14 m at night, and a player standing still makes no noise, so three rose and wandered and
the cap stayed full. That is the game working (the fire is a refuge), but a night where nothing
came tests nothing, so the bot calls them in as the night phase's bots do: with nothing at the
ring in the wave, it steps 4 m toward the nearest walker it can see and swings at the air every
5 s (a swing is a noise of `NOISE_RADIUS` 25 m). Backlog follow-up: if a real first night feels
empty at the fire, the wave could rise some already drawn to it.

**Local runs** (seed 1126 v3):
- ENet, day then night: day as #645 (eat at 135.2 s); night fire 22.2 s after login, wave seen,
  6 walkers seen, 3 came to the ring, 3 put down (35 swings, 26 of them calls), night at 191.8 s;
  the leg took 210 s wall time. No failures.
- WebSocket, day then night: day eat at 171.6 s; night fire 46.7 s after login (just after the
  wave began: gathering the stone took longer), 4 seen, 1 came, 1 put down, night at 192.3 s.
  No failures. One "bench" refusal: the bot turned away from the bench and pressed in the same
  frame, before the turn reached the server; it now turns on arrival and waits `PLACE_SETTLE`.
  The lead went from 55 to 65 s so the fire is lit in the dusk on a slow gather too.
- WebSocket, the night leg again on that save with both fixes: fire 48 s after login, before the
  wave, no refusals; 5 seen, 2 came, 2 put down, night at 200.6 s; the leg took 220 s.

**CI's first run (PR 649) failed:** "no workbench of ours within 60 m of where we logged in". The
day leg ate 23 s after its camp: it had walked off to scrub for berries, so it logged out over
60 m from its bench. The search is 250 m now (the basics world holds only its bench), and the
bench list is kept from every s2c_benches and our bench picked when the fire needs it. A local
run on Postgres over WebSocket then passed: bench 37 m from the login, fire 45 s in, 5 came, 5 put
down.

**CI cost.** The night leg adds about 3.5 to 4 minutes to the long bot test (a server boot, 65 s of
dusk, the 150 s wave). `BASICS_DUSK_LEAD` is the only knob that isn't game rules: the fire was lit
22 to 47 s after the login in the two local runs.

**Merged after the hunt and the cook (#648).** #648 landed first: the day now ends at `bow`,
`hunt`, `cook` (the hunt and the cook skipped with a reason when no herd is in reach), `PENDING`
is empty, and the night's `fire`, `night` follow `cook` in `BASICS_STEPS`. Three fits for the
night: `merge_night` counts from the day's last step, not `eat`; the bot puts the club back in
hand before it fights (the day can leave the bow there; `_defend` now holds the club too); and a
bench past `BENCH_WALK` (120 m, after a far hunt that cooked at a carried fire) means a new camp
where it stands (the day's camp flow) instead of a long walk at nightfall. A local run of the
merged code on Postgres over WebSocket passed: hunt skipped (nearest herd 1779 m), the bot still
carried the bow step's spare campfire so the fire was lit 6 s in, 5 came, 5 put down.

**CI time.** #648 measured the Bot tests job at 17 of its 25 minutes, and its hunt adds 1 to 4.5
minutes; the night adds about 4. The job's `timeout-minutes` is 35 now (`.github/workflows/ci.yml`).
If it creeps past 30, split the basics run onto its own runner (parked qa item).

**Next self:** watch the night line in CI's basics run (`the first night: ... came= downs=`). If
`came=0` shows up, raise `CALL_OUT`; if the bot is knocked down at the ring, have it bandage (it
often carries cloth from its first put-down) or block.
