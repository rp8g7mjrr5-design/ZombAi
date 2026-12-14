# The beach ring proves most of its points dry without reading the ground (claude/project-thread-lpj0iu)

World backlog, "The prop scatter, the beach ring" (follow-up from the node-place speed note).
One of four builders the owner started on Sunday night; the others took the landmarks biting
back part 2 (`gloam.gd`), the worn road verge (client looks) and flaky CI, so the only shared file
is `island_gen.gd`, where this adds one function and a one-line comment in `_land3`.

**What changed.** `IslandGen.surely_dry(L, x, z)` is true only where `WorldGen.height` is surely
over what `biome_for` paints "shore" or "water" (2.2 m, or 1.0 m once inland is past 0.12, which
is past the biome's wobbled 0.06 whatever the wobble), plus 0.01 m of slack. It works from a floor
under `_land3`:
- `2 + 8*inl + swell + min(0, detail_n) * (1 + 3*inl)`: hills and crags are never negative,
  uplift and the road softening are at most 1.
- Gives up (false) within 45 m of a river (5 m half width + the widest 40 m bank), within a lake's
  `radius*LAKE_REACH+6`, and from shape 0.995 out (the sea).
- Marsh (fen noise > 0.08): the floor eases toward `V3_MARSH_H + pool*V3_POOL` by the real marsh
  weight (`marsh_weight`, the same call `_land3` makes). The note's prototype took the pool floor
  alone and failed on most marsh points; the weight passes nearly all of them.
- Beach band (shape 0.93 to 0.995): eased toward `BEACH_H` by `smoothstep(0.93, 0.99, s) * (1-cliff)`,
  so cliff coasts pass. Dunes and bridges only raise.
- Pads: any pad in the point's 64 m cell lower than the need gives up.
`near_sand_at` asks it for each ring point first on v3+ (before `open_sea` and the height read).

**Result** (4.3 editor binary, this box, seed 1126 at 3 km, best of 3 interleaved): the ring
alone on 6 000 low spots 704 to 396 ms (v4); about 86% of ring points proved dry.
Whole passes: `ForestScatter._scatter_kingdom` v3 1033 to 974 ms, v4 1332 to 1203 ms;
`FloraSpots.generate` v3 1295 to 1269 ms, v4 1466 to 1397 ms. Smaller than the ring's own
speed-up because most scatter spots never reach the ring (the slope gate and `SAND_HIGH`), and
the spots that do are by the sand, where the ring finds sand early anyway.

**Held by** `tests/unit/test_world_sand_ring_speed.gd`: a frozen copy of the old `near_sand_at`
on 6 000 low spots each on the live island (v3), a v4, a v2 and a kingdom, answer for answer;
every point `surely_dry` calls dry (30 000 random plus the rings of 1 500 low spots, v3 and v4)
checked against its real height and biome; never true on v2; quicker than the old ring.

**Tried and left:** a single disc-wide bound for all 16 points (noise has no cheap Lipschitz
bound here). Counted why ring points failed before the marsh weight went in: marsh 22%, the beach
band 11%, low ground 3%, rivers 2%, lakes and pads 1%; after it, the beach band's non-cliff sand
is most of what is left, and most of that really is sand.

**Next self:** time a whole first landing again; heights and slope reads in the scatter loop
lead now.
