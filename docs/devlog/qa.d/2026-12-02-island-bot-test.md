# The island in the bot test (first slice)

Branch `ws/builder/island-bot-test`. Picked because the 3 December wipe puts everyone on a v3
island tomorrow and CI had never played an island; top of qa's backlog and Basics 3.

What shipped:
- `run_bot_test.py` island phase (long runs, `--no-island` to skip): two servers side by side,
  `1126:3:3000` with 8 bots and the live `1126:2:3000` with 4, dev commands off and gloam off.
  Adds about 95 s of wall time (both run at once). Checks the server log names the island, every
  bot's own failures, and every login answered within `ISLAND_LOGIN_MAX` (8 s).
- `behaviours/qa_island.gd` (only with `--island`, run with `gameplay_starting_beach`): first
  beach picking, then driftwood or tier-1 ash until a wooden axe's worth, `c2s_craft`, and the
  axe must be in the pack after the reconnect when it was made before the logout. All through
  `send_play`, no chat commands.
- `bot.gd` records `stats.login_waits` (connect to login answer) for every bot in every phase.
- `test_island.py` covers the log check, the login limit and the island list.

Local numbers (websocket, JSON store): logins 0.25 to 0.6 s with 8 bots at once, so the owner's
old island login timeouts did not come back. First reward 6 s after washing up (4.5 s of that
is the deliberate settle), axe in hand at 11 to 25 s.

Found on the way (not fixed here, filed for gameplay): `Server.place_on_this_world` sends a
character saved less than 0.3 m above the water to the world's spawn. A bot that drifted to the
tideline and logged out came back on the far side of the island. The behaviour keeps its bots
0.6 m above the water and within 25 m of their landing (bot.gd's drift toward the world's centre
is a long walk through rivers on a 3 km island), so the phase does not flake on it.

Tried and dropped: starting to gather 1 s after login made `gameplay_starting_beach`'s one
out-of-reach ask come back "busy" and time out, so qa_island waits 4.5 s. Also
`s2c_gather_result` can arrive before `s2c_gather_end`; the behaviour re-picks its node only
after the end lands.

Not done from the backlog item (left as follow-ups): wooden pickaxe on stones, the ruin guard
walk, a beach loot spot and a roadside shrine search, the `Crafting.workbench_xz()` switch for
the craft-haul files, and an island client smoke shot.
