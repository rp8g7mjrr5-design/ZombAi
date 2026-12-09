### Fishing village (generator v4)

- `IslandGen.FISHING_VILLAGE` (grade 2, radius 24, inland band 0 to 0.4, 1 on 3 km). `_place_fishing_villages` runs after the battlefield with its own rng (`seed * 3571 + 89`), 150 m or more from the landing, through `_site_ok(..., "shore", ...)`. Of 16 sea-shore spots (lake shores are skipped) it takes the one standing furthest back from the wet sand (outline shape 0.975 or more), and caps the pad's blend so it ends before that sand. That keeps `test_world_dunes`' waterline check, which failed on the first try (14 of 1465 points moved by 6 to 8 cm). Local +z faces the nearest wet sand.
- `RuinLayout.fishing_village`:
  - 5 or 6 dwellings in an arc across the landward side, doors toward the water. One is a cottage (whole or half roof) and the rest are fishers' huts.
  - A well in the middle, 3 racks, and 3 boats at the front.
  - Loot (7): the cottage chest (a crate if it has lost its roof), 2 hut crates, 2 sacks under the outer racks and 2 bodies by the outer boats.
- New `RuinLayout.FISHING_YARD` (21.5).
- Only existing kit pieces are used, so there's no new geometry. I tried a jetty and dropped it, because the site pad flattens the ground under it: a jetty inside the pad never reaches water.
- Shot: `/mnt/project-files/world/fishing-village/`.
