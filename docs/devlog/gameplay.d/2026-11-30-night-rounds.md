**Item:** Basics 2: night rounds (gameplay backlog, top open item after walker cloth).

**Fun:** a night used to be one even trickle of walkers; now it has a rhythm you play to. A
wave comes at nightfall with a far chorus you hear before you see anything, you hold together
for two and a half minutes, then the open goes quiet and you get a minute and a half to
bandage, stoke the fire and craft before the next, thicker wave. Clearing a wave and hearing
the quiet is the payoff.

**What shipped (ws/builder/night-rounds):**
- `Gloam.night_round(world_seconds) -> {round, wave, left}`: pure maths on the world clock.
  From `WorldClock.NIGHT_START`, waves of `ROUND_WAVE` 150 s then lulls of `ROUND_LULL` 90 s.
  A 1056 s night is rounds 1 to 4 whole and a 96 s round 5 cut off by dawn; midnight is 48 s
  into round 3. `night_elapsed`, `round_bonus(n)` (+1 per round after the first, at most
  `ROUND_CAP_MAX` 3), `describe_round` for the log.
- `Gloam.rise_near_players(..., rounds := {})`: in a lull nothing rises in the open (ruin
  guards keep their own refill); in a wave rises come every `RISE_EVERY_WAVE` 8 s (12 on a
  plain night), the cap is `cap_near + round_bonus`, and the tick a new wave starts every
  online player's next rise is due within `WAVE_ARRIVE` 3 s (staggered). With no `rounds`
  the old day and night rules hold, so the existing tests and /gloam are unchanged.
  `state.wave_round` remembers the wave (old states without it read 0).
- `Server._tick_gloam` passes `Gloam.night_round(world_seconds())` and logs
  `[gloam] night round N: the dead are rising (...)` and `... is over: a lull` once each
  (`_say_round`). No protocol change, no migration: nothing is saved.
- Client: `NightRoundsCue` (game/client/night_rounds_cue.gd) works the rounds out from
  `TimeDial.current_seconds()` twice a second and plays `Sfx.rising()` when a wave starts
  (never on the first look after a login, so joining mid-wave is silent). `Sfx.rising`: five
  sagging sawtooth throats under a breath of wind, low-passed twice for distance, 3.6 s,
  -7 dB. No words (owner direction 10), no horn or sting (art bible 11).
- Bot test: the night phase now starts its clock 5 s into round 3's wave
  (`NIGHT_AT_FRACTION` is computed from `NIGHT_START`, `ROUND_WAVE`, `ROUND_LULL`), so the
  whole phase is a wave; it was midnight, which would have left only ~100 s of wave and is
  fragile if the constants move. `night_log_problems` now also wants the wave line.
  `test_qa_night_walkers` checks the Python copies of the constants against Gloam.
- Tests: `test_gameplay_night_rounds.gd` (the clock maths, lull holds, wave arrives within
  seconds and thicker but capped, the plain night unchanged, the client cue, the sound).
  `test_gameplay_gloam::test_on_by_default_and_off_switch` now pins its server to noon:
  it ticks `test_now` but not the world clock, so in a real-time lull nothing ever rose.
  Local: 1164 unit tests pass; a 120 s, 8-bot websocket run with the night phase passed
  (night bots saw 22-23 walkers each, 13 put down, 10 grabs).

**Calls made:**
- Rounds are on the clock, not per player or per band: everyone on a server is in the same
  wave, so friends share it and the client needs nothing new on the wire. A player who logs
  in mid-wave just gets the wave.
- No lull cue: the quiet is the cue, and a second sound would make the rhythm noisy.
- Walkers already up stay up in a lull (they still crumble when nobody is near): ending a
  wave by deleting walkers would feel fake.
- The cue plays even if a server runs with `--gloam=0`; only tests and screenshots do that.

**Notes to next time:**
- Combat milestone 1 ("Week 02 with night rounds") is next in the owner's plan; the sprinter
  (Combat 5) fits naturally as a late-round arrival (`round >= 3`).
- If the wave feels samey, vary the wave length by round or let round 3 bring a pair at once.
- `Gloam.describe` grew; the bot test only checks its `on: walkers rise near players` prefix.
