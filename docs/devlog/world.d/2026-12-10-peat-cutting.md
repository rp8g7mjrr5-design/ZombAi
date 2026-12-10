## Peat cutting (generator v4)

- New grade 1 site `peat_cutting` (`IslandGen._place_peat_cuttings`, `RuinLayout.peat_cutting`, `RuinKit._peat_bank` and `_turf_stack`). About 1.5 per 3 km island: moor first, then marsh or pine hills, `PEAT_SPACING` 0.6. v3 is unchanged (tested).
- The bank is `PEAT_BANK` (13 m) of two-metre spits of uneven height: a heather-topped turf block, a dark face toward +z, the wet floor in front (a `bare` rect, so no grass grows through it) with a few loose turves. Reuses the spade and tent pieces.
- Ricks started at 2 to 3 courses and read as low rubble in the shots; now 4 to 5 courses (3x3, 3x3, 2x2, 2x2, 1), about 0.8 m tall.
- Next: the bank is box spits; a sloped back to the turf would read more like cut ground than a wall.
