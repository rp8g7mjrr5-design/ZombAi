### 2026-12-09: windmill sails turn (client only)

`RuinKit._windmill` tags each sail part (`mill_stock`, `mill_rail`, `mill_bar`) with
`spin: {pivot, axis, seed}`: the windshaft's hub in world space and its level axis. `layout()`
skips them; `spin_layout()` groups them by pivot with transforms relative to it, and
`build_ruin` hangs them on a `MillSails` node (new `game/procgen/mill_sails.gd`) placed at the
hub. `MillSails` turns one basis a frame: a drift of 0.16 rad/s (about 40 s a turn) scaled by two
slow sines, floored at 12% so it never quite stops; each mill has its own phase from its seed.
`WorldSolids.landmark_solids` leaves spinning parts out: a still camera solid where a sail once
was would lie. Server and generator untouched; parts() still lists every part, so the windmill
tests and budgets are unchanged. Test: `test_world_mill_sails.gd`.

Not tried: per-vertex shader rotation (cheaper, but the sails are MultiMesh instances of the
shared box mesh, so a node is simpler and costs one transform per mill).
