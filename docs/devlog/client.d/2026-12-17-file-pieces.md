# The island file in pieces, read side by side (ws/builder/file-pieces)

Client backlog, the follow-up from ws/builder/terrain-start: "the island file's read is now the
biggest step of a return landing (`read_data` about 130 ms, `install` about 63 ms) ... find the
biggest pieces of the snapshot by size and decode time before choosing". Builder run,
2026-12-17 13:07 Chicago.

**What a player feels:** the island is back about 75 ms sooner on a return landing on a
four-core machine, more on a bigger one. Small on its own, but the return landing's read is
now about half what it was.

**Measured first** (seed 1126, 3 km, v4, this 4-core box, with a baked id so the scripts' hash
isn't counted): file read 7 ms, zstd 43 ms (15.5 MB to 38.5 MB), `bytes_to_var` 60 ms,
`install` 43 ms (the 63 ms in my last note included a `solids_id()` hash: running from source,
`install` hashes the solids' scripts again, about 0.45 s; a release reads it baked). Decode
time by piece: `props` 15 ms, `flora` 8, `node_spots` 8 (the three Arrays of Dictionaries,
only 2.1 MB together), then `layout` 5, `node_layout`, `flora_chunks`, `node_chunks` 3.5 each,
the rest under 2.5.

**What I tried and dropped.** Packing `props`, `flora` and `node_spots` into flat arrays like
the coast: every reader wants them as Arrays of Dictionaries (`ForestScatter._cache` and the
`is_same` checks in the chunk plans, `ResourceNodes` rolls from the node spots on every
landing), so they would be unpacked in GDScript on every landing, which costs about what
`bytes_to_var` does now. Starting the read behind the login screen would take the whole read off
the landing, but needs a call in `client.gd`, and both open owner PRs (#667, #700) change that
file; filed as a follow-up.

**Choice:** a zstd frame a piece. `write_data` writes `ZWC2`, a piece count, then each piece's
name, plain size, packed size and frame, compressed side by side; `read_data` decompresses and
decodes every piece on `WorkerThreadPool` and puts the Dictionary back together on the calling
thread. Each worker writes only its own holder Array, and only plain data crosses threads. The
pieces go Arrays of Dictionaries first, then biggest first, so the slow ones start first and
the short ones fill in round them. `FORMAT` and the key are unchanged: a player's island is never
rolled again. A `ZWC1` (one frame, 2026-12-15) or Godot compressed file sets `read_old`, is
read as before and written back in pieces once by `warm()`. One core (or one piece) runs the
same work in a loop.

**Timed** (`/tmp` script, same snapshot both ways, five runs): one frame 140 to 163 ms, in
pieces 72 to 77 ms; the file is the same size (15.52 vs 15.54 MB). `tools/time_return_landing.gd`
GV=4: `WorldCache.warm` 769 ms to about 690 ms (both include about 0.6 s of source hashing a
release doesn't do). Writing in pieces: about 110 ms.

**Held by** `test_client_world_cache`: the file is written in pieces and every piece reads back
exactly (and prints old wrapping / one frame / pieces timings, asserting only against the old
wrapping: a 2-core CI runner can't show the side-by-side gain reliably); the pieces go Arrays
first then biggest first; a one-frame file keeps the island and is rewritten once; a cut-short,
oversized count, empty, trailing-junk, oversized name or short frame file reads as nothing.

**Next self:** the read can't spread further than its slowest piece (`props`, about 15 ms) on
many cores. The bigger win left is to start the read behind the login screen (follow-up), once
`client.gd` is free. `install`'s 43 ms is next after that.
