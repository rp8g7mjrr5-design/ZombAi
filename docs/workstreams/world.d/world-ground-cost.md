Done: **Basics 3, the ground's own cost** (follow-up from ws/builder/forest-flora-calls) (ws/builder/ground-cost)
`_land3` skips five terms where their weight is surely 0 (crags' ridge, hills, the marsh, the coast sums, the bridges) and empty pad cells; about 20% off a height read, same ground to the bit (`test_world_ground_cost`).

Follow-ups:
- [ ] **Basics 3, the lakes and the pads in the ground** (from ws/builder/ground-cost): after the skips, `_land3` on v4 1126 is about 7.2 µs a read, and the lakes loop (about 0.7 µs for two lakes, dictionary reads each) and the pad lookup (about 1.2 µs, a `Vector2i` and a dictionary read) are its biggest pieces left that are not noise. A per-layout bound (the lakes' reach as one disc test, or the pads' cells as a packed bitmap) could skip both on most of an island, but it needs a key in the layout, which rides in the island file: only alongside other first-landing work. *Fun: the island under you is ready sooner.*
