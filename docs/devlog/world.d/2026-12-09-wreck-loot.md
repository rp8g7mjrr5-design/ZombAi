### Shipwreck loot (2026-12-09)
- Added `Loot.PLACES.shipwreck`: cloth 1-3 (w12), plant_fibre 2-4 (w10), waterskin (w8), torch (w6), stone_maul (w4).
- Why now: PR 460 put `shipwreck` in `RuinLayout.KINDS`, and `test_world_small_places_loot::test_every_set_piece_kind_has_loot_of_its_own` (PR 474) then failed on main, because the two merged in parallel. This fixes main's suite.
- Next: the tithe barn (PR 437) must add `Loot.PLACES.tithe_barn` in the same PR for the same reason.
