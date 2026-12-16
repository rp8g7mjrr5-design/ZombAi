Client backlog, "Basics 3, the rest of a return landing", the next piece of the file's Variant
decode: the resource nodes' layout (`node_layout`). Builder 2 of a four-builder round the owner
started on 2026-12-15 (evening, Chicago) and let run past the week's PR cap. Worked on the
session's own branch (`claude/project-thread-p276j6`), which can't push `claim/` branches, so
no claim was taken; the round's other builders took other items.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, baked id, file already written;
this box is about twice as slow as the one in the packed-solids note, so compare ratios):
per piece, `bytes_to_var` of `node_layout` 129 ms (its `slots` 88, its `layers` 41), `coast` 35,
`move_solids` 31, `flora_ranked` 19, `props` 18, the rest under 11 each.

**What changed:** a new `NodeLayoutPack` (game/procgen/node_layout_pack.gd). `pack()` turns
`{layers, slots}` into flat arrays: per layer a `PackedFloat32Array` of 12 floats a part and a
`PackedColorArray`; per slot the id, kind (index into a names list), pos, scale (as a float64,
so it is exact), tier; every slot's live then depleted parts as `part_layer` (bytes) and
`part_index`, with `starts` (2n + 1). The packed shape has no `layers` or `slots` keys on
purpose, so old code reading `lay.slots` fails loudly instead of reading wrong. Readers go
through `NodeLayoutPack.has/slot/xform/color/part_count/ids/layer_names`, which take either
shape; `slot()` makes a slot Dictionary on the first ask and keeps it in `_made` (never written:
`pack()` of a packed layout drops it). `NodeProps` (plan_fits, set_depleted, _show; chunk_plan
unpacks first, it only runs when the file's plan didn't fit) and `NodeFx` read through it.
`WorldCache.snapshot()` writes it packed; `install()` takes a packed one only if `packed_ok()`,
and still takes the old `{layers, slots}` (`layout_old`, written back packed once, like
`solids_old`). A broken packed one is not taken: `world_layout()` lays the parts out again.

`NodeParts` is untouched on purpose: it is one of `WorldCache.ROOTS`, so changing it would have
thrown away every player's island file (a whole roll, seconds). `NodeLayoutPack` is reached
only through `NodeProps`, so only the solids key changes: the drawing data is built once more.

**Result**, baked id, best of three: `read_data` 269 ms to 200 ms; `install` 41 ms to 48 ms
(`packed_ok` is about 6 ms, sorts of copies in C++, not GDScript loops); so about 60 ms off a
return landing. `bytes_to_var` of `node_layout` 129 ms to 7 ms (9.9 MB to 5.7 MB).
`NodeProps.build` the same (about 73 ms).

**Tried:** checking every part's index against its own layer in a GDScript loop cost about
15 ms (about 80,000 parts), eating a quarter of the win. `packed_ok` now checks each layer's
part count with `PackedByteArray.count` and the indices against the biggest layer with one
sort, so an index can still be past a small layer's end in a hand-broken file (the zstd frame
and its size check make that close to impossible from a real disk).

**Held by** `test_world_node_layout_pack.gd` (5 tests: the round trip through bytes, both
shapes read the same, slots made only when asked and never written, the draw from a packed
layout (fell, regrow, hit, light), 12 kinds of broken layout never taken) and a new
`test_client_world_cache` test (an older file is read and written back packed once; a broken
packed layout is laid out again).

**Next self:** `coast` (19,778 {layer, xform, color}), `move_solids` and `flora_ranked` the same
way, in that order, then `MoveSolids.all`'s 75 ms (about 95 ms on this box).
