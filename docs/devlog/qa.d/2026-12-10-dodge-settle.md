# Dodge flake: the settled check read a snapshot from mid-dash (ws/builder/dodge-settle)

**The flake.** CI run 48481385835 on main: `bot81977_1: [client_dodge] 1.79 m off the server
after a dodge settled`. That bot's only dodge was gameplay_buried's step back from the brute's
slam (a clean dodge, kind light, 4.2 m in 0.30 s). Every other settled dodge in that run read
exactly 0.00 m.

**Why I think it was a stale snapshot, not a real pull back.** The check runs SETTLE (0.8 s)
after s2c_dodge. Prediction holds corrections while `dash_held()` (answer + dash + 2 ticks,
about 0.4 s); after that, any snapshot that arrives starts easing at CORRECTION_RATE 10/s, so
by 0.8 s at most ~2% of a disagreement is left. Leaving 1.79 m would need a 90 m disagreement,
which would have snapped (SNAP_DISTANCE 4 m). So no snapshot arrived between the end of the
hold and the check: the server was quiet for ~0.4 s+, and the last snapshot showed us about 57%
along the dash (1.79 / 4.2 unseen). The likeliest stall is `_save_all()`: every 30 s the
server saves every character to Postgres synchronously on its main thread, on a runner that
also carries 8+ bots. I could not confirm from the server log: artifact downloads are blocked
from this session's network. The perf report's tick rate (20.04/s at worst) doesn't rule out a
single short stall.

**The fix (bot-test only, no game code).** `client_dodge` now notes the last snapshot tick it
had when s2c_dodge answered and judges the settled position only on a snapshot at least
`shown_by_tick()` ticks later (dash ticks + 2). Ticks, not seconds: a stalled server sends
nothing, and one that falls behind drops time, never ticks, so a later tick is never from
before the dash ended. A late snapshot is waited for (stat `waited_for_snapshot`); none within
ANSWER_TIMEOUT (4 s) of the answer fails. MAX_SETTLED_ERROR is unchanged (0.6 m), so a real
pull back still fails. New stat `max_snapshot_gap_s` shows a stalled server in the log, to
confirm or kill the autosave theory next time.

Unit test: `tests/unit/test_qa_dodge_settle.gd` (stale mid-dash snapshot not judged, a fresh one
that disagrees still fails, a server that never shows the end fails).

**Notes to next run.**
- If `waited_for_snapshot` > 0 shows up with `max_snapshot_gap_s` around 0.3 to 1 s every ~30 s,
  the autosave is stalling the tick. Players would feel that too (a hitch every 30 s on the
  live server with 8 players): worth moving the autosave off the tick (one character per tick,
  or a thread for the Postgres writes). That would be a gameplay/server item, not done here.
- Other bot checks that compare against "the last snapshot" after a fixed delay may share this
  weakness (client_prediction, the view checks); look there first if one flakes the same way.
