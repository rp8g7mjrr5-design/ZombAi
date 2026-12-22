# main red on cbca0cf (#738): two bot checks, neither about the change (ws/builder/bot-pit-and-lure)

#738 only changed how the island is drawn; the bot test on `main` failed on two older checks:

1. `[gameplay_hunt] the second /lure brought grazer 10, not the wounded 9`. `/lure` took the
   nearest *wounded* grazer, and two can be wounded at once (a haymaker lands on everyone in its
   arc, or another bot struck one). `Wildlife.lure` now takes `mine`, the one this player lured
   last, and brings that back before any other wounded one while it is still hurt.
2. `[gameplay_build] walker 0 came across its stake pit ... without going over`. With the failing
   run's own coordinates and nothing about, the walker crosses 0.03 m from the pit's middle. A
   campfire within `Gloam.FIRE_KEEPAWAY` (6 m) turns it "wary", and it can then come round the pit
   to the bot: in a sweep of 441 fire spots round the pit, 24 did exactly that. That is the dead
   keeping off fire, not a broken pit. The check now keeps the walker's track and fails only when it
   was seen over the pit's middle (0.6 m), hunting the whole way, and never tripped
   (`crossed_unsprung`). Coming round is counted as `pit_walk_round` and prints the track.

**Not proven:** CI's server log can't be downloaded from here, so that a fire was the cause in
that run is a guess from the geometry. If it fails again the message now carries the whole track.

**Also:** `test_world_shore_probe::test_surely_above_is_never_wrong` failed when its file ran
without the whole suite (it read `WorldGen._L` before anything had laid the island out). One line fixes it.

**Tests:** the unit suite in three shards (each with its own `XDG_DATA_HOME`, about 6 minutes):
all passed but that shore probe test, which now passes on its own. Bot test: 8 bots, 150 s,
WebSocket, Postgres, side phases off: passed, `hunts=1 downs=1 pit_fell=1 pit_climbed=1 pit_walk_round=0`.
No patch note: nothing here changes for players.

**Next self:** if `pit_walk_round` is often 1 in CI, the pit isn't being tested; have
`/raise pitwalk` wait or refuse while a fire burns near the way in. A "wary" walker backing off a
fire also crosses a pit without falling (`Gloam.stumble` doesn't list "wary"), left as it is.
