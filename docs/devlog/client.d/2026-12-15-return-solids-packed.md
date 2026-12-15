Client backlog, "Basics 3, the rest of a return landing", its first half: the file's Variant
decode. Builder 3 of a four-builder round the owner started on 2026-12-15 and let run past the
week's PR cap. Worked on the session's own branch (`claude/project-thread-k6yxdg`), which can't
push `claim/` branches, so no claim was taken; the other three builders took other items.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, file already written):
`read_data` about 300 ms, of it reading 9 ms, zstd 51 ms and `bytes_to_var` about 266 ms; then
`install` about 55 ms. Per piece, best of three: `solids` 65 ms, `node_layout` 59, `coast` 17,
`move_solids` 15, `flora_ranked` 12, the rest under 10 each. `node_chunks` looked like 80 ms
on a single pass, but it is all packed arrays: 3 ms best of three, the first pass paid the
allocator. Of `install`, 37 ms was `WorldSolids.set_all` filing 25,094 solids in the grid.

**Careful timing note:** running from source, `install()` calls `solids_id()`, which hashes the
sources again when no `client/world_rolls_id.txt` is baked (about 0.3 s). A release never pays
it. To time what a player waits for, bake it first (`WorldCache.bake()` from a throwaway
script), time, then delete the file. Don't commit it.

**What changed:** `WorldSolids.packed()` gives the solids as flat arrays (positions, reaches,
each solid's columns as five floats in one `PackedFloat64Array`, kind and source as indices into
name lists) plus the near() grid as cell keys, starts and ids. `set_packed()` checks every array
and length, then takes it: `_all` is sized with nulls and a solid is made a Dictionary only when
near() finds it or all() is called. near() reads positions and reaches from packed arrays, so
it never makes a solid it doesn't return. The grid now holds indices into `_all`, not the
Dictionaries. `WorldBuilder.build` calls the new `ensure()` instead of `all()`, which would have
made all 25,000 on the landing. The file keeps the key `solids`, now a Dictionary; a file with
the older Array is still taken (`WorldCache.solids_old`) and written back packed once. The
solids' hash changes with this PR anyway, so most players' files just build the solids once.

**Result**, baked id, best of three: `read_data` 297 ms to 212 ms, `install` 57 ms to 32 ms, so
a return landing about 110 ms quicker. `bytes_to_var` of the solids: 65 ms to 2 ms (4.5 MB
packed against 7.9 MB). Nothing on screen changes.

**Tried and dropped:** nothing big. A generic "pack any Array of Dictionaries" at the file level
would decode quickly but then rebuild every Dictionary in GDScript on load, which costs about
what the decode did. The win only comes when the reader keeps the packed arrays.

**Held by** `test_world_packed_solids.gd` (3 tests: the round trip through bytes gives the very
solids and near() the same ones in the same order; ensure() and near() make only what is asked;
12 kinds of broken list are never taken) and a new `test_client_world_cache` test (a file with
the older Array is read and written back packed once).

**Next self:** the follow-up in the client backlog note: `node_layout` (slots and layers),
`coast`, `move_solids` and `flora_ranked` the same way, then `MoveSolids.all`'s 75 ms.
