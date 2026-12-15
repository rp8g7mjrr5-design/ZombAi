## 2026-12-15 — risen-stir

### Watch the risen dead on a real client at night
This was builder 1 of four parallel builders the owner started ("run em"). I took the claim `claim/builder-risen-dead`, not `builder`, so the other three could run. The item was the world backlog's top one.

**Real client, real server.** I ran a v4 island (`--world=1126:4:3000`, `--gloam=1`, `--clock-offset` to about 00:40), with the client under xvfb on opengl3 (`tests/client_smoke/risen_shots.gd`, a scratch shot script kept like `zombai_shots.gd`). Then I typed "/gloam risen", which uses the same `Gloam.get_up` as the battlefield's line and the lime pit. I logged every frame from the first one the walker was drawn:
- t = 0 to 1.1 s: state trip, hips 0.12 m off the ground. It is lying from the very first frame.
- t = 1.5 s: hips 0.34 m. t = 1.8 s: 0.39 m (getting up).
- t = 2.2 s: hunting. By t = 2.7 s it is standing (0.76 m).

The first pose is never blended in from standing. `ZombaiFigures.sync` takes the target pose outright when a figure's pose is empty, so **no "start lying" pose is needed**. Shot: `/mnt/project-files/animation/risen-dead/battlefield-risen-real-client.png`.

**The three places, with the real rules.** There is no teleport, so I wrote a scratch render (not committed; described here). It builds the v4 island (1126) with `WorldBuilder` and `RuinKit` at night. It wakes each place with the real server functions (`Gloam.rise_from_the_pit`, `rise_on_the_line`, `rise_at_feeding_grounds`), steps `Gloam.step`, and draws through `to_wire_near` → `ZombaiView.feed` → `ZombaiFigures.sync`.
- **Lime pit** (the first burning ground): two dead lie face down on the pit's dark lime slab, one half under the plank, then get up and come on. The slab is a flat piece about 9 cm proud of the turf, not a dish, so the bodies lie a little into it. That reads as lying in the lime, and nothing pokes through. Shots: `lime-pit-night.png`, `lime-pit-close.png`.
- **Battlefield line** (stood on the first `shield_line`'s middle): three fallen appear lying 7 to 11 m off among the shields and rise together. Shot: `feeding-and-line-sheet.png` (bottom rows).
- **Feeding ground** (the first of 12, from 40 m): the three hounds stayed in `wander` the whole 12 s. They were within 3.3, 4.7 and 5.0 m of the carcass and moving in 29 to 40% of the samples, so they read as **idling round the carcass, not milling**. Once in 12 s two hounds stood inside each other (filed as a follow-up). Shot: `feeding-ground-pack.png`.

**What was wrong: a thud for a fall nobody saw.** A figure made in a trip already past `TRIP_FALL * 0.75` had `thudded` false. So on its first frame it played the "hits the dirt" thud, a fall sound with no fall on screen. Every risen walker did this. Now:
- `ZombaiFigures.seen_lying(st, since_trip)`: true when it is first seen down (past the thud point, before the get-up).
- A figure first seen in a trip past the thud point is marked thudded. If it is still lying, it gets `rising`.
- When its get-up starts (`TRIP_FALL + TRIP_LIE` into the trip), it gives one low groan (`STIR_PITCH` 0.78, `STIR_DB` -2), and its next groan is set on the hunt clock. It doesn't stir if the state changed first (put down while lying).

The clean fight rule (no text, threats told by motion and sound) is why it groans: you hear the dead stir about 0.8 s before they stand.

**Tests:** `test_client_risen_stir.gd` (4 tests):
- what counts as seen lying;
- a `get_up` walker's first drawn pose is down (root below -0.3, far below a stander);
- a risen walker never thuds and stirs exactly once, at `LINE_LIE` (±0.06 s);
- a walker seen tripping in view still thuds and never stirs.

This is client-only, with no protocol or server change. The wire side is already checked by the bot behaviour `gameplay_risen`, so I added no new bot behaviour and ran no local bot test. CI runs it.

**Next self:** the hound overlap at feeding grounds (follow-up). The night crowns' orange reads hot in these software-GL night shots, which is the parked "night crowns' neon share" item, not this one.
