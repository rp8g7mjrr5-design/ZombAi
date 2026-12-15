# The ruins ride in the world file (ws/builder/return-ruins)

Client backlog, "Basics 3, the rest of the draw in about a second", its follow-up "`RuinKit.build`
on a return landing (295 ms on v4, 43 ms right after a roll)". Builder 4 of a four-builder round
the owner kept going past the week's cap (2026-12-15); own claim `claim/builder-return-ruins` so
the other three weren't stopped. Builder 3 took `MoveSolids.all` (claim/builder-return-solids); we
told each other which lines of `world_cache.gd` we touch (both add one key after
`country_chunks`), so whoever lands second has a keep-both merge.

**Why it was slow:** the "ruin cache the roll fills" is `RuinParts._parts`. On a first landing
`WorldSolids.all()` lays every ruin out while rolling, so `RuinKit.build` only fills MultiMeshes
(about 35 ms). On a return landing the solids come from the file, so the first thing to ask for a
ruin's parts is `RuinKit.build`, and it lays out all 123 places of v4 (15,725 parts, about 205 ms
alone here) plus four meshes baked again for every ruin.

**What changed:** `RuinKit.plan()`/`world_plan()`/`set_world_plan()`/`plan_fits()`, the same shape
as the other world plans: every set piece's layers (and its windmill sails) and every bridge as
`Chunks.instance_buffer`s, world space, colours linear, byte for byte what `_multimesh` used to
set instance by instance. `build()` draws from it and bakes the kit's four meshes once, not once a
ruin. `build_ruin(r)` still works alone (tests and smoke shots). `WorldCache` keeps it as
`ruin_plan` under the solids' key (`WorldSolids` reaches `RuinKit`, which reaches `RuinParts`,
`RuinLayout` and `Palette`), with a `ruins_read` flag; a file without it keeps the island and is
written back once. The file grew by well under 1 MB; `warm()` didn't move measurably.

**Result** (seed 1126, 3 km, this 4-core box, the second run of `tools/time_return_landing.gd`):

| | before | after |
|---|---|---|
| v4 `RuinKit.build` | 293 ms | about 5 ms |
| v3 `RuinKit.build` | 105 ms | about 1.5 ms |
| v4 `MoveSolids.all` | 318 ms | about 540 ms (it now pays the ruin layout, see below) |

So on v4 alone this PR is about 90 ms off the landing (1.88 s to about 1.70 s); the ruins'
layout moved into `MoveSolids.all`, which reads `RuinParts.parts` too. With builder 3's
MoveSolids cache on top, nothing on a return landing lays a ruin out and the full ~290 ms is off.
On v3 the layout is cheap (6,586 parts, under 1 ms once warm), so the ~100 ms is off already.

**Tried and dropped:** keeping `RuinParts._parts` itself in the file. It would save both readers
at once, but it is 15,725 Dictionaries with names, layers and flags, the kind of data the file's
Variant decode is already slowest at (about 250 ms for four such pieces); the draw only needs
flat buffers, and MoveSolids only needs its own result.

**Held by** `test_client_ruin_plan.gd` (4 tests): the plan draws exactly the old build (every
layer's buffer equals `Chunks.instance_buffer(layout(r)[key])`, ranges, sails' pivot and phase,
every part of every ruin and bridge drawn once); `build_ruin` alone; a plan a ruin short, swapped,
a part short, with a stranger layer, without bridges or for another island is never taken; the
file gives the plan back exactly, drawing from it lays out no ruin (`RuinParts._parts` stays
empty), and a file from before it is kept and written back once.

**Tests:** unit suite locally 2,397 of 2,398; the one miss is `test_world_coast_speed`'s
"quicker" timing on this 4-core box (fails on plain `main` here too; builder 2 of this round is
on it). Client-only, nothing on screen changes, so no local bot test; CI runs it and the smoke
test.

**Next self:** once builder 3's MoveSolids cache lands, time a v4 return landing and check
`RuinParts._parts` stays empty through the whole draw. Then the Variant decode.

**After merging builder 3's MoveSolids cache (#660's world_cache lines kept side by side):** a v4
return landing here now draws `RuinKit.build` in about 6 ms and `MoveSolids.all` in about 120 ms
(318 ms before either), and `RuinParts._parts` stays empty through the whole draw: no ruin is laid
out on a return landing any more.
