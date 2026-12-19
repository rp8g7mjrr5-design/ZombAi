# The node layout's check without the sort (ws/builder/layout-check)

Builder run, 2026-12-19 (07:07 Chicago). Item: client backlog, Basics 3, "`NodeLayoutPack.packed_ok`'s
index check" (follow-up from #705). Picked over the two other Basics 3 client items because those
need `client.gd`, which both of the owner's open PRs (#700, #667) change.

**What a player feels:** a return landing on a 3 km island is about 4 ms shorter. Small; it is one
of the measured `install` steps left (client note 2026-12-17).

**Measured** (seed 1126, 3 km, v4, 79,321 parts, a packed layout through `var_to_bytes` and back,
editor binary, five runs): `packed_ok` 4.8 to 5.0 ms on `main`, 0.76 to 0.81 ms now. What is left
is the 18 `PackedByteArray.count()` passes, one per layer.

**What changed:**
- `packed_ok` drops the sort of a copy of `part_index` for its smallest and biggest. It still checks
  every type and length, `starts` running forwards, and each layer's share of `part_layer` against
  its part count (so a layer number past `names` is still refused).
- `_make` (the one place a slot is built, on the first ask or in `unpack`) checks each part's index
  against its own layer's part count, which is stricter than before (the old check only bounded
  indices by the biggest layer, so a hand-broken index could sit past a small layer's end). A part
  that fails is left out of its slot with a `push_warning`, so nothing reads or draws past a
  layer's end; the rest of the node is kept.
- `NodeProps.chunk_plan` (only runs when the file's plan didn't fit) puts a part that no slot names
  in the chunk of its own position instead of failing on a null node position. It can only happen
  with a broken file.

**Why lazy and not refused:** a refused layout means rolling the parts again (about 0.4 s), and the
broken index the sort caught can only come from a hand-edited file: the zstd frame and its size
check stop a cut or garbled one first (client note 2026-12-16). Losing one part of one node in that
case beats paying 4 ms on every landing to catch it.

**Not tried:** a check that is both full and cheap. `Array(idx).min()/max()` (3.2 ms) and a GDScript
loop (2.5 ms) were measured on 2026-12-17 and don't beat the sort by enough; no packed array has a
native min/max.

**Note:** `node_layout_pack.gd` and `node_props.gd` are reached by `SOLIDS_ROOTS`, so a returning
player's client builds its drawing plans (solids, chunks, flora, scatter) once more after this update
and writes them back, as with any drawing change. The island itself (ROOTS) is not rolled again.

**Tests:** `test_world_node_layout_pack`: the two out-of-range breaks moved out of "never taken"
into a new test (index -1, 1 << 30 and exactly the layer's count: the file is taken, that part is
left out of its slot, the stump and the next node are whole, every part handed out is in range, and
the chunk plan from it is whole), plus a loose timing check (under 5 ms on the test island).
Full unit suite locally. No bot test: no server or protocol change.
