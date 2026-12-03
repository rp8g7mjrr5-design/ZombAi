## 2026-12-03 — marsh-dressing

"Basics 3: marsh dressing". v3 islands go live at today's wipe, and their marshes were only
dark sedge colour and grass: from a distance a marsh read as a darker meadow.

**What shipped:** two new `Flora` kinds, v3 only (`WorldGen.gen_version() >= ISLAND_HILLS`):
- `reeds`: a clump of 11 to 15 thin three-sided spikes (8 triangles each) leaning out from one
  root, olive (`Palette.REED`) with some last-year straw (`REED_DRY`), and on most clumps a dark
  seed head or two (`REED_HEAD`). Roots from 0.45 m under the water to 0.9 m above it, slope
  under 0.8, where `WorldGen.marsh_at >= 0.35` (the biome's own threshold).
- `lilies`: a bed of 4 to 8 flat round pads floating at the water line (pos.y is the water,
  not the pool bed), each a few mm higher than the last so they never z-fight, and on about a
  third of beds one off-white lily. Pools 0.45 to 1.7 m deep inside the marsh.
- Seed 1126 (3 km): about 1,440 reed clumps and 95 lily beds. The pools are rarer than I
  expected (about 0.1% of the island), so lilies are few; a follow-up widens them to marshy lake
  edges if they look bare.

**How it finds the marsh:** random tries over the whole island hit marsh about 1 time in 100
(7 µs a look). Instead `_place_marsh` walks a 20 m grid, one `marsh_at` at each cell's middle,
and tries 6 spots only in cells at least 0.2 marshy: 0.22 s on seed 1126 in this container,
where `Props` took 3.5 s on the same run. `WorldCache` stores flora, so a returning join pays
nothing. `IslandGen.marsh_at` / `WorldGen.marsh_at` are new: the same weight `_land3` and
`_biome3` use, but it also answers under the water (where the biome only says "water"), and it
is 0 on v2, kingdoms and Ashgrove. Its first look is the fen noise, so most of an island costs
one noise read.

**Never shifts anything:** the marsh is appended after the palms, so every older spot (and
v2's whole flora, the live island until its wipe) is untouched; `test_world_kingdom_dressing`'s
Ashgrove hash still holds.

**Not solid:** `Flora.is_solid(kind)` (false for flowers, reeds, lilies). `WorldSolids` and
`test_world_deco_solids` use it, so neither the camera nor anything else bumps on a reed.

**Render budget:** reed blades and heads 64 m chunks; blades drawn to 160 m with shadows, heads
and pads to 120 m, lilies to 90 m, none of those three shadowed. A marsh in view is a few
thousand blades at 8 triangles. Not thinned on Low yet (only flowers are, through `ranked_layout`):
if the marsh shows in the Low budget, add reeds to `THINNED` the way flowers are.

**Shots:** noon, golden and night, before and after, of a marsh pool on 1126 v3 at (275, 1028),
rendered with a scratch copy of `tests/client_smoke/biome_shots.gd` under xvfb/opengl3, in the
project files under `world/marsh-dressing/`. A first pass with 9 blades of 6 cm read as a few
stray cattails, so the clumps got 13 blades of 9 cm.

**Asked gameplay** (`docs/workstreams/gameplay.d/from-world-marsh-wade.md`) for the slower wade.

Next for world: the prop scatter speed follow-up, or camera solids for placed workbenches.
