Done: **Basics 3: every update washes ashore fast** (ws/builder/update-keeps-island)
`WorldCache.key()` holds the world, a hash of the island-rolling scripts (`WorldCache.sources`, followed from the generators by class name and preload) and the engine version; CI bakes it before export. Seed 1126 v3: 7.2 s rolled, 0.35 s from the file.

Follow-ups:
- [ ] Narrow what churns the key: `Palette` (38 commits in the last ~400) and `GameConfig` (19, mostly protocol bumps) are reached by name from the rolling code, so a colour tweak or a protocol bump still rolls every island fresh. Read the colours CoastDress stores at draw time instead of rolling them, or move `WORLD_SEED`/`WORLD_HALF_SIZE` out of `GameConfig`, so those updates keep the file too. Keep `test_every_script_the_rolls_reach_is_hashed` green. *Fun: even a protocol day keeps you on your beach in a second.*
