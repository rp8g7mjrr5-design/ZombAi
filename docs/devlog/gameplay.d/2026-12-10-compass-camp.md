## Your camp on the compass (building lane, 2026-12-10)

The strip showed the Spawn Meadow (ember diamond) and, since #591, drums that beat lately, but not the camp you built. Now `CompassStrip.camp_mark` puts a small hollow ember square toward your own boundary stone (`my_stone`: the "claim" piece in `BuildPieces.placed` with `mine`) while you stand outside its claim (`BuildPieces.claim_radius_in`, so it follows the claim's growth).

- No chevron when it's behind you, on purpose: the meadow already uses an ember chevron at the edge, and two of the same colour would be read wrong. Turn and it comes into view.
- A hollow square, not a filled one, so it never reads as the meadow's diamond at a glance.
- Screenshot: `building/compass-camp.png`.

Next: if players find the camp more useful than the meadow, the meadow diamond could hide once you have a stone. Wait for playtest notes before changing that.
