## 2026-12-09 — v4: herds across the island and on the hills (owner: "Keep them running")

**What:** on generator v4 `Wildlife.generate` appends `_add_wild_herds` after the six landing
herds: about 14 herds on a 3 km island (scaled by area), homes anywhere on good ground at least
260 m from the landing, 150 m apart, never on a ruin's pad, from their own rng (seed + 308), so
the landing herds are drawn exactly as before. `good_ground` lets v4 grazers stand up to 32 m
(`HILL_HEIGHT`, under the 38 m snow line) instead of 14 m, so the pine hills get herds. Seed 1126
v4: 64 grazers in 19 herds, 9 above 14 m; seed 7: 61 in 18, 19 high. v3 keeps "18 grazers in 5
herds" (pinned in `test_world_wild_herds`), Ashgrove its meadow herds.

**Cost:** `Wildlife.step` for 64 grazers and one player measured about 2.1 ms a tick here against
1.3 ms for v3's 18 (lavapipe container, so slow). s2c_wildlife already sends only the grazers
within VIEW_RANGE of each player, so the wire doesn't grow.

**Note:** the landing herds on v4 also use the higher limit, so a v4 landing herd may now settle
a little higher than its v3 twin would; v4 isn't live yet, so nothing moves under anyone.
