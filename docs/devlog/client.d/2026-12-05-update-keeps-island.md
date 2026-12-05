# Every update washes ashore fast, 2026-12-05, ws/builder/update-keeps-island

**What shipped:** `WorldCache.key()` no longer holds `Updater.running_build()`. It holds the
world's config, `FORMAT` and `WorldCache.rolls_id()`: a SHA-256 (cut to 32 hex) over the engine
version, `FORMAT`, and the path and text of every script in `WorldCache.sources()`.
`sources()` starts at `ROOTS` (WorldGen, BeachGen, ResourceNodes, Props, Flora, CoastDress: the
classes whose rolls go in the file) and follows every global class name, autoload and
`load`/`preload("res://...gd")` in their code with comments stripped, until closed. Today that
is 13 scripts: chunks, coast_dress, emberlight, flora, palette, props, surface_tex (procgen) and
beach_gen, game_config, island_gen, resource_nodes, terrain, worldgen (shared).

Exported clients ship scripts as binary tokens (`script_export_mode=2`), so they can't hash
their own sources. CI's release job runs `game/client/bake_world_rolls.gd` right after baking
the build number; it writes `game/client/world_rolls_id.txt` (gitignored, added to the three
client presets' `include_filter`, so the update packs carry it too). `rolls_id()` reads the
baked file, else hashes the sources (editor, tests), else falls back to `build-<n>`, which is
the old behaviour: never wrong, only slow.

**Measured** (seed 1126, 3000 m, generator v3, this container): `WorldCache.warm()` rolled
7.25 s, from the file 0.35 s. Before this PR every update was the rolled case on the next join;
now only updates that touch those 13 scripts are. In the last ~400 commits on main, 75 touched
one of them (most of those `palette.gd` and `game_config.gd`), so roughly four updates in five
now keep the island. `sources_hash()` costs about 40 ms from source and is never run in an
exported build.

**Calls I made, and why:**
- *Follow the code automatically instead of a hand list.* The backlog item asked for a hand list
  plus a test that fails when a preloaded script is missing. A closure does both at once and
  also catches scripts reached by class name (most of ours: Terrain, IslandGen and Palette are
  never preloaded). The test still checks the closure is closed and that it stays out of
  `server/` and `client/`.
- *Err wide.* Identifiers are matched anywhere in code (comments stripped, strings not), so a
  class named in a string or an unused path counts. That only costs an extra fresh roll when
  that script changes; missing one could serve a stale island. `Palette` and `GameConfig` are
  genuinely used (CoastDress stores Palette colours in its parts; seeds come from GameConfig).
- *Engine version in the hash.* FastNoiseLite and RandomNumberGenerator live in the engine; an
  engine upgrade must roll fresh.
- *No bot behaviour.* Bots run headless with no build number, so they never use the cache; what
  players get here is a client file on disk, covered by the unit tests (key without the build,
  closure closed and narrow, any edit to a rolling script is a new key, an edit elsewhere is
  not, the baked id wins). CI's release job runs the bake for real on the next push to main:
  check its log line "WorldCache rolls id: ..." once.

**Tests:** `test_client_world_cache.gd` (4 new). Full unit suite: 1318 passed.

**Next:** the follow-up in the backlog note narrows Palette/GameConfig churn.
