## 2026-12-09 — the thunk and the quiver

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: follow-up from "arrows stop at walls". A blocked shot used to just end in the air.

- `ArrowFlight.launch(..., into_wall)`: when the client's `ArrowPath.stop` falls short of the
  bow's reach, the flight is `stuck`. At the end it stays `STICK_SECONDS` (1.4 s) pointing the way
  it flew, its shaft swaying by `quiver(since)` (0.14 rad at 9 Hz, damped at 4.5/s), then goes.
  The server's drop already lies at the wall's foot, so the arrow is still there to pick up.
- `cut()` (the server said it struck a body) clears `stuck`: a hit never sticks.
- `Sfx.thunk()`: a 0.3 s hard wooden tock with a splinter of noise and a 95 Hz buzz that dies
  away, peak about 0.35 full scale, played from the arrow (AudioStreamPlayer3D, unit size 4).
- `client.arrows_stuck` counts them. The bot test's side of this is gameplay_bow's
  `walled_shots`, which comes from the same `ArrowPath.stop`. Bots stay art-free, so the
  drawing is covered by unit tests only.

Art bible: no glow, no particles, no words: a sway and a sound.
