# Bot test: the kick bot no longer fails when the crawler's claw beat the wire (2026-12-19)

PR #722 (client, layout check) went red on one bot-test problem unrelated to it:
`bot89272_1: [gameplay_kick] crawler 28 took our jab but the wire never showed it reel`.
Its stats: before=1.32, farthest=1.3, bitten=1, client_kicks=1, too_late=0.

Reading: the crawler's claw went up ("grab") between the last 5 Hz gloam wire and our jab
landing. `Gloam` (crawler branch) only kicks a crawler not already in grab, recover or stagger,
so the jab hit but didn't kick, and the claw came (bitten=1). The behaviour only counted
"too late" when the wire *before* the jab showed the claw, so this one-wire race failed.

Fix: `gameplay_kick` records the crawler's state on the first wire after the jab. If it never
reeled and that first state is grab or recover, it is counted as `clawed_first` (same thing as
too_late, the wire a beat behind) instead of failed. A first wire showing hunt with no reel
still fails, so a kick that really stops working is still caught; the server rule itself stays
held by `test_gameplay_kick`.

Next self: if `clawed_first` shows up often in CI stats, consider having the bot jab only right
after a wire that shows the crawler freshly risen (hunt, far from its claw range).
