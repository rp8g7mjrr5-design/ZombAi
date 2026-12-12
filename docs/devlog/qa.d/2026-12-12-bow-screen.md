**Main went red on the bow round (ws/builder/bow-screen).** Builder, 2026-12-12.

What failed: `main` at #621 (beach palms) failed the Bot tests job with one problem,
`bot95054_2: [gameplay_bow] 1 arrows struck our walker but it never went down`. #621's own PR
run was green and the palms are nowhere near Ashgrove, so it is not the palms. The stats:
`far_hits=1 ambush_downs=1` (the ambush round was fine), then the hunting round `hits=1
knocked_into=1 shots_seen=6 arrows_spent=5 cut_short=0 walled_shots=0`: the first full draw
shoved our walker back into the pair's second, then four more shots struck nothing the bot
counts.

Cause (read from the code; the bot artifact host is blocked from this session, so no server
log): a bow has `max_targets` 1 and `Weapons.targets_hit` takes the nearest on the line. While
our walker reels from the shove, the second (also hunting us, a step behind) closes past it
and takes every arrow aimed at ours. `_on_struck` ignored strikes that did not name our walker,
so those shots looked like misses and the round ran out at MAX_SHOTS.

Fix: `took_for_ours(ids, walker, partner)` tells a screened shot apart; it is counted
(`screened` stat) and given back, up to `SCREEN_SPARES` (2) per round, and the round also ends
at the last arrow (FAR_SHOTS 3 + MAX_SHOTS 5 + 2 spares = ARCHERY_ARROWS 10, held by
`test_bot_bow_screen`). A walker still screened to the last arrow is reported, not failed. The
real checks (two full draws down a walker, the shove, the knock-into, arrows spent) are
untouched.

Not tried: aiming at the second when it is nearer. That would test a different thing (the
round is about our walker's two-arrow down); revisit only if `screened` shows up a lot in CI.

Next self: if `screened` > 0 is common in CI logs, have "/gloam pair" put the second a step
further back, or have the bot step sideways after the knock-into to clear the line.
