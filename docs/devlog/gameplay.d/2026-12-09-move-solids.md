## Building 1: movement solids (2026-12-09)

- New shared `MoveSolids`: boxes standing on the ground (a turned rectangle from above, a foot and a top). Bodies are upright cylinders (0.35 m, 1.8 m tall). `push_out(p, radius)` moves a body the least way clear of every box it overlaps, up to 3 passes for a corner. Walking into one slides along its face.
- Today's solids are the workbenches: the spawn one (`Crafting.workbench_pos`, turned to face spawn exactly as `Workbench.spot` does) and every `Benches.placed`. The box is the drawn top (`Workbench.TOP_LENGTH` x `TOP_DEPTH`, `TOP_HEIGHT` high; a unit test pins the numbers to Workbench's). The chopping block and logs stay walk-over clutter.
- Wired in at three places: `Movement.step` (players, on the server and in the client's prediction alike), `Dodge.advance` (a roll stops at one) and `Gloam._place` (walkers and sprinters, every way they move). Standing still inside one (a bench set down on you) steps you out.
- No wire change. Both sides build the same list from what they already know (`Benches.placed` is the server state there and the last s2c_benches here). The set is rebuilt only when `Benches.placed` is replaced (`Benches.publish` assigns a new array) or the world changes. Queries read one cell of an 8 m grid: about 1 to 2 us away from a bench.
- A body whose feet are above a box's top isn't pushed, so roofs and floors can be stood on later.
- Building 3's pieces go in the same list (one `_all` entry each, from the same part sizes the client draws). Walkers bashing what blocks them is Building 5.
- Bot test: `gameplay_move_solids` checks every snapshot position on every bot is outside every bench (two snapshots' grace), and one bot (*_3) walks at the spawn bench and round it (walked_round).
