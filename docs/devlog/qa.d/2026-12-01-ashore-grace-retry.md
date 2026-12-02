# qa: the "quiet first minute" bot check stops flaking (ws/builder/ashore-grace-retry)

**What broke.** `gameplay_ashore_grace` (bot *_5 asks `/gloam status` 2 s after washing up)
failed with "no answer to /gloam status after washing up" twice on 2026-12-02: on main's push
run 46804417539 (main went green again on the next push) and on PR #282's run 46800905694, a
client-only PR that can't have caused it.

**Why.** The bot spaces its commands `CHAT_COOLDOWN + 0.15` s apart when it sends them, but over
WebSocket on a busy runner two lines can land at the server closer than the 0.5 s cooldown. The
server drops the late one and sends "Slow down" at most once per window, so a second drop in
the same window is silent. One ask with no retry then fails the whole bot test. I couldn't pull
the CI artifact (the blob host is blocked here), so this is from reading `_on_chat` and the bot
queue, not from the server log; it matches the same fix `gameplay_vitals` got in PR #175.

**Fix.** Up to 3 asks: re-ask 0.8 s after a 5 s timeout or after a "Slow down" while our line
is out. It still fails if all three go unanswered, or the answer has no quiet minute, or the
seconds left are out of range. Three asks finish inside ~20 s, well within the 60 s grace.
A spare answer to a re-ask is harmless (it is checked the same way).

**Checked.** Unit tests (1180 passed) and a 45 s, 8-bot WebSocket bot test passed locally
(`answered=1 asked=1 grace_left=58`). No changelog fragment: nothing players see changes.

**Next self.** If another one-shot command check flakes the same way, give it the same
re-ask; a shared helper in `bot_behaviour.gd` would be worth it at the third copy.
