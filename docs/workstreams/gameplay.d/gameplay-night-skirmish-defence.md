Done (part 1): "Basics 2, Combat 6: the night skirmish in the bot test." (ws/builder/night-skirmish-defence)
The night phase's bots now hold their ground between haymakers: each meets walkers' and sprinters' grabs with a parry, a block or a dodge in turn, and run_bot_test.py prints the outcomes and fails if no grab ever landed on a raised guard.

Follow-ups:
- [ ] **Combat 6, the rest:** a before and after clip of the night skirmish for the owner (a short client render of a night bot parrying and dodging), and wear and repair in the night (the existing "Wear in the night skirmish" item). *Fun: the owner sees the fight hold up, not just a log line.*
- [ ] Only if the night phase's defence check flakes ("none landed on it"): most guard tries end "elsewhere" (the grab broke on a friend's blow or went to another bot), about 1 in 4 to 1 in 6 hold. Then let a bot defend only when no other bot is within 3 m of the walker, or raise GUARD_TRIES_TO_CHECK. *Fun: keeps the check honest without crying wolf.*
