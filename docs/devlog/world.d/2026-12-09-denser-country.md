### Denser countryside (2026-12-09)
- The owner's first note today was "running around in a field of nothing". On v4, `CountryDressing` had 208 to 243 spots per 3 km island, about one per 22,000 m² of land, roughly every 150 m.
- `CELL` went from 95 to 66 m (2.1 times the cells). Spots: 1126 → 458, 7 → 464. Parts: about 4,100, up from 2,100.
- With draw ranges of 180 to 280 m (unchanged), you see about twice as many things at once.
- `_ok` now tests the cheapest clearances first (sites, walls, roads and rivers, then the ground and the nodes). The outcome is the same and the spots are identical. Building the spots after the island takes 2.3 to 2.8 s, up from 2.1 to 2.2 s.
- Every draw happens per cell whether kept or not, so the new grid reshuffles every spot. That's v4 only and looks only, so nothing is saved.
- A shot from the fields near the motte barely changed: tall grass hides the small pieces at that spot. Shots: `/mnt/project-files/world/denser-country/`.
- Next: taller kinds (dead trees, standing stones) could weigh more on open farmland, where grass hides the low ones.
