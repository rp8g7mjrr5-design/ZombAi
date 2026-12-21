Done: one more step of "Basics 3, a first landing under 3 s" (the item stays open) (ws/builder/ruts-calls)
The roads' ruts and verges read each point of ground once, through IslandGen: verges about 25% quicker, same strips to the bit.

Follow-ups:
- [ ] **The verges' colour** (only alongside a change that rolls the island anyway, since it needs `palette.gd`): `RoadRuts.verge_colour` is about 55 to 75 ms of the verges on a cold v4 1126 landing (`Palette.ground_at`'s island path: biome, two cover noises, road wear, sand margin, one call each). A verge-only colour that skips the branches a verge can't reach (no snow, no shore) would halve it.
