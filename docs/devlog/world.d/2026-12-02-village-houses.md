# The abandoned village, part 1: houses round a well (ws/builder/village-houses)

Split "Basics 4: the abandoned village (grade 2)" in two, as the hut's devlog planned: this
run did the houses, the well and the loot; the tall far landmark (a broken church or barn)
is the next run.

- `RuinLayout.village(layout_seed, site_pos)`: a well 0-2.8 m off the middle (the green), 4 or 5
  cottages at 13-16 m from it, each facing it (front +z to the well, within 0.15 rad), sizes
  5.6-7.0 x 4.2-5.0 m. Exactly one keeps its roof (`roof: "whole"`), the rest are about 40%
  "half" (front slope up, back slope fallen in) and 60% "gone". Loot: a chest inside the roofed
  house (at the end away from its table), a crate inside every other house, two bodies on the
  green 2.4-5.5 m from the well, a sack by a cart in the lane between two neighbouring houses.
  7 or 8 spots, everything inside `VILLAGE_YARD` (26 m; the pad is 42).
- **The landmark's side is reserved.** The plan returns `gap` (an angle); no house stands within
  `VILLAGE_GAP` (0.65 rad) of it, and the cart never sits across it. Next run: put the church or
  barn at `gap`, 18-30 m out, and **draw it from the rng after everything else** (after the
  rubble), so every house, loot spot and searched-spot index on an island stays where it is.
  Loot spots are indexed in plan order, so append the landmark's loot at the end of `loot`.
- `RuinKit._cottage`: rubble-stone walls (0.5 m, 2.4 m tall where they stand, some blocks in
  a patchy grey limewash `LIME`, a new static var from STONE and LINEN), a door gap with a
  timber lintel, stepped stone gables (4 steps, each as wide as the roof is at its top: 3 steps
  first poked through the thatch as dark slots in the shots), a thatch roof on a ridge. The
  whole house has its door hanging open inward, a trestle table and a stool. Not burned (no
  CHAR): the village was left, not fired. About 30-40 parts a house, 180-260 a village.
  The whole roof, its ridge and the gables are drawn far (900 m): the roofline reads from
  120 m at golden hour in the shots.
- Gameplay needs nothing new: `all_loot_spots()` reads the plan, the server fills the spots
  from the grade 2 table, `WorldSolids.landmark_solids()` gives the camera solids. This adds
  loot spots to the live v2 island's villages: additive, no terrain or save change, the same
  way the farmstead, shrine and hut arrived. Walls still don't block movement (Building 1).
- Tests: `tests/unit/test_world_village.gd` (loot count and kinds on seeds 1126 and 7, every
  spot on the ground and apart, determinism, 79 seeds of layout: houses face the well, stand
  apart, keep out of the gap, crates and the chest inside, bodies and sack outside; parts
  muted, grounded, far roofline, loot drawn on its spot). Full unit suite: 1202 passed. No bot
  test locally: the change is shared data the server only reads for loot spots, no protocol
  change, and CI's bot test plays Ashgrove (no ruins).
- Shots (opengl3 driver, seed 1126, first village), before/after at noon, golden hour and
  night, wide (40 m), close (on the green) and far (120 m):
  `/mnt/project-files/world/abandoned-village/`.

Next: the village's far landmark (church or barn) at `gap`, the last part of the item.
