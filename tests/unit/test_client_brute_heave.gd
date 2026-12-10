extends TestCase
## Client stream: a standing brute heaves like a bellows (ZombaiBody._heave).


func _chest_x(t: float, speed: float) -> float:
	return (ZombaiBody.lumber(0.3, speed, t).Chest as Vector3).x


func test_standing_its_chest_heaves_in_and_out() -> void:
	var lo := INF
	var hi := -INF
	for i in 80:
		var x := _chest_x(i * 0.05, 0.0)
		lo = minf(lo, x)
		hi = maxf(hi, x)
	check(hi - lo > 0.1, "a deep breath, not a flutter (%.3f)" % (hi - lo))


func test_the_breath_in_lifts_the_head_and_spreads_the_shoulders() -> void:
	var inn := PI * 0.5 / ZombaiBody.HEAVE_RATE # sin = 1
	var out := PI * 1.5 / ZombaiBody.HEAVE_RATE # sin = -1
	var a := ZombaiBody.lumber(0.3, 0.0, inn)
	var b := ZombaiBody.lumber(0.3, 0.0, out)
	check((a.Head as Vector3).x < (b.Head as Vector3).x - 0.1, "the head comes up as it breathes in")
	check(absf((a.LeftUpperArm as Vector3).z) > absf((b.LeftUpperArm as Vector3).z), "the shoulders spread")
	check((a.root_pos as Vector3).y > (b.root_pos as Vector3).y, "it rises a little")


func test_walking_it_does_not_heave() -> void:
	var a := _chest_x(PI * 0.5 / ZombaiBody.HEAVE_RATE, 1.2)
	var b := _chest_x(PI * 1.5 / ZombaiBody.HEAVE_RATE, 1.2)
	check_near(a, b, 0.03, "on the move its breath is lost in the stride")
