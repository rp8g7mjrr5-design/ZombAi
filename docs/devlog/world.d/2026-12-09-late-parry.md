### Bot test: a late parry answer no longer fails the night wave

- CI on #361 failed in the night wave with `[qa_night_walkers] s2c_block said we parried with no guard raised for it`. The diff touched nothing in combat.
- Root cause: `qa_night_walkers` settles a defence try `DEFENCE_SETTLE` (0.5 s) after the windup it read from s2c_gloam (5 Hz). On a loaded CI box, the server's parry answer can arrive after that, so the bot had already settled the try, lowered its guard and cleared `_try`. The parry then looked like one nobody tried.
- Fix: keep the last try that settled with its guard up. A parry within `LATE_ANSWER` (1.5 s) of it moves that try's count to "parried" and is reported as `late_parries`. A parry with no recent raised try still fails.
- `test_a_late_parry_still_counts_as_a_parry` fails on main's behaviour with the same message as CI, and passes with the fix.
