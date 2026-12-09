## Flora layout cache (2026-12-09)

- `Flora.build` on seed 5 at 1,500 m: 643 ms cold. The ranked spot list (`ranked_layout(spots())`) was most of it.
- The ranked list now rides in the world cache next to the node layout (`WorldCache` FORMAT 3, key `flora_ranked`). On a return landing `Flora.build` takes about 162 ms plus 44 ms to read the 583 KB part back.
- A first landing still rolls it, but `Flora.world_ranked()` keeps the result so later builds in the same run reuse it (480 ms cold now).
- `Chunks.instance_buffer` / `Chunks.put` write a layer's MultiMesh in one buffer assignment; NodeProps uses the same writer now, so there is one copy of the 3x4 row-major layout.
- Old FORMAT 2 cache files are just rolled again: `install` refuses a file without both parts, so nothing breaks for saved worlds.
- Next: `WorldSolids` is about 396 ms on first build and is the biggest piece left of "the island's draw in about a second".
