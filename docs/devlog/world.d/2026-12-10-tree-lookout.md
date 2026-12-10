### Tree lookout (generator v4)
- `IslandGen._place_tree_lookouts` (seed*6263+269): forest first, then forest or pine hills, kept off the roads. It's the sawpit placer again.
- `RuinLayout.tree_lookout`: `lookout_tree` at the origin (platform `height` 4.2 to 4.6 m), a crate at the ladder's foot, the lookout's body on the far side, a fire ring and a bedroll a few metres off with a sack.
- Kit `_lookout_tree`: a lopped dead trunk 2.2 to 3 m above the deck and seen far off, with a root flare and 2 or 3 branch stubs. The deck has five rows of planks, and the ladder-side row is split to leave a hatch. There are four diagonal braces, rails and posts on two sides, rungs up the +z side and a rope.
- The first rung count stopped 0.65 m short of the deck (caught by the test). Now the top rung sits just under the deck.
- Next: loot spots are on the ground only. A crate on the platform would make the climb pay off, but loot positions are terrain-height `Vector3`s, so it needs a height offset in `RuinLayout.loot_spots`.
