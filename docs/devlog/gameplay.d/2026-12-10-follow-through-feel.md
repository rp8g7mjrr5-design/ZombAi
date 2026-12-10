## The follow-through lands heavy (2026-12-10)
- **What:** `HitFeel.STOP.over` (0.095 s) and `KICK.over` (0.016 rad), against a heavy's 0.065 s and 0.011 rad. `ZombaiView.follows_through(id, now)` asks before `struck` changes the state; `Client._on_zombai_struck` uses "over" as the blow's feel for your own hit-stop, camera dip and `_feel_blow`, and plays the deeper `FINISH_PITCH` smack (for others' blows too).
- **Restraint:** under a tenth of a second and under a degree of dip, so it reads as a heavier catch, not a freeze (art bible section 10).
- **Tests:** `test_your_follow_through_catches_a_beat_longer`; the `gameplay_follow_through` bot counts `heavier` and fails if the client showed the walker go over without the longer hit-stop. Local bot test: heavier=1, shown=1.
- **Next:** an "over" for the shove into a fallen one (knock-into) might fit too; check in a playtest that the two don't blur.
