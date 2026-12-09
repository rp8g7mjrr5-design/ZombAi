## Wayside smithy (v4)

- `IslandGen.SMITHY` (grade 2, radius 14, two per 3 km island), `_place_smithies` (seed*4783+131, after the drowned chapels). It is the same roadside placement as the gallows (PR 418): the site's local +x runs along the road, +z faces it, and the centre stands `SMITHY_ROAD` (10.5 m) back. It is kept only if the road passes the front and runs no nearer the centre than 9 m.
- `RuinLayout.smithy`: the forge open to the road, the smith's cottage behind on one side (the existing cottage piece, door to the road), and a logpile on the other. Loot: a chest in the cottage, a crate by the anvil, a body in front of the forge, and a sack by the woodpile.
- `RuinKit._forge`: a sooty floor, a lean-to on four posts (40% have one front post down and the roof dropped to that corner), the hearth with coals, hood and stack (the far landmark, about 5 m), bellows, an anvil on a stump with hammer and tongs, a quench trough of black water, and a wheel rim. `forge_floor` and `trough_water` are FLAT_PARTS.
- Two roadside placers now share the same 20 lines. If a third comes, fold them into one `_place_roadside(L, def, back, seed_mul)`.
