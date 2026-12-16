extends TestCase
## Momentum (2026-12-16): the move you hold is eased in and out, on the client, before it is
## predicted and sent.


func _run(from: Vector2, to: Vector2, seconds: float, dt: float = 1.0 / 60.0) -> Vector2:
	var m := from
	var t := 0.0
	while t < seconds - 0.0001:
		m = Momentum.toward(m, to, dt)
		t += dt
	return m


func test_builds_to_a_run_over_a_quarter_second() -> void:
	var ahead := Vector2(0, 1)
	var first := Momentum.toward(Vector2.ZERO, ahead, 1.0 / 60.0)
	check(first.length() > 0.0, "moving the first frame: the press still answers at once")
	check(first.length() < 0.2, "but not at a run")
	check(_run(Vector2.ZERO, ahead, 0.1).length() < 0.6, "still building after a tenth of a second")
	check_near(_run(Vector2.ZERO, ahead, 0.26).length(), 1.0, 0.01, "at a run after a quarter second")


func test_stops_a_little_quicker_than_it_starts() -> void:
	var stop_t := 0.0
	var m := Vector2(0, 1)
	while m != Vector2.ZERO and stop_t < 2.0:
		m = Momentum.toward(m, Vector2.ZERO, 1.0 / 60.0)
		stop_t += 1.0 / 60.0
	check(m == Vector2.ZERO, "comes to rest exactly (sends a zero move)")
	check(stop_t > 0.1 and stop_t < 0.25, "a short slide to a stop: %.2f s" % stop_t)
	check(Momentum.DECEL > Momentum.ACCEL, "slowing is quicker than building up")


func test_a_reversal_swings_through_slow() -> void:
	var mid := _run(Vector2(0, 1), Vector2(0, -1), 0.12)
	check(mid.length() < 0.5, "turning round, you slow before you go the other way")
	check_near(_run(Vector2(0, 1), Vector2(0, -1), 0.5).y, -1.0, 0.01, "and get there")


func test_never_more_than_asked_and_bad_input_is_nothing() -> void:
	var m := _run(Vector2.ZERO, Vector2(3, 4), 1.0)
	check(m.length() <= 1.0001, "never past a full move")
	check_eq(Momentum.toward(Vector2(0.5, 0), Vector2(NAN, 0), 0.016).x < 0.5, true, "a bad target eases to rest")
	check_eq(Momentum.toward(Vector2(0.5, 0), Vector2(0, 1), -1.0), Vector2(0.5, 0), "no time, no change")
