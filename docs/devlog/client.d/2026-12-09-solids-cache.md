Basics 3, the rest of the draw in about a second (ws/builder/solids-cache). Builder, 2026-12-09.

What: `WorldSolids.all()` (the camera's decoration solids: 17,070 on the live island,
seed 1126 at 3 km on v3) now rides in the island cache file. `WorldSolids.set_all()` files a
kept list back into its grid; `is_built()` and `reset()` for the cache and the tests.

Why its own key: the solids are worked out from the drawn meshes, so `WorldSolids` reaches 64
scripts (the drawing, ruins, bodies, build pieces...). Adding it to `ROOTS` would have undone
#326/#377's narrowing and thrown the whole island away on most updates. So the file carries
`solids_id` (hash of what `WorldSolids` reaches, `SOLIDS_ROOTS`) beside the solids; `install`
takes them only when it matches, otherwise `warm()` builds them once and writes the file back.
No `FORMAT` bump: a file from before has no solids, so it still reads and gets them added.
`bake()` now writes two lines (rolls id, solids id); a one-line baked file still reads its
rolls id, and the solids id falls back to the live hash or the build number.

Measured (headless, this box, seed 1126 3 km v3, baked ids like an exported build, second
landing): warm + solids before 538-641 ms + 446-487 ms (about 1.05 s), after 707-815 ms + 0
(about 0.73 s). About 0.32 s off each landing. The file grows by about 5.7 MB raw before zstd
(deserialise 69 ms, re-grid 39 ms).

Didn't do: packing the solids into flat PackedFloat64Arrays. It would cut the 110 ms read
further, but dictionaries round-trip exactly and the test compares them as-is. Running from
source (not exported) the live `solids_id` hash costs about 370 ms per call, so a source run
gains nothing; only shipped builds (baked) see the saving.

Next: `Flora.build` (measure first), and the part index pass (NodeParts.layout per-part node).
