## 2026-12-02 — props-scatter-speed

"Basics 3: the prop scatter in half the time". Shipped about a fifth, not half; the rest is a follow-up.

**Measured first** (this container, min of 3, seed 1126, 3 km): `Props._scatter_kingdom` 1.36 s on v2
and 1.66 s on v3; `Flora.generate` 1.07 s and 1.62 s. Per part (v2): `Terrain.height` for the
44k tries 0.62 s, the beach ring (`near_sand`, ~9.7k calls) 0.69 s, slope reads 0.22 s, `biome_for`
0.16 s, everything else under 0.1 s. 42% of tries land in the sea. `Terrain.height` costs about
9 µs (v2) and 12 µs (v3), almost all GDScript overhead: a noise read is 0.3 µs.

**What changed, all exact (the same spots, not just "close"):**
- `WorldGen.open_sea(x, z)`: true only where `IslandGen.shape >= OPEN_SEA_SHAPE` (1.08, where the
  coast's sea fade is whole) and no pad's `pad_grid` cell is there. Past the fade `land` is
  SEA_DEPTH and lakes and rivers only lower it toward beds under the water, so the biome is
  "water", which every Props and Flora test rejects. It costs about 2 µs against 12 to 20 for a
  height plus biome. Props and Flora ask it first; the ring asks it for each ring point.
  Kingdoms and Ashgrove always answer false.
- `WorldGen.near_sand_at(x, z, h, hx, hz)`: near_sand without reading the three heights the
  scatter already read for its slope. `near_sand` now calls it.
- `_sandy` answers false for ground at or above `SAND_TOP` without asking the biome: every
  generator's shore and water are below 2.2 m (kingdom shore < 1.0, island shore < 2.2, v3's
  marsh exception is not sand). Most ring points are on land, so this was the ring's biggest cut.

**After:** Props about 1.0-1.1 s (v2) and 1.32-1.42 s (v3), Flora about 1.0 s and 1.47 s. The
machine's timings wander by 10-15% run to run, so I took mins of three and repeated.

**Held by** `tests/unit/test_world_props_speed.gd`: a frozen copy of the old kingdom scatter and
beach ring, spot for spot on a v2 island (1126, 1.5 km), a v3 island (5) and a kingdom (77);
`open_sea` never says sea where `biome_at` isn't water (12k probes on both 3 km islands);
`near_sand` and `near_sand_at` answer as the old ring. `test_world_flora_speed.gd` now uses
the frozen ring too. Checked by hand that the live 3 km islands (1126 v2 and v3) give 9000
identical spots.

**Didn't do:** a coarse height grid to reject sea or sand (not exact, a tree could move);
micro-tuning `land` (shared angle for shape and cliff, one lake wobble read). Those are small
(about 1 µs of 10) and touch the generator every world reads, so they get their own PR with
the same frozen test. The client already caches all of this on disk after the first join
(`WorldCache`), so this mostly helps the first join after the 3 December wipe and the server.

Next for world: marsh dressing (basics 3), or the follow-up above.
