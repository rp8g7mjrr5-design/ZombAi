## 2026-12-08 — strongholds: abbey, fort, castle (owner thread: "keep going")

**What:** set pieces and loot for the last three bare kinds on the live island. New RuinKit
pieces: `curtain` (a wall round any polygon, cut into ~2.4 m lengths that each sit on their
own ground and sink 0.6 m so slopes don't show daylight under them; battlements, a gate gap,
breaches with spilled stones), `cloister` (a ring of columns with arcades and sills, some
fallen into drums) and `graves` (headstones on mounds, some flat, some opened from below).
`watchtower` takes `size`, `wall` and `ladder` now, so the same piece draws corner towers,
gate towers and the castle's 11-12 m keep.
- `walled_abbey` (grade 3, 8 spots): dressed-stone precinct wall, church (the chapel piece at
  8 x 16 m, tower 15-17 m), cloister and well, dormitory, graveyard, a cart in the gate yard.
- `garrison_fort` (grade 3, 9 spots): square curtain with battlements, 4 corner towers and 2 at
  the gate, two barracks, the armoury, a well and a barricade inside the gate.
- `fallen_castle` (grade 4, 14 spots): 6-8 sided curtain about 32 m out, a tower at every
  corner, a gatehouse, the keep (16-18 m, far-drawn), great hall, chapel, stables, well,
  barricade and a 7-10 m breach.
On seed 1126 v3 bare sites go 3 → 0 and loot spots 148 → 179 (v2: 188).

**Budget:** the castle is 880-990 parts (650-750 far-drawn), the fort 500-550, the abbey ~330;
the unit test caps them at 1,400. They are MultiMesh instances, one draw per layer.

**Tried and dropped:** the fort's breach soldier first lay 4 m inside the breach, which put him
on top of the armoury's or barracks' loot when the breach fell behind a building; he now lies
just outside the wall. The barricade's two bodies moved back half a metre from its crate.

**Live island:** additive only; these kinds had no loot keys before, the land is untouched.
Players don't collide with ruin walls (camera solids only), so walls never trap anyone.
