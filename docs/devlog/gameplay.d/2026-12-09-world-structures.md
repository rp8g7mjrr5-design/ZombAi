## Building 2: the world structures table (2026-12-09)

- Migration 0014 adds `world_structures` (id, world_id, world spec, owner, kind, tier, pos, turn, hp, placed_at, removed_at) with a partial index on standing rows. JsonStore keeps the same rows under `structures` (an old file without the key opens as before).
- Store API: `load_structures(world_id, world)`, `add_structure(world_id, world, s)`, `remove_structure(id)`. Nothing is ever deleted: a moved bench gets `removed_at` and stops loading.
- Keyed by `world_id` (the worlds row; 0 on a server without wipes) and the world spec `seed:gen:size`, so a wipe's new world starts empty and two servers on one database never see each other's buildings. The old world's rows stay.
- Server: `start()` calls `load_structures()` once the store and the world are chosen, and `wipe_now` calls it after the new world. Each bench row comes back through `Benches.restore_at` (the old `restore` now parses its text and calls it), keeping its row id as the bench's `sid`. If an owner somehow has two rows, the newest wins.
- `bench_request` records the new bench, marks the old row removed and clears `characters.bench`. If the store can't record it, it falls back to `characters.bench` as before, so a bench is never lost.
- Old saves: `_restore_bench` at login still reads `characters.bench`; a bench it puts back is recorded in the table and the column is cleared. One already standing from the table wins, and the old text is left untouched.
- Factions don't exist yet: `owner` is the lower-case character name. Building 3 adds the grid cell for pieces with its own add-only columns.
- Tests: `test_gameplay_world_structures.gd` (both stores when DATABASE_URL is set: per-world keys, oldest first, removal; a bench standing after a restart with nobody online; an old save moving in; a wipe's new world starting with none). The restart test's helper now calls `load_structures()` like `start()`, and checks the bench stands before Fern logs back in.
- Tested locally against a real Postgres 16, a throwaway cluster in /tmp: the unit suite with DATABASE_URL, and the 90 s WebSocket bot test, which left one standing row for bot _7's bench.
