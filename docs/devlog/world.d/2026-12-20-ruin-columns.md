## 2026-12-20 — ruin-columns

### Basics 3: time the landing again, then the ruins' camera columns
Builder run, 2026-12-20 (the 21:07 Chicago slot). Item: world's top, "Basics 3, a first
landing under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667
and #700 change; nothing the owner has open touches `world_solids.gd` or the timer.

**What a player feels:** honestly little: a fresh island lands about 60 ms sooner. The useful
part of this run is the measurement: the timer now quotes what players wait.

**The timer (`tools/time_first_landing.gd`):**
- Its first line says which binary ran (`OS.has_feature("editor")` / `"template_release"`), and
  its header says how to run the release template on a project folder, as the integrator asked
  (from #719).
- It now follows `WorldCache.roll()` step for step. It had skipped `RoadDressing.world_plan`,
  `RuinKit.world_plan`, `BeachProps.world_plan` and `TerrainStream.world_plan`, so their cost
  showed up hidden inside `WorldSolids.all` (RuinKit's parts, 200 ms) and the draw's
  `TerrainStream.make`. Totals are the same work, now in the right lines.
- Getting the template without the 1 GB tpz: the tpz is a zip, so a 40-line Python reader with
  HTTP range requests pulls just `templates/linux_release.x86_64` (66 MB) in a minute.

**Where a cold v4 1126 3 km landing stands** (4-core box, both noisy, a first run after a fresh
import is about 30% slower and was thrown away):
- Release template: roll about 4.85 s, landing about 5.2 s.
- Editor binary: roll about 5.5 to 6.0 s, landing 6.1 to 6.6 s.
- The biggest steps left (editor): FloraParts.spots about 0.7 s, CoastDress.parts 0.55 to 0.58,
  layout 0.56, node_spots 0.47 to 0.53, Props.scatter 0.44 to 0.50, WorldSolids.all 0.42,
  NodeParts.world_layout 0.37 to 0.40, RoadRuts.world_plan 0.38, FieldWalls.world_plan 0.32,
  MoveSolids.ensure 0.31, RuinKit.world_plan 0.24. No single step is over 15% of the whole any
  more: 3 s needs many small cuts or moving whole steps onto threads/behind the login screen.

**What changed (`WorldSolids.box_columns`):** inside `WorldSolids.all`, with RuinKit's parts
paid for by its own plan, the ruins' and beaches' `part_solid` was the biggest piece: about
15,000 parts cut into about 49,500 columns, 137 ms in the old loop (editor). The eight-corner
loop is written out: corner c is `lo` plus its set edges in the old order (a term times 0.0
adds nothing, so `((lo + dx) + dy) + dz` is what the loop summed), the cell steps and the half
diagonal are hoisted out of the inner loop, the list is sized once. 72 ms now. Release template:
`WorldSolids.all` about 400 to 340 ms.

**Bit for bit:** `test_world_solid_columns` holds `box_columns` to a frozen copy of the old one
with `var_to_bytes` on every landmark part of v4 1126 3 km and v3 5 2 km and on 3,000 random
boxes (upright, tipped, flat, identity). Mutation: `p6 := p4 + dy` (the same corner, summed in
another order) fails both, so the test sees float order, not just geometry. One theoretical gap:
where a sum was exactly -0.0 the old `+ 0.0` made it +0.0; never seen in the comparisons.

**The island file:** `world_solids.gd` is under `SOLIDS_ROOTS`, so a saved island's solids are
built again once after this update (WorldCache.warm's `solids_old` path, about 0.4 s); the
solids come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same solids are made.

**Next:** see the timing list above. The cheapest lever left inside `WorldSolids` is the
scatter's `solid_of`/`_column` (backlog note). Bigger: `CoastDress.parts` and `FloraParts.spots`.
