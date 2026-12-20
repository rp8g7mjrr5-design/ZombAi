# qa: a knock-down mid-swing is not a lost swing (2026-12-20, ws/builder/ground-cost)

CI on PR 728 failed the night phase with `bot..._night4: [qa_night_walkers] a heavy swing
never landed` (10 heavies, 9 answered, 2 knock-downs). The server's knock-down clears the
swing (`s.swing = {}` next to `Vitals.full()`), so a heavy still in its windup when the bot
goes down never gets `s2c_swing_hits`. The behaviour kept `_swinging` set and timed out
after `SWING_TIMEOUT`. Nothing to do with the PR's island change; it was a flake waiting to
happen on any run where a walker downs a bot during its haymaker's windup.

Fix: `_on_system` clears `_swinging` on `Vitals.KNOCKED_DOWN_TEXT`. A swing that goes
unanswered without a fall still fails. Unit test
`test_a_knock_down_mid_swing_is_not_a_lost_swing` in `test_qa_night_walkers.gd`.

Note to next self: a dodge also cuts a swing's windup (`dodge_request`), but this behaviour
never dodges while `_swinging` (on_play returns early), so it can't hit the same trap.
