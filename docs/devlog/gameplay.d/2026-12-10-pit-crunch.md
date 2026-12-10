## Stake pit crunch (building lane, 2026-12-10)

A pit that sprang was silent: the walker just went over. Now the client checks every "trip" that s2c_gloam brings (ZombaiView.feed) against the pits in `BuildPieces.placed`. If the walker's server position is over one, `BuiltPieces.pit_sprung` plays the snap (splitting wood, the sound a breaking piece makes) at the pit and throws PIT_SPLINTERS (9) chips in the pit's own colour.

- The pit test moved out of `spring_pits` into `BuildPieces.over_pit(at, rot, spot)`, so the server and the client agree on what counts as over it. `pit_under(pieces, at)` adds a 1.5 m height check, so a walker on a floor above a pit doesn't count.
- It uses the walker's `to` position (where the server has it), not the drawn one, which lags by up to a fifth of a second and could fall short of a 0.8 m half-width.
- A trip from a follow-through haymaker comes through `struck`, not `feed`, so it never crunches. That is right: it wasn't the stakes.
- No bot-test behaviour: the Python bots don't run the client. The server side (`spring_pits`) is unchanged apart from the shared helper and is still covered by test_a_walker_falls_in.

Next: a pit could look sprung (stakes dark and broken) while its walker lies in it. That needs the busy time on the wire.
