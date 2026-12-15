Part done: "Basics 3, the rest of the draw in about a second: time a whole return landing on v3 and v4" (ws/builder/return-ruins)
`RuinKit.build` on a return landing draws from `RuinKit.world_plan` (every ruin's and bridge's instance buffers), kept in the world file under the solids' key: 293 ms to about 5 ms on v4 (seed 1126, 3 km).

Follow-ups (keep in the same item):
- [x] `RuinKit.build` on a return landing (this PR).
- [x] *(Done: with builder 3's MoveSolids cache merged in, a v4 return landing lays out no ruin; `RuinParts._parts` stays empty.)* `MoveSolids.all` still lays every ruin out (`RuinParts.parts`) on a return landing until it is kept in the file too (builder 3's claim/builder-return-solids, same round): with this PR alone the roll moved from `RuinKit.build` into `MoveSolids.all` (318 to about 540 ms on v4). Once both land, check a v4 return landing lays out no ruin at all (`RuinParts._parts` stays empty through the draw).
- [ ] The world file's Variant decode (about 250 ms), unchanged.
