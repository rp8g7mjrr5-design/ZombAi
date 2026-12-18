# 2026-12-18: the ember sparks rolled at dusk, not on landing (ws/builder/motes-at-dusk)

Item: client follow-up from #710, "`Motes.build`'s pool (about 12 ms every landing)": keep it in
the island's file, or roll it on a worker thread and take it when the motes first show.

**Measured first** (headless, seed 1126, 3 km, v4, from the file, repeated in one process):
`Motes.anchors()` 4.7 ms (a pass over 4,093 nodes for 1,195 ashes), `pool()` 5.5 ms (11,000
sparks), `buffer()` 2.1 ms; `build()` 11 to 17 ms in all. The login's `set_dark` for every node
(client `_on_nodes_depleted` calls `NodeProps.set_depleted` on all of them) 3.8 ms.

**Picked: roll at the first dusk** rather than in the island's file or on a thread.
- The file would add 11,000 x 16 floats (about 700 KB) to every island file for something a
  daytime player never sees, and changes the file's format.
- A worker thread: on Godot 4.3 GDScript calls contend across threads (world devlog,
  "threads don't pay on Godot 4.3"), and a task the node never waited for (a player who logs
  off within the roll) is a leak to look after. Not worth it for 12 ms.
- Lazy is simple and the sparks are hidden by day anyway (`apply()` hides them below 0.01).

**What shipped**
- `Motes.build()` makes the empty node (material, mesh, meta). With no anchor list it keeps a
  reference to `ResourceNodes.all()` (no copy) so `set_dark` can tell an ash from a pine by id
  before the roll; with a test's own anchors it keeps their ids map as before.
- `Motes.fill(mmi)` rolls the pool once and draws every plume put out before it as size 0
  (`Motes.drawn()`, pure, tested); `customs` stays the live look for regrowth. `apply()` calls it
  when the motes turn on, so a night landing still rolls in `WorldBuilder.build` (via
  `dn.apply`), the same cost as before.
- `set_dark` before the roll only records the state.
- First try asked `ResourceNodes.get_by_id` per call: the login pass went 3.8 to 10.7 ms
  (`all()` compares `WorldGen.config()` every call). Keeping the list on the node: 5.8 ms.
- Daytime landing, sparks: build plus login pass about 15.6 ms before, 5.9 ms after. The first
  dusk pays about 12 ms once.
- Tests: `test_client_motes_at_dusk` (built empty, a day repaint rolls nothing, dusk rolls the
  same pool once, plumes put out by day come up dark, `drawn()` touches only those slots, a
  test's own anchors work before the roll). Three older tests read the pool after the first
  `apply`/`fill` now.

**Next self:** the first dusk's one-off 12 ms frame could be sliced over the evening if a trace
on a real client shows it; and the login pass could skip nodes whose state didn't change (in
`client.gd`, which the owner's open PRs #667 and #700 touch, so not here).
