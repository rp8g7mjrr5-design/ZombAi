extends TestCase
## The bot test's flaky checks made steady (qa, 2026-12-14): the sprinter's speed is read at its
## fastest stretch of the wire, not averaged over every moment something held it up.

const Sprinter := preload("res://tests/bot_test/behaviours/gameplay_sprinter.gd")


func test_peak_speed_is_a_full_stride() -> void:
	# A sprinter seen every 0.2 s: held still for a second (a stumble), then 5 m/s.
	var track: Array = []
	var t := 0.0
	var x := 0.0
	for i in 5:
		track.append([t, Vector2(x, 0.0)])
		t += 0.2
	var best := 0.0
	for i in 6:
		x += Gloam.SPRINTER_SPEED * 0.2
		track.append([t, Vector2(x, 0.0)])
		best = maxf(best, Sprinter.peak_over(track, Sprinter.PEAK_WINDOW))
		t += 0.2
	check_near(best, Gloam.SPRINTER_SPEED, 0.01, "its full stride once a window of it is on the wire")
	check(best > Gloam.NIGHT_SPEED, "faster than a walker even though the average over the hold isn't")


func test_peak_needs_a_whole_window() -> void:
	var track: Array = [[0.0, Vector2.ZERO], [0.2, Vector2(1.0, 0.0)]]
	check_eq(Sprinter.peak_over(track, Sprinter.PEAK_WINDOW), 0.0, "two sends 0.2 s apart are no reading")
	check_eq(Sprinter.peak_over([], Sprinter.PEAK_WINDOW), 0.0, "nothing seen, no reading")
