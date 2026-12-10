### The dead-nerve twitch (2026-12-10)

- `ZombaiBody.twitch(p, t, id, sd)` lays a `TWITCH` (0.35 s) jerk over the drawn pose, in over 0.04 s and out from 0.08 s. Time is cut into `TWITCH_EVERY` (3.5 s) windows. A hash of the walker id and window number decides whether that window twitches (`TWITCH_CHANCE` 6 in 10), when, which side, and whether it's the head (head jerks round and down, neck follows) or a shoulder (chest rolls, upper arm jerks out, elbow bends, head ducks away).
- Applied in `ZombaiFigures.sync` after the spot jolt, only for states in `Gloam.UNAWARE` (wander, drawn) and kinds in `TWITCHERS` (walker, brute). Sprinters already lope and fidget. Crawlers drag. Hounds have their own body.
- Purely visual and deterministic from the figure's own clock (`f.t`), so nothing touches the wire or the server.
- Tried and dropped: twitching hunting walkers too. It fought the stare and made the hunt read as jittery rather than locked on.
