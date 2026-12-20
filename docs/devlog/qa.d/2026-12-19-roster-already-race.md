# Bot test: "already in Spawn Meadow" is judged on the next snapshot (2026-12-19)

PR #722 (client, layout check) went red a third time on something it doesn't touch: the image
test's `imgbot_1: [gameplay_roster_v5] told we're in Spawn Meadow 48.7 m from spawn`. The same
line was seen once before (2026-12-15, 47.9 m) and listed under "seen once, watch for repeats".
Its second bot passed; main's last six CI runs are green.

Reading: the server judges `UNSTUCK_NEAR` from where *it* has us when `c2s_unstuck` lands
(`Server.unstuck_request`), the behaviour from `bot.my_pos`, the last snapshot it had. Two
sightings at ~48 m, both on the Ashgrove image container, say the server had already moved us
near spawn (a death and respawn, most likely; no bot dev command teleports) before the bot's
snapshot caught up. Not proven: no server log from the container in the CI output names it.

Fix: a far "already" no longer fails at once. `_already_far` holds it, and the first snapshot
after the answer judges it (`already_was_wrong(asked_far, now)`): still out of the meadow then,
the server really was wrong and it fails as before, once. The distance now comes from
`WorldGen.spawn_point()` (what the server uses) rather than `GameConfig.SPAWN_POINT`, which is
only right on Ashgrove; the "said ok" check after a trip home uses it too.
Unit test: `test_bot_roster_unstuck.gd`.

Next self: if a "(… m on the next snapshot)" failure ever shows up, the server's answer really
is wrong; look at `unstuck_request`'s `pos` versus the snapshot's.
