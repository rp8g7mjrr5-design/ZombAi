# Node placement skips most of the island without reading the ground (claude/project-thread-j030az)

World backlog, "The prop scatter, the rest of the way to half". Builder thread the owner started
on Sunday night with three other builders; they took the landmarks biting back, the terrain's
ground colours (`_biome3`) and the v4 landing speed, so this stayed out of `_biome3` and `_land3`.

**Measured first** (headless 4.3 editor binary, this 4-core box, seed 1126 at 3 km, v3):
`ForestScatter._scatter_kingdom(9000)` 2.65 s. But 1.47 s of that is its first
`ResourceNodes.near`, which builds every resource node (`WorldGen._place_nodes`). The scatter loop
itself is 1.09 s: heights 0.25 s, slope reads 0.16 s, biome 0.14 s, `near_sand_at` 0.33 s
(9 430 calls, about a third run the 16-point ring and only about one in thirteen of those says
yes), the rest small. So the node pass was the bigger lever, and the server pays it at every start.

**What changed** (`WorldGen._place_nodes`' wild pass, 250 x 250 cells of 12 m on 3 km):
- The cell's rolls are drawn as before, then a roll over the highest keep chance any biome has
  (`BIOME_DENSITY`'s largest, worked out by the same sum the per-biome test uses) skips the cell
  in every biome. That is about four cells in five.
- Then `open_sea` (true only where the biome is certainly "water", which grows no nodes).
- The height read for the biome goes on to `_spot_ok(p, sp, h)` instead of being read again.
- rng draws are untouched, so every node, its rot, scale and id are the same.

**Result:** `node_spots` 1.27 s to 0.69 s (v3), 1.58 s to 0.92 s (v4). The first scatter call
2.65 s to about 2.0 s.

**Held by** `tests/unit/test_world_node_place_speed.gd`: a frozen copy of the old pass, node for
node (kind, pos, rot, scale, starter) on the live island (1126, 3 km, v3), a v2 (5), a v4 (7) and a
kingdom (77); and quicker than the old pass. `test_world_props_speed` still passes.

**Prototyped, not shipped: a cheap "can't be sand" bound for the beach ring.** For a ring point
with `inland + wobble*0.06 >= 0.06`, sand needs the ground under 1.0 m. On v3+ `_land3` is
`2 + 8*inl + swell + hills + crags + detail*soft`, with hills and crags never negative, then
only marsh, lakes, rivers and pads can lower it (bridges and dunes only raise). So with the fen
noise <= 0.08, no lake within `radius*LAKE_REACH+6`, river distance >= 45 m (5 + the widest
bank), `bound = 2 + 8*inl + swell + min(0, detail_n)*(1 + 3*inl)` and every pad in the cell's
height taken as a floor, `bound >= 1.01` proves "not sand" with about five noise reads instead
of a dozen. On 400 low spots (6 400 ring points) 2 658 passed; 3 128 failed on the fen (low
ground and fen go together), so add the marsh's own target (`V3_MARSH_H + pool*V3_POOL`, a floor
when the pool noise is >= 0) before shipping. It couples to `_land3`'s formula, so it needs a
comment there; I left it while two other builders are in `island_gen.gd` tonight. Follow-up filed.

**Next self:** the beach ring above, then time the whole first landing on v3 and v4 again.
