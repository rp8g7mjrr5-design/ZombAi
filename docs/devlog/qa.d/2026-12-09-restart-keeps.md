## 2026-12-09 — restart-keeps

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: qa "Hard rules 1 and 6: a restart and a wipe in the middle", the restart half, as a unit
test (the wipe half already runs end to end in `test_world_wipes.gd::test_a_monthly_wipe_end_to_end`).

**Fun:** nobody loses a night's progress to an update.

What changed (test only, so no changelog fragment):
- `test_qa_restart_keeps_everything.gd`: a server on a JsonStore; Fern gets a spear (on the bar, in
  hand, worn twice), wood, stone, berries, a moved stack, a saved look, a placed workbench, a
  knock-down sack, needs, nights survived and old XP; `_save_all()` (shutdown's save) and a fresh
  server on a fresh JsonStore from the same file; Fern logs in and every saved key matches, she
  stands where she was, the sack still lies out, the bench stands again, the spear is in hand and
  as worn. Passes on main today.

Not done (left on the item): stopping and restarting the real server in the middle of the bot
test (`run_bot_test.py`), which would also cover Postgres (`PgStore`) under the same path. The
unit test is JsonStore only; CI's Postgres tests already round-trip each column.
