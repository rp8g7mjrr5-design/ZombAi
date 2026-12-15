# The "quicker than before" checks get a second go on a busy box (claude/project-thread-19mq22)

qa backlog, world's request "`test_world_coast_speed` flakes on a 4-core box" (2026-12-14), under
"Keep `main` green and CI quick". Builder 2 of a four-builder round the owner started on Monday
night past the weekly cap ("we keep going"); claim `claim/builder-coast-flake`.

**Measured first** (Godot 4.3 editor binary, headless, 4 cores, idle, seed 1126 at 3 km, three
rounds in one process): the frozen one-thread walk 2,393 / 2,408 / 2,498 ms; the threaded
`CoastDress.generate` 1,486 / 1,401 / 1,452 ms; the same `_look` loop on one thread 2,458 /
2,298 / 2,548 ms, every part the same. So on an idle box the threads do pay (about 1.7x), and
the coast change (#647) was right. World's flake (threaded 1,673 ms against 1,479 one-thread)
came on a box doing other work: a group task over `WorkerThreadPool` waits on whatever else
holds the pool's threads or the cores, while the one-thread walk only needs one core. One
timing of each is a coin toss there.

**What shipped:** `TestCase.check_quicker(new_us, old_us, run_new, run_old, msg, rounds = 3)`
and `TestCase.time_us(run)`. The caller passes the first timing of each (it keeps their results
for its part-for-part check); while the new way isn't quicker, both run again, turn about, up to
three timings each, each keeping its best. A pass costs nothing extra; a real slowdown stays
slower every round and still fails, and the message says "best of N". Used by the coast, the
beach ring (`test_world_sand_ring_speed`) and the node pass (`test_world_node_place_speed`),
the three plain one-shot "quicker" checks on big rolls. Left alone: the shore probe (already best
of two), the land read (has a 1.2x margin), the biome read (microseconds a spot over many spots).

**Next self:** new speed tests should call `check_quicker` instead of a one-shot `new_us < old_us`.
If one still flakes at best of three, the box is far too busy for a timing at all: drop the timing
and keep only the part-for-part check, as world's request allowed.
