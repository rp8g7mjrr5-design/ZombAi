## Arrows in the loot (follow-up from the short bow, #421)

- `Loot.PLACES`: arrows (2 to 5 or 2 to 4) at hunters_blind, watchtower, deserters_camp and old_battlefield.
- Adding arrows at weight 8 thinned the blind's hide share enough to fail `test_world_loot_by_place` ("far more hides than a farmstead", 34 to 26 on seed 2026), so the blind's hide weight went from 16 to 24. The blind is still mostly hides.
- `Loot.PLURAL` (just `arrow` for now) so a find reads "4 arrows", not "4 arrow". Other counted items keep their old lines on purpose, because the bot test matches some of them; widen the list one item at a time.
- Test: `test_world_arrow_loot.gd`.
