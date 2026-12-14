# The coast is dressed on every core (claude/project-thread-thf6kp)

World backlog, "Basics 3: time a whole first landing again on v3 and v4". Builder 3 of a
four-builder round the owner started on Sunday; claim `claim/builder-first-landing` (not the
`builder` claim, which would have stopped the other three). Builders 1 and 2 took the basics
run's hunt and first night; I stayed out of `island_gen.gd`'s `_land3`, which the client's
return-landing item may touch.

**Timed first** (4.3 editor binary, headless, this 4-core box, seed 1126 at 3 km, cold, every
step of `WorldCache.roll()` in its order, then the draw in `_on_world_config`'s order; `tools/time_first_landing.gd`, new, run it
the same way next time):

| step | v3 ms | v4 ms |
|---|---|---|
| layout (`_ensure`) | 170 | 981 |
| `node_spots` | 998 | 1,348 |
| `BeachGen.all` | 136 | 164 |
| `Props.scatter` | 1,497 | 1,875 |
| `FloraParts.spots` | 1,829 | 2,172 |
| **`CoastDress.parts`** | **2,263** | **2,426** |
| `NodeParts.world_layout` | 453 | 425 |
| `FloraParts.world_ranked` | 314 | 383 |
| the chunk plans (nodes, flora, scatter, ruts, walls, country) | 1,135 | 2,031 |
| `WorldSolids.all` | 534 | 918 |
| rolls in all | 9,386 | 12,762 |
| the draw (terrain, props, flora, beach props, ruins, `MoveSolids`) | 671 | 964 |

These are bigger than the earlier notes' numbers for the same steps; this box is slower, so read
them as shares. The coast dressing was the biggest roll on both.

**Where its 2.3 s went:** `cross_section` 1.36 s (2,250 looks, about 47,000 height reads walking
in from 120 m out to the water and 58,000 more up the sand, each with a biome), `coast_at` 0.41 s,
the parts' own heights, roads and rivers the rest. No cheap exact bound for "this probe is still
sea" exists short of the open sea (shape 1.08), and the probes never get that far out, so a
one-thread cut would have meant changing the dressing.

**What changed:** `CoastDress.generate` draws every look's 24 rolls up front in one
`PackedFloat32Array` (the old loop drew them up front per look already, into a float32 array, so
the values are the same), then runs the looks (`_look`, the old loop body word for word) over
`WorkerThreadPool.add_group_task`, `RUN` (48) looks a job, high priority, each job into its own
slot, joined in order. The looks only read the finished layout (`WorldGen._ensure()` is called
before the jobs start); the cache, `parts()`, and the world file are unchanged in shape. The
world file's key hashes `coast_dress.gd`, so each player's file re-rolls once after this lands.

**Result:** `CoastDress.parts` 2,263 to about 1,170-1,370 ms (v3), 2,426 to 1,369 ms (v4); a
whole cold landing about 10.1 s to 8.9 s (v3) and 13.7 s to 12.3 s (v4).

**Only 2x on four cores.** A plain sum in a group task scales 4x here (163 / 150 / 168 ms for 1 /
2 / 4 jobs of the same size each), so the looks are contending, most likely on the shared
refcounts: every `(L.detail as FastNoiseLite)` in `_land3` and every `_L` read is an atomic
increment on one object all threads share. Filed as a follow-up; it would lift every threaded
pass after this one too.

**Held by** `tests/unit/test_world_coast_speed.gd`: a frozen copy of the old one-thread walk,
part for part (layer, transform, colour, order) on the live island (v3, 1126, 3 km) and a v4
(7, 1.5 km), quicker than the old walk, and `parts()` still one roll per world (empty on
Ashgrove). `test_world_coast_dress` unchanged and passing.

**Next self:** `FloraParts.spots` and `Props.scatter` are the biggest rolls left; same trick if
their rolls can be drawn up front.
