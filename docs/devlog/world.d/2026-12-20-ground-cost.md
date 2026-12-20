## 2026-12-20 — ground-cost

### Basics 3: the ground's own cost
Builder run, 2026-12-20 (the 10:07 Chicago slot). Item: world follow-up "the ground's own cost"
from ws/builder/forest-flora-calls (#727). Client's Basics 3 items still need `client.gd`, which
the owner's open #667 and #700 change; gameplay's top items need `server.gd` (#667). Nothing the
owner has open touches `island_gen.gd`.

**What a player feels:** a fresh island (every player's after the 7 January wipe) is ready
sooner: the cold v4 landing here went from about 7.6-7.9 s to 6.7-7.1 s.

**Profile first (v4 1126 3 km, 40,000 random spots, editor binary):** `IslandGen.ground` was
9.3 µs a read, but its eleven noise reads together are only about 1.2 µs (0.06 to 0.13 µs each,
native). The rest is GDScript. By section: the prelude (angle, coast, bays, shape) 1.2 µs, the
raster cell 0.6, detail to hills 1.8, the marsh 1.2, the coast sums 0.6, the lakes loop 0.7,
the river 0.6, the bridges loop 1.5 (four bridges, read everywhere), the pads 1.5.

**What changed (`_land3` only):** each skip gives the very value the full sum gives, because
the skipped term's weight is exactly 0 there and lerping by 0 or adding a 0 leaves h alone:
- the ridge noise and crags only where `mount > 0` (about 63% of the land is past the heart);
- the hills noise only where `smoothstep(0.10, 0.30, inl) > 0` and `mount < 1`;
- `marsh_weight` inline (same sums, same order) and only for `0.07 < inl < 0.62`, `mount < 1`,
  so the fen noise is not read outside that band. The river sample is read once for the marsh,
  the banks and the bridges. `marsh_weight` itself is unchanged (frozen tests call it);
- the cliff noise, beach, dunes and sea only for `shape >= COAST_FROM` (0.925; the beach starts
  at 0.93, the dune ridge at 0.929, the sea at 0.995);
- the bridges loop only where the river raster says under `BRIDGE_RIVER` (100 m). The bound is
  proved in its comment (a bridge's wet start is under 6.5 m, a bridge reaches at most 60.8 m
  from it, the bilinear sample of a capped distance moves at most sqrt(2) m a metre: 92.5 m) and
  checked: on five islands no bridge spot is past 50 m;
- a pad cell with no pad returns at once, without making an empty list.

**Bit for bit:** `test_world_ground_cost` holds `IslandGen.ground` to a frozen copy of the old
one with `var_to_bytes` on v4 1126 3 km, v4 7 1.5 km, v4 42 2 km, v3 1126 and v3 5: 20,000
random spots, round every pad, and spots walked out to each skip's edge. Mutations (COAST_FROM
0.94, BRIDGE_RIVER 4, the marsh band from 0.08, the hills from 0.01) all fail it.
`test_world_ground_calls` and `test_world_land_speed` still pass. One theoretical gap: where h is
exactly -0.0 before a 0-weight lerp the old sum gave +0.0; equal as numbers, never seen.

**Timings** (this 4-core box, editor binary, noisy):
- `ground` 9.3-9.4 µs to 7.2-7.4 µs a read (random spots, a third of them at sea).
- `tools/time_first_landing.gd` GV=4, two runs each: node_spots 540 to 462 ms, BeachGen 111 to
  79 ms, Props.scatter 724/753 to 675/653 ms, FloraParts.spots 910/934 to 856/817 ms,
  CoastDress.parts 1136/1177 to 883/823 ms; the whole landing 7600/7875 to 7146/6662 ms.

**The island file rolls once:** `island_gen.gd` is in `WorldCache.sources`' key, so a player's
saved island is rolled again once after this update (as it already was by #727, whose note said
otherwise: `forest_scatter.gd`, `flora_spots.gd` and `resource_nodes.gd` are in the key too, see
`WorldCache.sources()`). The rolled data is unchanged.

**No bot behaviour:** nothing a player does changed, only how fast the same island is rolled.

**Next:** the lakes loop and the pad lookup are the biggest non-noise pieces left; both want a
per-layout bound, which means a key in the layout file (backlog note). After that the prelude
(angle, coast noise, shape) is the floor every read pays.
