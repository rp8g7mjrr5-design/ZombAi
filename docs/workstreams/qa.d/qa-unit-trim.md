Done: "Trim the two slowest unit files the runner now names: `test_client_world_cache` ... and `test_client_real_body`" (ws/builder/unit-trim)
World cache tests roll seed 5's island once and write its bytes back for the rest; the real body tests build the look's near body once. Also trimmed `test_gameplay_solid_beach`, which had become the slowest file.

Follow-ups:
- [ ] The next slowest unit files after this (local, 4 cores): `test_gameplay_starting_beach` (18 s), `test_world_beach_loot` (17 s), `test_client_grime` (16 s), `test_qa_world_keep` (15 s, keeps its cold rolls on purpose). Trim only if the Unit job passes 15 minutes again.
