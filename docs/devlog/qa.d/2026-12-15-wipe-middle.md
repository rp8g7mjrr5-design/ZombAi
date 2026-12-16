# The wipe in the middle of the bot test (ws/builder/wipe-middle)

**Why:** hard rules 1 and 6 for wipes were only unit tests (`test_world_wipes.gd` drives
`wipe_now` on a server with no network). Nothing wiped a real server with real players on it, so
the network side and the Postgres side of a wipe were never played.

**What:**
- `Server.parse_wipe_in` / `--wipe-in=N` (test only, CLI only, never an env var): at start-up, with
  wipes on, `unix_offset` moves `now_unix()` so the running world wipes N s after listening. The
  first `_tick_wipe` (5 s in) marks the 60 and 10 minute warnings at once and says the 10 minute
  one; the one-minute warning goes out about 35 s in.
- `run_bot_test.run_wipe` (beside the basics run, on its own thread like the island fall):
  `--world=1126:4:1500 --wipe=monthly --wipe-in=95 --dev-commands --gloam=0`, two bots
  (`--only-behaviour=qa_wipe`): `_wipeOn` (`--expect-wipe=online --wipe-bench`) borrows a bow
  (`/archery`), sets a bench down (`/bench`) and is sent off by the wipe; `_wipeOff`
  (`--expect-wipe=offline`) borrows a bow and logs out at the one-minute warning, back 80 s later.
  Both must land on the new island at their name's landing, with an empty first pack and
  `WASHED_UP_TEXT`. After the server stops, `wipe_snapshot.gd` reads the store (Postgres in CI)
  and `wipe_check.py` judges: current world is the new one, both characters on it with empty
  packs, each old pack in `wipe_archive` for the old world exactly, the old island's bench row
  still there, the new island has no rows; the log shows the wipe, a new id and a new seed, and
  the new island stood nothing up.
- `bot.gd --expect-wipe=online|offline`: a server disconnect after `WIPE_TEXT` is expected and the
  bot logs straight back in; the login after the wipe gets `WIPE_REJOIN_MAX` (120 s) and retries a
  failed connection (the server may still be rolling the island); its place is not checked
  against where it left (qa_wipe checks the landing instead).

**Found and fixed (a real bug):** the first local run failed with "server disconnected us in
phase playing_1" and no wipe line. `wipe_now` sent `WIPE_TEXT` and called `disconnect_peer` in
the same frame; ENet's disconnect resets the peer's queues, so the line was thrown away unsent
and every player at a wipe was dropped without a word. Now the session ends at once (saved, out
of the world) but the connection is closed `WIPE_SEND_OFF` (1 s) after the new island is rolled
(`_send_off`, `_drop_sent_off` in `_process`). Rolling the island blocks the main loop, so the
deadline is stamped after it. With the fix both transports pass.

**Local runs** (4-core box, the phase alone through a driver calling `run_wipe`): ENet and
WebSocket each passed in about 210 s; server listening after about 6 s, the wipe line at about
85 s of bot time, both logins after the wipe answered in about 0.1 s, landing off 0 m.

**Notes to next run:**
- The phase costs no wall time while the basics run (480 s) is longer; it adds a third island
  server to the runner for about 3.5 minutes. If the basics run or the island fall start to flake
  on CPU, move the wipe phase after them (it would add about 3.5 minutes).
- In Postgres the wipe phase writes `worlds` rows into the CI database; no other phase runs
  wipes, and `load_structures` filters by world id, so nothing else sees them.
