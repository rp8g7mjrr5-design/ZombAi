Part done: "Basics 3, the rest of the draw in about a second: time a whole return landing on v3 and v4" (claude/project-thread-ux6zc0)
Timed a whole return landing (`tools/time_return_landing.gd`) and cut its biggest piece: the world file is one zstd frame now, read in about 250 ms instead of 460 (v3) and 280 instead of 500 (v4); old files still load and are rewritten once.

Follow-ups (keep in the same item):
- [ ] `MoveSolids.all` on a return landing (385 ms on v4, 190 ms on v3): keep its result in the world file under the solids' key, or build it from the cached `WorldSolids`.
- [ ] `RuinKit.build` on a return landing (295 ms on v4, 43 ms right after a roll in the same process): find the ruin cache the roll fills and the file doesn't, and keep it.
- [ ] The world file's Variant decode (about 250 ms): `node_layout`, `flora_ranked`, `node_chunks` and `solids` as packed arrays instead of Arrays of Dictionaries.
