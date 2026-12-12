Done: The Unit job is outgrowing its 20-minute timeout (ws/builder/unit-time)
The runner prints each slow test and the 15 slowest files; it keeps the last 4 worlds' rolls (WorldKeep, off in the game): 11m06 to 7m46 locally.

Follow-ups:
- [ ] Trim the two slowest unit files the runner now names: `test_client_world_cache` (56 s, each test rolls and writes a whole island; share one written file) and `test_client_real_body` (34 s, the budget tests sculpt every option at near detail). *Fun: none directly; fixes keep landing the same day.*
- [ ] If the Unit job passes 15 minutes again, shard `run_all.gd` over the runner's cores (each shard its own `XDG_DATA_HOME`, Postgres tests in one shard).
