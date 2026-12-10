### The spotted jolt (2026-12-10)

- `ZombaiFigures.sync` notes `spotted_at` when a walker's view state goes from `Gloam.UNAWARE` (wander, drawn) straight to `hunt`. One that first comes into view already hunting doesn't jolt.
- `ZombaiBody.spot(p, s, sd)` lays a `SPOT` (0.8 s) jolt over the drawn pose, after the stare: in over 0.1 s, out from 0.25 s. Root up 3 cm, spine -0.25, chest -0.15, head -0.35 with the loll straightened, upper arms -0.4 and out 0.18, elbows -0.3.
- Walkers, sprinters, brutes and crawlers; hounds have their own pose and aren't changed. It lines up with the groan the server's turn-on event already plays.
