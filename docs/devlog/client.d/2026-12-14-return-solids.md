# The walls you walk round come back with the island (claude/project-thread-twirpz)

Client backlog, "Basics 3, the rest of the draw in about a second", the `MoveSolids.all` follow-up
from the world-file frame note. Builder 3 of a four-builder round (owner chose to run past the
week's 35-PR cap, 2026-12-15). Own claim `claim/builder-return-solids`; builder 4 took the
`RuinKit.build` follow-up and we agreed both of us add our lines after `country_chunks` in
`world_cache.gd`, so whoever lands second has a keep-both merge.

**Timed first** (4.3, headless, 4-core box, seed 1126 at 3 km, `tools/time_return_landing.gd`,
second run = return landing). `MoveSolids.all` was 298 ms (v4) and 150 to 159 ms (v3). Split
(after warm, `/tmp` script): `ruin_solids` 407 ms v4 / 152 ms v3 (cold, no RuinKit first; in the
landing RuinKit has warmed `RuinParts` so it shows less), `node_solids` 34 ms, `tree_solids` 18,
`flora_solids` 7, `beach_solids` 6, filing the ruin grid 23 to 29 ms and the node grid 8.5 ms.

**What changed:** `MoveSolids.world_plan()` = `{ruins, nodes}`; `set_world_plan()` takes them for
the world in force and clears the filed-for keys so the grids are filed from the taken lists and
`all()` joins them again; `reset_world()` for tests. `WorldCache` keeps it under `move_solids`,
read only when `solids_read` (same `solids_id`), flag `moves_read`; a file without it keeps the
island and adds it once. `SOLIDS_ROOTS` names `MoveSolids` too: today `WorldSolids` already
reaches `move_solids.gd` and `MoveSolids` reaches nothing new (checked: the sources set is the
same), so this is a guard, not a key change. Editing `move_solids.gd` does change `solids_id`, so
every returning player rebuilds the camera solids and chunk plans once after this update (about a
second, once), never the island.

Left the trees, flora and beach lists out: decoding 7,000 small Dictionaries costs about what
working them out does (bytes_to_var of all five lists was 62 ms against about 31 ms for those
three worked out). Left the grids out: `var_to_bytes` copies a Dictionary into every cell that
holds it, so a grid would need index arrays.

**Result:** `MoveSolids.all` on a return landing 298 -> 78 to 89 ms (v4), 155 -> 71 to 73 ms (v3).
The file grows by the two lists (decode about 20 ms, already inside the numbers above).

**Held by** two tests in `test_client_world_cache.gd`: the solids come back exactly, `all()` and
push-outs at a dozen walls match a fresh working-out with `WorldKeep` off; a file without them,
or with a broken entry, keeps the island and writes them back once.

**Next self:** the grids as index arrays (37 ms), then whatever leads the return landing now
(`TerrainStream.make` about 130 ms; RuinKit is builder 4's).
