# The clumsy dead (owner request, 2026-12-07)

The owner: "Zombies shouldn't walk in a straight line and they should trip and fall and trip
over each other." Built as one gameplay change in `Gloam` (rules) plus the client's poses.

## What shipped
- **Weave** (`Gloam.weave`): a hunting or drawn walker's heading turns off the line to its
  target by up to WEAVE_ANGLE (0.5 rad; a sprinter 0.18), two slow sines with a per-walker
  period (2.4 to 4.2 s) and phase. It fades out between WEAVE_NEAR (4 m) and blow_start, so the
  grab still starts where you expect it. The heading is re-aimed every tick, so a weave never
  adds up to an orbit; a 12 m night chase still closes within 25% of the straight-line time (unit tested).
- **Stumble / trip** (`Gloam.stumble`, two new STATES appended: "stumble", "trip"). Random
  ones only while hunting or drawn (STUMBLE_EVERY 16 s mean; TRIP_SHARE 0.3 are trips). A trip
  is TRIP_FALL 0.75 + TRIP_LIE 1.0 + TRIP_GETUP 1.4 s; it slides TRIP_SLIDE forward while going
  over. CLUMSY_REST 3 s of steadiness after either. Never from grab / recover / stagger.
- **Crowd** (`Gloam._crowd`, once a tick after every walker moved): pairs closer than SEPARATE
  (0.85 m) are pushed apart (one that is grabbing or on the ground holds its spot). Walking
  into another's back within TANGLE tangles at a hazard rate of 1 / TANGLE_EVERY; walking over
  a walker that is down (`is_down`) or a body put down in the last BODY_SECONDS (state.bodies,
  added in strike) at 1 / BODY_EVERY. Rolls use their own `trip_rng`, so rises are untouched.
- **Fighting a tripped one**: blows land but don't stagger or redirect it; a heavy blow on a
  stumble turns it into a trip.
- **Wire**: no protocol bump. The two states are appended to Gloam.STATES (indices 7 and 8);
  `windup_left` carries their seconds left. An older client maps an unknown index to "wander"
  (from_wire already did), so it just sees a walker stand still for a moment. Deliberate: the
  bump would force every player to update for a cosmetic difference.
- **Client**: `ZombaiBody.stumble` and `ZombaiBody.trip` (face-first fall, `prone`, push-up,
  knees, a foot under, stand), timed from the server's seconds left (`ZombaiView.since_trip`).
  A light thud when it hits the dirt, a cut-short groan as its feet go. Put down while lying
  after a trip, the body stays face down (`fell_prone`) instead of replaying the back-fall.
- **Tests**: 8 unit tests in test_gameplay_gloam, 2 in test_client_zombai. Bot test:
  gameplay_gloam's bound walker gets "/gloam trip" as soon as it shows; the wire must show the
  trip and the get-up before the grab.

## Calls made
- Bound /gloam walkers walk straight and never trip on their own: three bot behaviours rely
  on the walker coming straight down the bot's facing line within fixed times.
- Unit tests that need exact motion set `state.clumsy = false` (separation still runs).

## Notes to next self
- Tuning is a guess from the numbers, not a playtest. If the owner finds them too clumsy (a
  night of free hits), raise STUMBLE_EVERY first; if pile-ups are rare, raise BODY_EVERY's rate.
- Separation can push a walker a little into a fire's ring; the next tick's wary rule walks
  it out. Fine so far.
