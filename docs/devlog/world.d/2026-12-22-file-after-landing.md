### The island file is written after you land (ws/builder/world-file-after-landing)

**Picked** "v4 ready to freeze, the landing times" (dated, 7 January), then the biggest whole step
that could move off a first landing's wait without touching `client.gd` (both of the owner's open
PRs change it).

**Cold first landings, five seeds** (v4, 3 km, release template, one at a time on an idle 4-core
box, before this change and without the file's save, which the tool did not time):

| Seed | Roll | Draw | Landing |
|---|---|---|---|
| 1126 | 4.42 s | 0.30 s | 4.72 s |
| 7 | 4.58 s | 0.31 s | 4.89 s |
| 42 | 5.18 s | 0.43 s | 5.62 s |
| 2026 | 5.17 s | 0.30 s | 5.47 s |
| 31337 | 4.82 s | 0.41 s | 5.22 s |

No seed is far slower than 1126 (42 is worst, 19%). One run each, and 1126's own roll varied from
3.9 to 5.5 s over later runs, so the order of the seeds means little.

**Render budget, five seeds at the final piece sizes** (`island_budget.gd`, every view, noon and
night, 674 frames): triangles at most 498k, all under 600k. Draw calls are **not** all under 300, as
#735's nine views suggested. Four frames are over: seed 2026 lone grave noon 313, seed 1126 ford
night 311 and noon 303, tannery noon 302. Worst elsewhere: 7 297, 31337 293, 42 288.

**Found:** `WorldCache.warm()` saved the island file before letting you ashore, about 0.35 to 0.8 s
of a first landing that `time_first_landing.gd` never timed. Packing the node layout alone was
about 0.18 s.

**Built:** `warm()` calls `save_later()`: a byte copy of most pieces is taken at once, and a
low-priority thread packs the three slowest (coast, node layout, ranked flowers), compresses and
writes. Those three are held by reference; nothing writes to a plain roll after it is laid out. If
that ever changes, copy them first. `finish_save()` waits for the thread before the next save or
read and when the window closes (checked: quitting on the frame after `warm()` keeps the file).

**Measured** (seed 1126, release template, baked id, three pairs, alternating): save plus draw 798,
970, 640 ms before; 493, 533, 480 ms after. About 0.3 s at the median. The file is identical, byte
for byte. The thread ran about 0.17 s past the end of the draw.

**Notes to next self**
- About 0.33 s of the save is still on the wait. About 0.22 s of that is `MoveSolids.world_plan`,
  most of which `MoveSolids.ensure` would work out anyway (it drops from about 0.2 s to 0.03 s
  after it). `WorldSolids.packed` is 0.05 to 0.09 s: it reads statics, so it needs a pure `pack` first.
- `WorldCache` is not in the island file's key: nobody's island is rolled again for this.
- `time_first_landing.gd` now has a `WorldCache.save_later` line, less the source hash a release
  reads baked. Its landing total is not comparable with the table above, which lacks the save.
- The unit runner has no main loop (`Engine.get_main_loop()` is null in `_init`), so the test emits
  the closing signal on a plain node.
