Done: one more step of "Basics 3, a first landing under 3 s" (the item stays open) (ws/builder/country-spots-calls)
`CountrySpots.make` (v4's country dressing spots, also the server's feeding grounds) in about a third of the time, every spot the same to the bit.

Follow-ups:
- [ ] **The other per-look loops over every ruin site** (only if they show on a landing): `ResourceNodes` (lines near 367, 393, 517), `BeachGen` (near 259) and `RoadDressing.world_plan` each loop over all of `WorldGen.ruin_sites()`; the cell lists in `CountrySpots._near_lists` are the pattern if one of them leads.
