extends TestCase
## qa: TestCase.check_quicker, the "quicker than the old way" check the world's speed tests use.
## A first timing lost to a busy box gets another round; a real slowdown still fails.


func test_a_busy_first_timing_gets_another_round() -> void:
	var probe := TestCase.new()
	var runs := {"new": 0, "old": 0}
	var run_new := func() -> void:
		runs.new += 1
	var run_old := func() -> void:
		runs.old += 1
		OS.delay_usec(3000)
	# The first timing says the new way took 9 ms against 1 ms (a busy box); run again, it wins.
	probe.check_quicker(9000, 1000, run_new, run_old, "quicker")
	check(probe.failures.is_empty(), "a lost first timing that wins its retry passes %s" % [probe.failures])
	check_eq(runs.new, 1, "the new way ran once more")
	check_eq(runs.old, 1, "the old way ran once more")


func test_a_first_win_runs_nothing_more() -> void:
	var probe := TestCase.new()
	var ran := [0]
	var run := func() -> void:
		ran[0] += 1
	probe.check_quicker(1000, 9000, run, run, "quicker")
	check(probe.failures.is_empty(), "a first win passes")
	check_eq(ran[0], 0, "nothing is timed again")


func test_a_real_slowdown_still_fails_after_three() -> void:
	var probe := TestCase.new()
	var runs := {"new": 0, "old": 0}
	var run_new := func() -> void:
		runs.new += 1
		OS.delay_usec(4000)
	var run_old := func() -> void:
		runs.old += 1
	probe.check_quicker(4000, 10, run_new, run_old, "quicker")
	check_eq(probe.failures.size(), 1, "a way slower every round fails")
	check_eq(runs.new, 2, "two more timings of the new way (best of three)")
	check(probe.failures.size() == 1 and probe.failures[0].contains("best of 3"), "the message says how many rounds %s" % [probe.failures])


func test_time_us_times_the_call() -> void:
	var took := time_us(func() -> void: OS.delay_usec(2000))
	check(took >= 2000, "a 2 ms call takes at least 2 ms (%d us)" % took)


func test_slack_lets_busy_cores_tie_but_not_a_real_slowdown() -> void:
	var nothing := func() -> void:
		pass
	var probe := TestCase.new()
	# Threads on busy cores: 1100 against 1000 every round, a tenth slower.
	probe.check_quicker(1100, 1000, func() -> void: OS.delay_usec(1100), func() -> void: OS.delay_usec(900), "quicker", 3, 1.25)
	check(probe.failures.is_empty(), "inside a quarter's slack passes %s" % [probe.failures])
	probe = TestCase.new()
	probe.check_quicker(4000, 10, func() -> void: OS.delay_usec(4000), nothing, "quicker", 3, 1.25)
	check_eq(probe.failures.size(), 1, "far slower still fails with slack")
	check(probe.failures.size() == 1 and probe.failures[0].contains("25% slack"), "and says so %s" % [probe.failures])
