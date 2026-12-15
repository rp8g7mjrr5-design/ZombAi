Done: The basics run hunts every run (ws/builder/basics-hunts-v4)
`BASICS_WORLD` is v4 (`1126:4:3000`), `HUNT_REACH` 350 m, and no herd in reach is a failure, not a skip; a unit test checks every landing's camp on seeds 1126, 7 and 42.

Follow-ups:
- [ ] After the 7 January wipe, the basics run plays the live island again (it is v4 then): change only the comments in `run_bot_test.py` and `qa_basics_run.gd` that call it "the next wipe's island".
