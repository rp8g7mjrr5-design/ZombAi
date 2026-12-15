# The world file is one zstd frame (claude/project-thread-ux6zc0)

Client backlog, "Basics 3, the rest of the draw in about a second: time a whole return landing on
v3 and v4". Builder 2 of a four-builder round the owner started on Monday evening; no
`claim/builder` (it would have stopped the other three). I told the others I had this item and
stayed out of the world area's landing rolls (FloraParts, Props.scatter, node_spots, BeachProps)
and `island_gen.gd`.

**Timed first** (4.3 editor binary, headless, this 4-core box, seed 1126 at 3 km, the second run
of `tools/time_return_landing.gd`, new: the first run rolls and writes the file, the second is the
return landing). Running from source, `warm()` also hashes the rolling scripts (`key`,
`solids_id`, about 0.5 s); a release reads that baked, so it is left out below.

| step | v3 ms | v4 ms |
|---|---|---|
| **reading the world file** (`open_compressed` + `get_var`) | **457** | **500** |
| installing it (`install`: solids, chunk plans, `ResourceNodes.all`) | about 70 | about 70 |
| `TerrainStream.make` | 160 | 170 |
| `RuinKit.build` | 105 | **295** |
| `MoveSolids.all` | 190 | **385** |
| the rest of the draw (props, flora, nodes, beach props, motes...) | 220 | 260 |

**Where the file's time went:** of v3's 457 ms, 250 to 280 ms was Godot's compressed FileAccess
decompressing 40 MB of snapshot in 4 KB blocks, each its own zstd call; decoding the Variants
(`bytes_to_var`) is the other 200 to 300 ms. The same bytes as one zstd frame decompress in about
50 ms, and the file is smaller (12.1 MB against 13.6 MB). Fast LZ was quicker still by 6 ms but a
third bigger; deflate 3x slower. Kept zstd.

**What changed:** `WorldCache.write_data` writes `ZWC1`, the plain size (64 bit) and one zstd frame
of `var_to_bytes(snapshot)`. `read_data` reads that, or, when the first four bytes aren't `ZWC1`,
the older Godot compressed file the way it always did (`read_old`), and `warm()` then writes the
file back in the new shape once. The key is unchanged (`world_cache.gd` isn't in the rolls' reach),
so **no player's island is rolled again**: their old file reads at the old speed once, then the new.
A plain size over 1 GB, a frame that decompresses short, or garbage gives null, and the island is
rolled as before. `bytes_to_var`, never the `_with_objects` form: plain data only, as before.

**Result:** the file read 457 to about 250 ms (v3) and 500 to about 280 ms (v4), same data key for
key, A/B in one process with the results kept (freeing 40 MB of Variants is another 160 ms either
way, and lands after the cover lifts). A return landing in a release build: about 1.2 s to 1.0 s
on v3, 1.6 s to 1.4 s on v4.

**Held by** three new tests in `test_client_world_cache.gd`: a new file is one frame and reads
back exactly, and quicker than the same snapshot in the old wrapping (and no bigger); a file in the
old wrapping keeps the island (`file`, not rolled), every piece taken, and is rewritten in the new
shape so the next read is the quick one; a cut-short frame or an absurd size is never taken for a
world. The four tests that edit the file by hand (`world_cache`, `flora_chunks`, `wall_chunks`,
`country_chunks`) go through `read_data`/`write_data` now.

**Next self (v4 first):** `MoveSolids.all` (385 ms on v4, 190 ms on v3) and `RuinKit.build` on a
return (295 ms on v4, but 43 ms when the same process had just rolled the island: some ruin cache
the roll fills is not in the file) are the biggest left. Then the Variant decode itself (about
250 ms): `node_layout` (118 ms), `flora_ranked` (79 ms), `node_chunks` (71 ms) and `solids` (64 ms)
are Arrays of Dictionaries; packed arrays would decode in a blink, but that changes what `install`
hands every cache.

**Tests:** unit tests locally, 2,384 of 2,385; the one miss was `test_world_coast_speed`'s
"quicker than the old walk" (1,960 ms against 1,846) while the whole suite loaded the box, a
timing check this PR doesn't touch; alone it passes. Client-only, nothing on screen changes, so
no local bot test; CI runs it and the smoke test.
