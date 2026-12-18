class_name TryRuns
## A scatter's tries worked side by side on the worker threads, the result unchanged (Basics 3:
## a first landing rolled the forest and the flora one try at a time, about 3 s of a 3 km
## island's 9 s on one core).
##
## A scatter here is a loop that draws all of a try's rolls up front, runs pure looks at the
## finished world (heights, biomes, roads, nodes) that may turn the try down, and keeps what
## is left until it has enough or runs out of tries. The rolls are drawn on the calling thread in
## the old order, a batch of tries at a time; the looks of a batch run on the worker threads, each
## try into its own slot; then the caller walks the slots in order, as the old loop walked the
## tries, and stops where it stopped. Whatever a try's keeping depends on that came before it (a
## flora spot keeping off the spots already placed) stays in that walk, on the calling thread.
## So the same tries are kept, in the same order (test_world_try_runs and the scatters' frozen
## copies hold it).

const RUN := 64 ## tries a worker-thread job looks at
const FIRST := 1024 ## tries in a scatter's first batch
const MOST := 8192 ## the most in one batch
static var SIDE_BY_SIDE := true ## false works every try on the calling thread (tests, timing)


## Fills every lazily built thing a scatter's looks read, on this thread, so the looks only read
## from then on (the layout, the resource nodes and their grid, the island's coast floor).
static func warm() -> void:
	WorldGen._ensure()
	Terrain.height(0.0, 0.0) # Ashgrove's noises are made on first use
	ResourceNodes.all()
	WorldGen.warm_reads()


## How many tries the next batch should hold: `FIRST` to begin with, then as many as the tries so
## far say it takes to keep `left` more, with a tenth to spare, so the last batch looks at few
## tries past the one the old loop stopped on. Never more than `room` (the tries left).
static func batch(left: int, kept: int, tried: int, room: int) -> int:
	var n := FIRST
	if kept > 0:
		n = int(ceil(float(left) * float(tried) / float(kept) * 1.1)) + RUN
	return clampi(n, mini(RUN, room), mini(MOST, room))


## Calls `look.call(i)` for every i in [0, n) spread over the worker threads and returns what
## each call returned, in i's order. `look` must only read.
static func each(n: int, look: Callable) -> Array:
	var out: Array = []
	out.resize(n)
	if n <= 0:
		return out
	var jobs := ceili(float(n) / RUN)
	var work := func(k: int) -> void:
		for i in range(k * RUN, mini((k + 1) * RUN, n)):
			out[i] = look.call(i)
	if jobs == 1 or not SIDE_BY_SIDE:
		for k in jobs:
			work.call(k)
		return out
	var task := WorkerThreadPool.add_group_task(work, jobs, -1, true, "scatter tries")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out
