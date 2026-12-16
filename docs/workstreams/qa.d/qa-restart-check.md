Done (part): "Hard rules 1 and 6, the rest: a real restart and a wipe in the middle", the restart half (claude/project-thread-l6rtmv)
After the main server stops, the bot test starts a fresh server on the same store; every main bot logs back in and must come back where it was saved with its pack and see every saved bench and built piece, the bench bot opens its chest, and the store reads the same before and after.

Follow-ups:
- [ ] **Hard rules 1 and 6, the wipe in the middle** (the other half): drive one monthly wipe in the bot test with a test clock (`--wipe=monthly` on an island spec, `AIMMO_CLOCK_OFFSET` just before `wipes_at`): everyone online is saved and sent off with the wipe line, the old world's rows stay in the store, the new world loads none of them, and a bot logging back in washes up on the new island with its character archived (`wipe_archive`).
- [ ] The restart's chest check is counted, not failed, when the bench bot can't reach its chest in a straight walk (it ends the main run on its bedroll after the knock-down). If `chest=walk_cut` or `out_of_reach` shows up most runs, give the walk the island sack bot's detours.
