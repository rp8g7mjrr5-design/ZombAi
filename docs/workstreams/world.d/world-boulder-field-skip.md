Done: **Basics 3, the boulders' field skip** (follow-up from #674) (ws/builder/boulder-field-skip)
`IslandGen.surely_field`, a ceiling over `_land3` away from the heart, lets the boulders skip about 46% of their land tries unread and the forest about 2,000 more; same spots, about 40 ms off a first landing.

Follow-ups:
- [ ] **Basics 3, the boulders' accepted tries** (measured on ws/builder/boulder-field-skip): of the boulders' ~150 ms on the live island, about 95 ms is the 900 tries that are kept (the slope's two heights about 24 ms, `near_sand_at` about 20 ms, the first height and biome most of the rest). Only worth it alongside other first-landing work, since it rolls the island file too. *Fun: you're swinging an axe the moment you land.*
