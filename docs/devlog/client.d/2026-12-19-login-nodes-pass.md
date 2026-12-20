# Basics 3: the login's pass over every resource node (2026-12-19, ws/builder/login-nodes-pass)

**Item:** "the login's `set_dark` pass" (follow-up from #713). The client's `_on_nodes_depleted`
calls `NodeProps.set_depleted` for every node at login, live ones too.

**Call: no edit to `client.gd`.** Both of the owner's open PRs (#700, #667) change `client.gd`,
#700 a few lines from `_on_nodes_depleted`, so the fix lives in `game/procgen/` instead:
- `NodeProps.set_depleted`: the same state again is a no-op (still answers true). `build()`
  starts every node live with an empty "depleted" record, and every change of look goes through
  this function, so the record *is* the look. Live nodes at login now skip the part rewrites,
  `NodeFx.refresh` and `Motes.set_dark`. A node shaking or lit when told its own state again is
  left alone (before, the rewrite cut its shake short).
- `NodeLayoutPack.has` / `slot` on a packed layout (the island file's, every return landing):
  `ids.has(id)` / `ids.find(id)` were linear searches through ~4,000 ids, about 2.9 ms for the
  pass on their own. Node ids are their rows, so `_row` tries `ids[id] == id` first and only
  searches for anything else. `has` on a plain layout no longer makes a `{}` per ask.

**Measured** (headless, dummy renderer, seed 1126 v4 3 km, 4,093 nodes, all live, best of 3):
old pass about 250 ms (plain or packed layout), new about 3.6 ms. #713's "5.8 ms" was measured
differently (not repeated here); on the dummy renderer each old call's MultiMesh writes dominate.
What is left (~0.9 µs a node) is GDScript call overhead: two `get_meta`s and `has`.

**Tests:** `test_client_login_nodes_pass.gd` (the no-op leaves a marked part alone, a real
change still rewrites it, an earlier session's felled ash regrows while the pine stays a stump,
and the live pass is quicker than the old work, via `check_quicker`).

**Next self:** to drop the last ~3.6 ms, let `_on_nodes_depleted` call a batch
`NodeProps.set_all_depleted(root, dead)` that walks only `dead` and the old record (needs
`client.gd`: wait until the owner's #700 has landed).
