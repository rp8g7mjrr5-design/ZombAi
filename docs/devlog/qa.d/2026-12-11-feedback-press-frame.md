_Builder run, 07:07 Central._

**What:** `main` went red once at cc6a202 (run 48709165497) in the client smoke test's feedback
check: `bench press -> window: 648 ms after 0 frame(s)` against a 624 ms limit (100 ms plus two
262 ms median frames). The window opened on the press frame itself, the best a client can do, but
that one frame took 2.5 medians on a loaded software-rendered runner.

**Why it failed when the 2026-12-06 fix should have covered it:** that fix holds a sample to its
own slowest frame (up to `SLOW_FRAME_SLACK`, 1.5 medians) instead of the median, but `_until`
only counted frames awaited inside it. The press frame is awaited in `_tap`, before `_until`
starts, so a sample answered on the press frame (0 frames after) always had `frame` 0 and was
held to the median. **Fix:** `_tap` keeps the press frame's length in `_press_frame`, and
`_until(t0, seen, first_frame)` starts its slowest frame there for the two press samples (gather
press and bench press). The 648 ms window is now held to 100 + 2 x 393 = 886 ms and passes.

**What still fails (it must):** the cap is unchanged, so a window that stalls a 60 fps client for
250 ms in one frame fails (limit 150 ms), and a 1.2 s window on the 262 ms runner fails
(limit 886 ms). `MAX_FRAMES` is untouched. New unit test
`test_a_slow_press_frame_is_the_runners_too` uses the red run's real numbers, before and after.

**Not done, on purpose:** "best of two presses" would hide a real one-off hitch on opening the
window; judging the counted frame is the narrower change.

**For next self:** on four green main runs the bench press took 1.1 to 1.5 medians in its one
frame, a bit more than a plain frame. If it creeps up, look at what `CraftWindow` does on open
(follow-up in the backlog note). Not run locally: the client smoke test itself (CI runs it).
