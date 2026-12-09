### Beacon tower on the cliffs (generator v4)

- `IslandGen._place_beacons` runs on v4 after the windmills, with its own rng (`seed * 6271 + 41`). It looks at angles where the cliff noise is ≥ 0.55 and spots with shape 0.86 to 0.95 that pass `_site_ok` (radius 12), weighs 16 of them, and takes the highest. The pad's rot points +z inland, so the door faces the island.
- Spots nearer the edge (shape 0.9 to 0.965) mostly fail `_site_ok`'s evenness ring, because the cliff falls away inside 12 m. So the tower stands 50 to 150 m back from the drop. The land there is only about 3 to 4 m over the water, because v3 coasts are low. If it should read as a headland, raise the land under a beacon pad or relax the evenness check for this kind.
- Seed 42 has no cliff spot good enough, so it gets no tower. `count` is 1 and the minimum is 1 only when a spot exists.
- `RuinKit._beacon` builds 4 cylinder courses that narrow slightly, a soot band and broken crown stubs (far), a door and lintel, and slits. `_brazier` is a tipped iron drum with hoops and char. The plan reuses `hut`, `logpile` and `rubble`.
- Shot: `/mnt/project-files/world/beacon/`, taken from the seaward side with the fallen stone in front.
