# Roadside shrine set piece (ws/builder/roadside-shrine)

Split "Basics 4: the abandoned village (grade 2) and the small grade 1 landmarks": this run
did the roadside shrine only, the smallest grade 1 kind, so it fits one run. The village and
the woodcutter's hut stay on the backlog.

- `RuinLayout.shrine(layout_seed, site_pos)`: shrine (stepped plinth, pillar, niche, gabled
  stone roof) near the middle, a kneeling bench in front, a handcart (the farmstead's `cart`
  piece) 4.3 to 4.7 m behind, a few plinth stones (`rubble`). Loot: chest (the alms box, at the
  plinth's front), body (beside the bench), sack (past the cart). Everything inside
  `SHRINE_YARD` (7.5 m; the pad is 9). Lean 0.02 to 0.09 rad; about 30% have the roof fallen.
- `RuinKit._shrine` / `_bench`: kit boxes and cylinders only, colours from Palette (new static
  vars CLAY, WAX, MOSS from existing palette colours, so no new literals). Pillar, niche and a
  standing roof are drawn to FAR_RANGE. About 40 parts per shrine. Candles are cold wax, no glow.
- Gameplay needs nothing new: `all_loot_spots()` picks the spots up from the plan, so the
  server fills them, and `WorldSolids.landmark_solids()` gives the camera solids for free.
  This adds loot spots on the live v2 island's two shrines; that is additive (no terrain or
  save change), the same way the farmstead arrived.
- Shots: rendered with the opengl3 driver (CI's). With Vulkan on lavapipe the ruin
  MultiMeshes drew only their shadows (the farmstead too, so not this change; probably the
  visibility-range fade on lavapipe). Use `--rendering-driver opengl3` for ruin shots.
  Before/after at noon, golden hour and night: `/mnt/project-files/world/roadside-shrine/`.

Next: the woodcutter's hut (grade 1) the same way, then the village (grade 2) from the kit.
The alms box reuses the farm chest's size; a smaller "alms" loot look would read better.
