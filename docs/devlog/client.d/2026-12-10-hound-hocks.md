### The hound's hind legs (2026-12-10)

- `HoundBody` gets a fourth baked mesh, "hind": the thigh angled forward `HIND_STIFLE` (0.35 rad) to the stifle, the shin back `HIND_HOCK` (0.6 rad) to a bare hock, then the hock bone near upright (`HIND_CANNON_TILT`) to the paw. The paw lands about under the hip at the front leg's length, which is tested from the constants.
- `build()` gives Leg2 and Leg3 the hind mesh. `pose()` and `apply()` are unchanged: the leg still swings about the hip, and a fixed crook already reads as a dog in motion.
- Triangles stay under 1k (tested).
- The tail: three segments from `TAIL_ROOT`, each drooping more (`TAIL_BENDS` 0.55, 1.05 and 1.35 rad down from straight back) and thinning to the tip. Got the cylinder's tilt sign wrong at first (each piece pointed up and away); the test now pins each piece's axis back up toward the rump.
- Next, the rest of the item: a far LOD for the hound (fewer segments past 30 m).
