# A real restart in the bot test (claude/project-thread-l6rtmv)

**Why:** hard rules 1 and 6 were only checked by reading the store in a fresh process
(`verify_store.gd`) and by a unit test of the restart (#375). Nothing booted a real server on a
store a real run had written and had players come back to it, so a bug in the server's own load
path (`Server.load_structures`, a chest's `items_from_save`, a stone tier, `CharacterData.normalize`
on login) could lose a hut and every test would stay green.

**What:** a new phase in `run_bot_test.py`, `run_restart`, right after the persistence check
(long runs only, `--no-restart` skips it):
1. `store_snapshot.gd` writes every structure row of the server's world and each main bot's
   saved place and pack (`before.json`);
2. a fresh server starts on the same store (same data dir, or the same Postgres in CI); its
   `[structures]` lines must stand back up as many workbenches and built pieces as the store holds;
3. every main bot logs in once (`qa_restart`, `--single-login`) and, standing still, checks it is
   where it was saved, its first `s2c_inventory` is its saved pack, its first `s2c_pieces` holds
   every saved piece (kind, place, stone tier, its own flag) and `s2c_benches` every bench. The
   bench bot (`_6`) then walks to its chest and opens it; it must hold what its row holds. Then
   they all walk about, so the restarted world is played, not just loaded;
4. after the server stops, a second snapshot must match the first: every row unchanged, every
   character's pack the same and its place where the bot last saw itself (within 1 m).

Verdicts are in `restart_check.py` (Python unit tests in `test_restart_check.py`); the bot's own
checks are static functions in `qa_restart.gd`, tested in `tests/unit/test_qa_restart.gd`.

**Local runs** (JSON store, `--no-chat-gate --no-player-cap --no-night --no-island --no-basics
--no-island-fall`, 8 bots x 180 s):
- run 1 failed on my own check: the store calls a bench `workbench` (`Benches.ITEM`), not
  `bench`, so the log counts disagreed; and bot.gd fails a bot that walks under 5 m ("barely
  moved"), so restart bots can't stand still for the whole login. The snapshot now carries
  `bench_kind`, and bots stand still only until their lists are checked (at most 6 s).
- run 2 passed: 2 benches, 10 built pieces, 8 characters back; the chest walk was cut (the bench
  bot ends the main run near spawn, about 60 m from its camp, and 8 s wasn't enough). The walk
  now has 25 s and the phase 35 s.
- run 3 passed: 2 benches, 5 built pieces, 8 characters back, and the bench bot walked to its
  chest, opened it and found what its row holds (`chest=checked chest_ok=True`).

**Not done / notes to next run:**
- The wipe half of the item is a follow-up in the backlog note.
- The bench bot takes its ash wood back out of the chest in the main run, so the chest it checks
  after the restart is empty. A chest that still holds something would be a stronger check: leave
  one stack in it in `gameplay_build` (that bot's own tests count the chest exactly, so change
  them together).
- The phase adds about 50 s to the long CI run (35 s of play, a server start and two snapshots).
