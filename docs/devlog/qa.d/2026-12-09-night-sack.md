# Night sack: the walk back at night in the bot test (builder, ws/builder/night-sack)

**Picked:** qa's "Basics 2: the rest of armed nights", the brief's "walk back to your sack at night". Owner threads were busy on loot by place (`loot.gd`), the sneak (`gloam.gd`, `server.gd`), client looks and building, none in `tests/bot_test/behaviours/qa_night_walkers.gd` or the night phase, so this stayed clear of them. Fun: the trip back for your gear after a walker drags you down in the dark is the tensest walk in the game, and now every CI run proves it works at night, not only on Ashgrove by day.

**What changed**
- `qa_night_walkers.gd`: every night bot keeps its sack (s2c_sack). Knocked down with droppable things, it must hear its sack (6 s), fights on through the wave, and in the lull (Gloam.night_round, same clock as the repair) walks to the sack, opens it with c2s_place("search") and must hear "You take back ..." and see its pack grow. The sack comes before the repair. New `--fall`: until its first knock-down the bot stands in a walker's reach without swinging or guarding, and calls every 1.5 s instead of 4 so walkers find it before the wave ends. Stat `sack` (dropped, fell_at, lull_secs since the last fall, set_off_at, walk_secs, opened, refused, fetched, fetched_at, grew, gave_up).
- `seed_armed.gd`: `--carry=item:n,...` (only things Sacks.droppable allows); `--weapon=fists` with a carry seeds a bare-handed bot.
- `run_bot_test.py`: night bot 4 is the fallen bot (`--fall --single-login`, seeded with 8 ash wood and 6 stone). A "night sack" line per bot that dropped one; `sack_night_problems` fails only when the fallen bot fell, had `NIGHT_SACK_LULL` (30 s) of lull since that fall and never took its sack back. Never falling, or falling too late, is reported, not failed.

**What didn't work first**
- The first local run failed "no answer to opening our sack": right after the fall the bot still had the old position, so it asked at once, was told "none", and asked again within the server's `PLAY_REQUEST_GAP`, which drops the second c2s_place without an answer. Now it waits 2 s after a fall for the come-to position (`SACK_SETTLE`) and 1.5 s between asks (`SACK_RETRY`).
- A leash keeping the fallen bot at its post (so the sack would lie nearer Spawn Meadow) meant walkers never reached it: 0 falls in 2 runs. Dropped; louder calls instead.

**Local night runs (JSON store, websocket), after the fixes:** falls at 38, 42.7, 68.9 and 42.4 s; fetched in 3 (walks 8.4, 12.9, 5.5 s; sack out in the lull 9 to 17 s before it came back); the 68.9 s fall had 6 s of lull left and was reported. Repair and defence lines unchanged. Earlier in the session, before the louder calls, 2 of 5 runs had no fall at all.

**Note to next run:** watch CI's `[bot-test] night sack:` line for a few runs. If late falls are common, start the phase earlier in the wave (see the backlog note).
