# Bots and the store check know what is built (2026-12-09)

Main's bot test flagged a pair bot standing on the build bot's foundation. There were 150
"desync: peer at height 2.665 but terrain says 2.24" lines, plus a persistence mismatch (saved
at 2.24, last seen at 2.66). In #412, `bot.gd`'s desync check started using
`MoveSolids.off_ground`, which stands a body on a built top. Only the bots running
`gameplay_build` ever published `BuildPieces.placed`, though, so every other bot process (the
pairs, the probe) saw no foundation and flagged anyone on it. `bot.gd` now publishes every
s2c_pieces itself. `verify_store.gd` loads characters without loading what was built, so
`CharacterData.normalize` settles someone last seen on a foundation onto the ground under the
same spot. It now accepts the same flat spot on the ground when the bot was last above it by
no more than a foundation's legs plus a storey, and logs it.
