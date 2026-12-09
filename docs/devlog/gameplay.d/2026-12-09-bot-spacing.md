# Bot flake: crafts dropped inside the server's request gap (2026-12-09)

- **Symptom:** "gameplay_wear: no s2c_craft_result for repair_stone_maul within 5 s" (PR 519) and "client_craft_window: craft torch was never answered" (run 48379108844), both on bot *_4 in the short phase.
- **Cause:** `Server._play_allowed` drops a second c2s_craft (or c2s_place) from one player inside `PLAY_REQUEST_GAP` (0.1 s) without an answer. *_4 runs gameplay_wear, client_craft_window, client_pack_craft and the fun metrics, and two of them can press within a tick of each other.
- **Fix (bot side):** `bot.send_play` holds a c2s_craft or c2s_place sent within `SPACED_GAP` (0.15 s) of the last one and sends it from `_process` when the gap has passed. Attacks, dodges and blocks are untouched (timing tests rely on them going out at once).
- **Left for later:** a real player double-clicking Make loses the second press silently too; an answer ("busy") would be kinder, but it changes what the client shows, so not today.
