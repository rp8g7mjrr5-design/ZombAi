Done: owner playtest 2026-12-15, "I shouldn't be able to search for crates through walls" (claude/project-thread-l2g8aj)
Searching and opening your chest now need a clear line (ReachSight); slumped townhouse floors no longer fill the room.

Follow-ups:
- [ ] `test_gameplay_ruin_walls._unreachable`: its 0.3 m, 4-neighbour flood misses doors that are narrow or at an angle to the grid, so it only passed by reaching through walls. Check the log huts' doors and the five seed 1126 spots in the devlog note in game, then make the flood finer near walls and add the line-of-sight check to it.
