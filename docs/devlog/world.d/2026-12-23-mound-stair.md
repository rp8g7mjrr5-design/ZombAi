### A timber stair up the mound (ws/builder/mound-stair)

**Picked** it over a quicker first landing because v4 freezes at the 7 January wipe; it was the bailey's
one follow-up with a date.

**Built.** A `mound_stair` piece in the bailey's layout, from its back gate to the motte's gate (22 m).
- Every part follows the ground, and you still walk on the ground, not on the treads. No new floors for
  bodies, so the server's movement is unchanged. Posts are solid; the rope and the treads are not
  (`RUIN_GIVES`, `FLAT_PARTS`), so you can step off sideways between two posts.
- The stair leaves the yard's pad, so a plan can now name a `reach` for its bare ground (`is_bare`).
- Neither pad kept the scenery off the middle of the climb. `WorldGen.clear_sites()` is the ruin sites
  plus v4's `clearings`; the forest, flora, field walls and nodes keep off that list. v3 is unchanged.
  This shifts v4's trees and nodes a little on every seed, which is fine until the wipe.

**Tried**
- Laying the treads on `Terrain.height`: half of them sank into the hillside. The drawn ground is flat
  triangles on a 4 m grid (`TerrainMesh.CELL`) and lies off the smooth ground on a round slope.
  `RuinParts._drawn_ground` reads that grid, and the stair takes the higher of the two. The cost is
  treads up to 0.36 m over the ground you walk on (seeds 1126, 7, 42), so feet sink into some of them.

**Measured.** `island_budget.gd`, the motte and the bailey on all five CI seeds, noon and night: at most
261 draw calls and 543k triangles. It adds no draw call of its own (every layer was already there).
All unit tests pass locally. I did not run the bot test locally; CI does.

**Notes to next self**
- Five reference tests (the forest, flora, field walls and node rolls) now read `clear_sites()` too, since
  they replay the same roll.
- `git checkout -b ... origin/main` gave me an old `main` again: fetch first and use `FETCH_HEAD`.
- Shots: `/mnt/project-files/world/mound-stair/`.
