# The flora's chunks come back from the island's file (ws/builder/flora-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13.

**Picked because:** no playtest bugs open and `main` green; the gameplay top items (solid
scenery) are done in unfolded notes, the crouch is a protocol-sized feature, and the load is
one of the basics the brief still lists as unfinished. Flora was the biggest live-island (v3)
cost left on a return landing. Its files (`flora.gd`, `chunks.gd`) aren't on any owner branch
pushed in the last three days (checked every `claude/*` branch since 2026-12-10), and there
are no open owner PRs.

**Measured first** (headless, this box, seed 1126 at 3 km, v3, file already on disk): 
`Flora.build` 279-311 ms over six builds, of which about 85-120 ms was `FloraParts.layout` of
the 28,572 non-flower parts and the rest `Chunks.split` plus writing every chunk's buffer
(flowers included, from the ranked layout that was already kept).

**What changed:**
- `Chunks.build` is now `Chunks.plan` (plain data: sorted chunk keys and each chunk's ready
  buffer) plus `Chunks.build_planned` (the same nodes, names, positions, ranges and shadows).
  `Chunks.build` keeps its signature, so every other layer draws exactly as before.
- `Flora.chunk_plan()` plans every flora layer, with each thinned chunk's ranks (for
  `apply_density`); `Flora.world_plan()` memoises it, and makes it again if the config, or the
  very spots or ranked layout arrays it was made from, changed (`is_same`, so a re-roll or a
  file read can never leave a stale plan). `set_world_plan` takes one from the file only if
  it is whole (`plan_fits`: every layer, buffers whole, a rank per flower, as many flowers as
  the ranked layout).
- `WorldCache` keeps it as `flora_chunks` under the solids' key (`WorldSolids` already reaches
  `Flora`, `FloraParts` and `Chunks`). No `FORMAT` bump: a file from before is read and gets the
  flora added once (`flora_read`), like the node chunks.

**Result** (same box and seed): `Flora.build` 279-311 ms before, 42-73 ms after (the first
build of a session is the 70 ms one). The file grows from 9.4 MB to 11.2 MB; its read stayed
in the noise (1.39-1.42 s before, 1.33-1.41 s after, from source). So about 0.24 s off every
return landing; first landings are unchanged (the plan costs what the old build did, once).

**Tests:** `test_client_flora_chunks.gd`: the plan draws exactly what the old split drew
(names, centres, buffers, ranks), a re-roll plans again, cut-short plans are refused, and the
file round trip including an older file without the flora. Kept to one roll of a 1050 m
island (about 10 s); the unit job's time is qa's open item, so I didn't add to the 56 s
`test_client_world_cache.gd` (and #623 is reworking that file).

**PR #623 (my qa unit trim):** its bot test went red on `gameplay_detour` ("walker 2 reached
the bench and never came round it in 18 s, still at 1.0 m"), which its diff (unit tests and a
client-only `real_body.gd` line) can't touch. I swept 1,800 starts round the meadow bench in
`Gloam.step` (both sides, the player up to 0.35 m off the spot, both detour sides, day and
night) and every walker came round, so it needs something only a full run has (another bot's
walker or piece by the bench). Couldn't fetch the run's logs artifact (blob host not allowed
here). Re-ran the failed job. **Next self:** if it shows again, make the bot print the
server's `/gloam` status line for the walker when it fails, so we see its state.

**Didn't do:** the other layers (follow-up filed with the numbers). `Chunks.plan` makes the
scatter forest, road ruts, field walls and country dressing the same small change each.
