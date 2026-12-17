# 2026-12-17: chunk builds without a call a chunk (ws/builder/chunk-build-lean)

Item: "Basics 3, the draw's biggest steps on a return landing" (follow-up from #705): measure
inside `Flora.build`, `WorldBuilder._props`, `NodeProps.build` and `Motes.build` before cutting.

**Measured first** (headless, seed 1126, 3 km, v4, a file from `tools/time_return_landing.gd`,
builds repeated in one process so first-call costs are out):
- All of `Flora.build` (3,565 chunks), `_props` and `NodeProps.build` (840 chunks) is making
  MultiMesh nodes from the kept plans; no plain GDScript loop over instances is left in them.
- A micro test of 3,000 chunks: `MultiMeshInstance3D.new()` plus setting its multimesh about
  2.5 µs, the `"c%d_%d"` name 1.2, the material 0.9, `MultiMesh.new()` 0.6, the buffer 0.4.
  The same loop written out with no per-chunk GDScript calls (`centre`, `set_range`,
  `cut_for`, `_multimesh_of`, `NO_SHADOW.has`) was 24 ms against 37 for the flora's layers.
- The first build of the landing also pays one-off material and SurfaceTex work (about 20 ms,
  whichever build comes first: `_props` in the client's order). The login screen's Ashgrove
  already makes those on the real client, so not chased.
- Flora's thinned layers looked every chunk up again by a formatted name to hang its ranks
  (about 2,000 `get_node_or_null` a landing), and `apply_density` set every chunk's
  `visible_instance_count` to the -1 it already was.

**What shipped**
- `Chunks.build_planned`: the layer's cut, chunk side and shadow flag worked out once; the
  MultiMesh, name (`String.num_int64`, same text) and range meta written out in the loop.
  `Chunks.set_cut` (set_range with the cut known) and `Chunks.chunk_name(k)` added.
- `NodeProps._from_plan`: the same, and `layer_material(l)` once a layer instead of once a chunk
  (it also set the veins' `vein_energy` on every chunk).
- `BeachProps`: the cut once a layer, `chunk_name`.
- `Flora.build`: ranks by child order (`build_planned` adds a chunk a key, in key order);
  `apply_density` skips a set that changes nothing.
- Repeated builds: `Flora.build` 33 to 22 ms, `NodeProps.build` 16 to 11-12 ms. The landing
  tool's draw total, two runs each (noisy box): 223 and 184 ms before, 150 and 166 after.
- Test: `test_world_chunks` checks names, centres, cuts, range meta and shadows for a shadowed
  and an unshadowed layer, and that each flower chunk holds its own ranks.

**Mind:** `chunks.gd`, `flora.gd`, `node_props.gd` and `beach_props.gd` are in `solids_id`'s roots
(not the island's roll key), so the camera solids in a player's island file are built once more
on their next landing and written back. No island re-roll.

**Next self:** what is left of these builds is the engine making nodes (about 7 µs a chunk
headless; more on a real GPU, where each MultiMesh buffer is uploaded). Fewer chunks (bigger
flower chunks) would cut it, but that changes the draw distances' look and the file's plans: only
with a smoke shot. `Motes.build` (about 12 ms, rolling every spark from the nodes) is the next
plain-GDScript step: keep its pool in the island file like the road dressing, or roll it on a
worker thread at build and wait for it at dusk.
