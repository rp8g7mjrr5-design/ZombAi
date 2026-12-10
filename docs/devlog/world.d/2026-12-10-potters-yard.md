### Potter's yard (generator v4)
- `IslandGen._place_potteries` (seed*6121+229): picks a point 8-20 m beyond the site radius off a random river segment, farmland or forest first, then any ground, `_site_ok` "river". The site's rot turns local +z toward the water, so the clay pit is always on the river side (tested).
- `RuinLayout.potters_yard`: clay pit (+z) with a spade, kiln at the back, a drying board, a kick wheel near the middle, the waster heap to one side. Bare rects over the pit, kiln and heap.
- Kit: `_clay_pit` (`clay_floor` is a flat part), `_pottery_kiln` (five RuinRound courses drawing in, far-seen), `_ware_board`, `_potters_wheel`, `_waster_heap`.
- Tried: the dovecote first, but the manor already has one (`_dovecote`), so I dropped it. The shepherd's fold and watermill exist too; check KINDS before picking a new site.
- Next: the shards are small and hide in the tall grass; if the heap reads too plain, add a few larger rims.
