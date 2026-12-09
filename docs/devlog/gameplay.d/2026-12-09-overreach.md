## The overreach (2026-12-09)

- `Gloam.overreach(state, id, now)`: called by the server when a missed grab was a close call
  (`_close_call`, Dodge.CLOSE_CALL 0.35 s). A walker in "recover" becomes "stumble" for its
  `blow_recover` (the same time it would have spent recovering), so nothing gets slower or faster.
  The only change is that a heavy blow now trips it (the existing stumble rule in `strike`),
  which chains into the finish on the ground. Not brutes (steady), hounds or crawlers.
- Before this, a close call only refunded stamina, which you feel but can't see. Now the late dodge
  shows on the walker too.
- Bot: `gameplay_overreach` (bot *_7, after gameplay_rescue). It dodges when the wire shows
  windup_left between 0.12 and 0.32. It fails if two clean close calls (grab closed on air) both
  went without a lurch. Local run: `in_window=1 clean=1 overreached=1`.
- Tests: `tests/unit/test_gameplay_overreach.gd` (5).
