Done: fix the flaky `gameplay_ashore_grace` bot check that turned main and PR #282 red on 2026-12-02 (ws/builder/ashore-grace-retry)
The behaviour re-asks a dropped `/gloam status` up to 3 times instead of failing on the first silent drop.

Follow-ups:
- [ ] If a third bot behaviour needs "re-ask a dropped command", move it into a shared helper in `tests/bot_test/bot_behaviour.gd`.
