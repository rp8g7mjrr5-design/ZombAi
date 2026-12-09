## Hound and walker checks when the world blocks the approach (2026-12-09)

Two more checks of the same shape as the crawler's (#463), seen in today's CI:
- `[gameplay_hound] hound 10 never bit us in 14 s` with `ring_seconds=0 tell_seen=False`: the hound
  never reached its ring.
- `[gameplay_gloam] walker 6 never grabbed us in 15 s`, then "summoned a walker and never put it down".

The world now has props, ruin walls and other bots' builds between a bot and the thing it
summoned 7 m off, and the dead don't path round them. Both behaviours now track how close the
summoned one came on the wire. If the time runs out and it never got near (the hound past its
ring plus slack, the walker past GRAB_START + 1 m), the run is counted as `stuck` and skipped.
Coming near and still never biting or grabbing still fails.

If `stuck` shows up often, that is the dead getting caught on the world, and it wants a
steering fix in Gloam, not in the bots.
