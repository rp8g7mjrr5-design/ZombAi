extends TestCase
## World stream, basics 3 (fast to load): the forest's and the flora's tries run side by side on
## the worker threads (TryRuns), a batch at a time, and are kept in order. Nothing may move: the
## same trees, rocks, birches, boulders and flowers, in the same order, as one thread walking
## every try (TryRuns.SIDE_BY_SIDE false), on Ashgrove, a v3 and a v4 island; and the forest and
## flora tests' frozen copies of the old loops still hold. Puts the world back to Ashgrove.


func _rolls() -> Array:
	ForestScatter._cache_key = []
	FloraSpots._spots = []
	var forest := ForestScatter.scatter()
	return [forest, FloraSpots.generate()]


func test_side_by_side_grows_what_one_thread_grows() -> void:
	for cfg in [[WorldDefaults.WORLD_SEED, WorldGen.ASHGROVE_SIZE, WorldGen.ASHGROVE], [1126, 1500.0, WorldGen.ISLAND_HILLS], [1126, 2000.0, WorldGen.ISLAND_FINDS], [7, 1500.0, WorldGen.ISLAND_FINDS]]:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var label := "v%d seed %d at %d m" % [cfg[2], cfg[0], cfg[1]]
		TryRuns.SIDE_BY_SIDE = false
		var one := _rolls()
		TryRuns.SIDE_BY_SIDE = true
		var many := _rolls()
		check(one[0].size() > 0 and one[1].size() > 0, "%s: a forest and flora grow (%d, %d)" % [label, one[0].size(), one[1].size()])
		check_eq(many[0], one[0], "%s: the same forest, tree for tree" % label)
		check_eq(many[1], one[1], "%s: the same flora, spot for spot" % label)
	TryRuns.SIDE_BY_SIDE = true
	ForestScatter._cache_key = []
	FloraSpots._spots = []
	WorldGen.reset()


func test_each_answers_in_order() -> void:
	for n in [0, 1, TryRuns.RUN, TryRuns.RUN + 1, 1000]:
		var got := TryRuns.each(n, func(i: int) -> int: return i * i)
		check_eq(got.size(), n, "%d tries, %d answers" % [n, n])
		var wrong := 0
		for i in n:
			if got[i] != i * i:
				wrong += 1
		check_eq(wrong, 0, "%d tries: every answer in its try's slot" % n)


func test_a_batch_never_runs_past_the_tries_left() -> void:
	check_eq(TryRuns.batch(9000, 0, 0, 90000), TryRuns.FIRST, "the first batch")
	check_eq(TryRuns.batch(9000, 0, 0, 100), 100, "never more than the tries left")
	check_eq(TryRuns.batch(1, 0, 4096, 5), 5, "nothing kept yet: still only the tries left")
	# 1,000 more to keep at one kept in four: about 4,400 tries, plus a job's worth.
	var n := TryRuns.batch(1000, 500, 2000, 90000)
	check(n >= 4400 + TryRuns.RUN and n <= 4401 + TryRuns.RUN, "sized from the tries so far (%d)" % n)
	check_eq(TryRuns.batch(9000, 1, 8000, 900000), TryRuns.MOST, "never more than MOST")
	n = TryRuns.batch(1, 9000, 9000, 900000)
	check(n >= TryRuns.RUN and n <= TryRuns.RUN + 2, "one more to keep: a job's worth (%d)" % n)
