### A bailey beside the motte (ws/builder/motte-bailey)

**Picked** it over a quicker first landing because it has a date: v4 freezes at the 7 January wipe, and
the landing's cuts can come any time.

**Built.** A new v4 site kind, `motte_bailey` (grade 1, radius 15), one for each old motte.
- Its own site, not more pieces on the motte: trees, nodes, walls, guards, loot and the map all keep
  off or read a site's pad already, and the yard can be quiet (grade 1) under a grade 2 keep.
- `IslandGen._place_baileys` runs after the finds, last of all sites. Every other site keeps at least
  70 m from the motte's pad, and the yard reaches 48 m past it, so there is always room and **no other
  site, pad or id moves**. The motte's `rot` does change: its gate now faces the yard.
- Of 24 sides it takes the one that is most level and nearest the mound's own foot in height, dry and
  off the roads. A motte with no such side would stand alone; all five CI seeds have one.
- `_palisade` takes an optional `back_gate`. Rings with one gate are laid out as before.

**Tried**
- The most level side alone: on seeds 1126, 7 and 42 it lay 9 to 12 m under the keep and the climb was over
  1 m a metre. Weighing the climb too (`BAILEY_CLIMB`) brings the rise to 4.0 to 6.7 m and the steepest
  metre to 0.63 m.
- The yard 44 m out: its blend cut into the mound's foot (0.84 m a metre on 1126). 46 m clears it.

**Measured.** `island_budget.gd`, the motte and the bailey on seeds 1126, 7, 42, 2026 and 31337, noon and
night: at most 261 draw calls and 539k triangles. CI's own views pass under 290 and 570k. I did not rerun
every view on every seed.

**Notes to next self**
- Changing `island_gen.gd` rolls the island file once more after the update.
- No new bot behaviour: the yard uses the loot, guards and solids every ruin uses. No bot walks there.
- A fetched-once clone can have an old `origin/main`: fetch before branching. I lost a few minutes to it.
- Shots: `/mnt/project-files/world/motte-bailey/`.
