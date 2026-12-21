Done: part of **Basics 3, a first landing under 3 s** (ws/builder/ruin-columns): the timing and one step. The item stays open for the next biggest step.
`tools/time_first_landing.gd` now says which binary ran and follows `WorldCache.roll()` exactly (it skipped four world plans); `WorldSolids.box_columns` is about 2x quicker, same columns to the bit (`test_world_solid_columns`). A cold v4 1126 landing is about 5.2 s on the 4.3 release template, 6.1 to 6.6 s in the editor.

Follow-ups:
- [ ] **Basics 3, the scatter's camera solids** (from ws/builder/ruin-columns): `WorldSolids._build`'s scatter pass (`WorldBuilder.scatter_parts` about 44 ms plus `solid_of` about 98 ms for 9,000 trees and rocks on v4 1126, editor) is now its biggest piece; `_column`'s upright-and-round path could be written out the way `box_columns` was, every column unchanged. Small: only alongside other first-landing work.
