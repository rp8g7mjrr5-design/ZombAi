Client backlog, "Basics 3, the rest of the return landing's decode" (follow-up from the packed
nodes' layout): the next two pieces, `coast` and `flora_ranked`. Builder 1 of a four-builder
round the owner started on 2026-12-15 (late evening, Chicago) and let run past the week's PR
cap. Session branch `claude/project-thread-7cli82`; claim `claim/builder-return-decode`.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, baked id; noisy box, so best of
three or five): `bytes_to_var` of `coast` about 28 ms (2.9 MB, 19,778 {layer, xform, color}),
`move_solids` about 47 ms, `flora_ranked` about 32 ms (2.8 MB, 31,536 [xform, color, rank]).

**What changed:**
- `CoastPack` (game/procgen/coast_pack.gd): the coast as four flat arrays (layer names, a byte a
  part, 12 floats a part, colours). `CoastDress` is one of `WorldCache.ROOTS`, so it is
  untouched (a change there would have rolled every player's island again, seconds): the file's
  packed coast is held in `CoastPack.set_world`, and `CoastDress._parts` is only filled from an
  older file. `BeachProps.build` draws the coast straight from the packed arrays when held (same
  order as `parts()`, so the very same chunk buffers: held by a test); `BeachProps.parts()`
  reads it through `CoastPack.world_parts()` (unpacked once, only if asked; nothing in the game
  asks on a landing). `landing_parts()` is `parts()` without the coast.
- `FloraRankPack` (game/procgen/flora_rank_pack.gd): the ranked layout as three arrays a layer
  (12 floats, colours, ranks as float64 so they're exact). `FloraParts.set_world_ranked` takes
  the packed shape as it is (FloraParts is a ROOT too, untouched); `Flora`, its only reader, goes
  through `FloraRankPack.has/count` in `plan_fits` (a return landing only counts it: the flora's
  chunk plan comes from the file) and unpacks in `chunk_plan` (only when the plan didn't fit).
- `WorldCache`: writes both packed; reads the older shapes (`coast_old`, `ranked_old`, written
  back packed once, like `layout_old`); a broken packed one is never taken (rolled again).
- Flora and BeachProps are in the solids' reach, so the solids key changes: the chunk plans are
  built once more on each player's next landing (about a second, once). The island file itself
  is kept.

**Result**, baked id, best of five, against main on the same box and file: `read_data` about
170 ms to 134 ms, `install` about 112 ms to 92 ms (fewer Dictionaries to free and hand over),
so a return landing about 55 to 60 ms quicker. `bytes_to_var` of `coast` 28 ms to about 1.5 ms
(2.9 MB to 1.3 MB), of `flora_ranked` 32 ms to about 3 ms. `BeachProps.build` the same (about
53 ms; it still makes the [Transform3D, Color] lists for `Chunks.split`).

**Not done, on purpose:** `move_solids` (now the biggest piece left, about 20 to 45 ms). Its
solids are the Dictionaries `MoveSolids` reads in every movement step on the server and in the
client's prediction (`s.c`, `s.ax`, `s.half`...), so packing it means a lazy grid like
`WorldSolids.set_packed`, in shared code the server runs every tick. Worth its own PR with its
own bot run.

**Held by** two new `test_client_world_cache` tests (a file with both plain is read and written
back packed once, and a broken packed one of each is rolled again, the same; the beaches draw
the very same chunk buffers from a packed coast as from the roll) and the first test's checks
that both come back packed and equal to the roll.

**Next self:** `move_solids` packed (see above), then `MoveSolids.all`'s 90 ms; and
`BeachProps.build`'s 53 ms could become a chunk plan in the file like the flora's.
