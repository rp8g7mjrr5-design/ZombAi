### Burning ground (generator v4)

- `IslandGen.BURNING` (grade 2, radius 18, inland band 0.2 to 0.85, moor, farmland or forest, 1 on 3 km). `_place_burning_grounds` runs after the fishing village with its own rng (`seed * 4219 + 107`), 220 m or more from the landing.
- `RuinLayout.burning_ground`:
  - The pyre in the middle, the lime pit 7.5 m to one side with a spade, the death cart on the other side.
  - The cleansers' tent at the back, and a fallen second tent.
  - Loot: a chest and a crate at the standing tent, a sack at the cart, and bodies by the pit and the pyre.
  - The bare ground covers the pyre and the pit.
- New RuinKit pieces:
  - `_pyre`: four crossed courses of logs, scorched brown below and char above, some burned through, logs rolled off, dark heaps on top, ash rings.
  - `_lime_pit`: a pale lime rim, the dark pit, the spoil heap, a plank across, lime sacks.
- `ash_ring`, `pit_dark` and `pit_lime` are in `FLAT_PARTS`, so they make no camera solid.
- What didn't work: the first ash ring was a clean grey octagon and read as a stone plate. It's now burned earth (BARE_EARTH toward SOOT) in two offset rings. The first lime was too white, so it's darker now.
- I also tried a jetty for the fishing village and dropped it. With the village set back from the wet sand, the beach in front runs 40 m or more at 1 to 2 m above the water on seeds 1126, 7 and 99, so a jetty would be a boardwalk across sand.
- Shot: `/mnt/project-files/world/burning-ground/`.
