Done: The bot test's one-off `[client_dodge] 1.79 m off the server after a dodge settled` (run 48481385835) (ws/builder/dodge-settle)
The settled check read a snapshot from mid-dash after the server went quiet; it now judges only a snapshot from after the dash ended (by tick). This finishes **Main's flakes, 2026-12-10**.

Follow-ups:
- [ ] If the bot test's `client_dodge` stats show `waited_for_snapshot` > 0 with `max_snapshot_gap_s` of 0.3 s or more, the 30 s autosave (`Server._save_all`, synchronous Postgres writes on the tick's thread) is stalling the server: spread it over ticks or move it off the main thread (gameplay). Players would feel it as a hitch every 30 s.
