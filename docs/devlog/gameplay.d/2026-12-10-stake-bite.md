## The stakes bite back (building lane, 2026-12-10)

The barricade's spike (`BuildPieces.spike`, SPIKE_DAMAGE a blow) was invisible on the client: a blow on a barricade sounded the same as a blow on a wall. Now `BuiltPieces.sync` plays `Sfx.thwack` (the dull smack of a blow landing) a little above the stakes whenever a barricade's hit points drop, on top of the board thud and the splinters. Only walkers beat on pieces and every walker blow on a barricade spikes the walker, so the hp drop is enough: no wire change.

- Counted in `bites` for the test (test_gameplay_build_barricade::test_you_hear_the_stakes_bite_back).
- Tried reading BuildPieces.restore's pieces with `float(p.hp)` in the test: a fresh piece has no hp key (whole). Set it outright, as the bash test does.

Next: closes the "hit spark on the stakes" follow-up with a sound instead of a spark (section 10: the chips already fly; a spark would be one effect too many).
