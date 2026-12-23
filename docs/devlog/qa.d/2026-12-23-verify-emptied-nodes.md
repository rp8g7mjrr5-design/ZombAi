**Main was red** after #746 (its PR run passed): the bot test's persistence check said `bot_7 saved
at (-14.434, 0.5, 10.038) but was last at (-14.435, 0.5, 9.984)`, 5.4 cm. #746 didn't cause it.

Cause, reproduced to the last digit: the save was right and the check was wrong. Loading a
character settles it clear of solids (`CharacterData.normalize`, `MoveSolids.settle`), and
`verify_store.gd` loads saves in a fresh process where every resource node stands. The bot had
stopped on the stump of the ash it had just felled (node 3), so the check's load put the tree back
and pushed the bot out of it. `MoveSolids.settle` on the bot's true spot in a fresh process gives
exactly the "wrong" position from the CI log.

Fix: `verify_store.clear_nodes()` puts every node down before it reads the saves. The 5 cm limit
stays as strict as it was. `test_qa_saved_on_a_stump` replays the CI position both ways. #634's
0.18 m failure was at almost the same spot, but there the server really had moved the bot, so
`save_targets` still earns its place.

Tried: nothing else. The CI bot artifact is on a host this session can't reach, so the server log
wasn't read; the match with the settled position is the proof.

For next time:
- Only `tests/` changed, so this merge doesn't match Railway's `watchPatterns`. #746's server code
  (the mound stair) goes live with the next merge that touches `game/`, or on a re-run of its CI.
- The unit suite takes over 10 minutes on this box in one go. Copying the test files into three
  folders and running `run_all.gd -- --dir=<folder>` on each at once (its own `XDG_DATA_HOME` each)
  works; run a timing test that fails that way again on its own before believing it
  (`test_world_shore_probe` did, by 6 ms, and passed alone).
