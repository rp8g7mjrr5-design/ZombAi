Item: "A pack move lost over a reconnect?" (qa backlog, integrator 2026-12-04), from #319's first CI run: `bot55417_7: [gameplay_pack_grid] moved pine_wood to (9, 4) but after the reconnect it isn't there`.

Verdict: the bot checked too much; no move was lost (hard rule 1 holds).

- Server side is sound. `pack_move` writes `ch.pack` in memory at once; `_on_peer_disconnected` saves the whole character (pack_layout with it, one UPDATE in `pg_store.gd`) synchronously before the session goes; a second login on the same name is turned away while the first is online, so a reconnect can't load the row before the logout's save.
- The bot side was wrong. `PackGrid.layout` keeps places only for stacks that exist (`places_of` saves only placed stacks). When a stack is used up (a craft takes all the pine wood) its place goes with it, and wood gathered later starts a fresh stack 0 top-left. The bot still remembered "pine_wood#0 at (9, 4)" and only asked "does the pack hold any pine wood?" on reconnect. bot_7 was the one bot with 2 finished gather-craft loops in that run, which fits.
- Fix (`tests/bot_test/behaviours/gameplay_pack_grid.gd`): a static `has_stack(inv, item, index)`; every s2c_inventory that no longer makes the kept stack drops the kept move (new stat `kept_gone`), and the reconnect check asks for that exact stack, not just any of the item. A stack that lived through the reconnect and moved is still a failure. Unit test `test_qa_pack_kept_check.gd` (3 tests: has_stack, used up and regrown is let go, a kept stack is still checked).
- Gap I left: a stack used up and regrown entirely between the bot's last s2c_inventory and its disconnect would still trip the check. It needs a server change in the same final tick; not worth more code unless it shows up.

Design question I did not change: should a stack's spot be remembered after it's used up, so new wood goes back where you keep wood? That's a player-facing feature (a "slot memory"), not a fix; added as a gameplay follow-up idea only in the backlog note.

#319's red run was this flake; I re-ran its failed job rather than touch its diff. No changelog fragment: nothing players see changed.
