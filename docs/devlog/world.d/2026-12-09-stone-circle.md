## Stone circle (v4)

- `IslandGen.CIRCLE` (grade 1, radius 13, band 0.3-0.9, moor, farmland or pine_hills, count 1) and `_place_stone_circles` (seed*5303+157), placed just before the finds. Of `CIRCLE_LOOK` (10) good spots it takes the highest, and keeps at least r+6 m off the road raster.
- `RuinLayout.stone_circle`: one `stone_ring` piece holding 11-14 stones (two portal stones on +z, about a quarter of the rest fallen) and an `altar_stone`. Loot: a body behind the altar, a crate in the lee of a fallen stone, a sack by the entrance.
- `RuinKit._stone_ring` draws each standing stone as a body, a narrower top and a lichen skirt; the first two are far. A fallen stone is one slab lying radially, half sunk. `_altar_stone` is a slab on two feet.
- The lichen skirt reads a touch blocky close up. If it bothers, try a thinner, darker band.
- Test: `test_world_stone_circle.gd`. Shot: the landmark_shots `stone_circle` view.
