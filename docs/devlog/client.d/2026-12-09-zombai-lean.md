# The Zombai lean with their momentum

- `ZombaiGear.step` already measured each figure's smoothed ground acceleration for the gear
  springs; it now also keeps `momentum` and adds it to the pose's Root (pitch, roll) with the
  neck taking some back, using `AvatarAnimator`'s `MOMENTUM_*` constants so the living and the
  dead lean alike.
- `ZombaiFigures._with_gear` passes `lean = false` while the figure staggers, trips,
  stumbles, grabs or recovers; those clips set their own balance. A downed figure never
  reaches the gear.
- Walkers shamble slowly; with the 1.5 m/s^2 dead zone they barely lean except lurching off.
  The sprinter at 7 m/s round a bend banks about 0.1 rad.
- The feed is 5 Hz and interpolated, so the acceleration is smoothed twice (velocity at 12/s,
  acceleration at 20/s) before the lean's own 7/s; no visible jitter in the unit run, not yet
  seen on a live server.
