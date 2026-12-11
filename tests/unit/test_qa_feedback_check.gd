extends TestCase
## The client smoke test's feedback check (tests/client_smoke/feedback_check.gd): every gather
## and craft must answer the press within 100 ms, plus the frames any client needs to draw it.

const Feedback := preload("res://tests/client_smoke/feedback_check.gd")
const NEEDED := ["gather press -> bar (ash)", "craft press -> crafted toast"]


func _s(what: String, ms: float, frames: int = 1) -> Dictionary:
	return {"what": what, "ms": ms, "frames": frames}


func test_median() -> void:
	check_eq(Feedback.median([]), 0.0, "no frames")
	check_eq(Feedback.median([130.0, 10.0, 99.0]), 99.0, "odd count")
	check_eq(Feedback.median([10.0, 20.0, 30.0, 40.0]), 25.0, "even count")


func test_limit_is_budget_plus_two_frames() -> void:
	check_near(Feedback.limit_ms(100.0, 16.7), 133.4, 0.01, "60 fps: 100 ms plus two frames")
	check_near(Feedback.limit_ms(100.0, 130.0), 360.0, 0.01, "CI draws in software: two slow frames")
	check_near(Feedback.limit_ms(100.0, 0.0), 100.0, 0.01, "no frames measured: the bare budget")


func test_real_ci_run_passes() -> void:
	# Measured on 2026-11-23 from a local software-rendered run (median frame 134 ms).
	var run := [_s(NEEDED[0], 238.0, 1), _s("bar full -> haul toast (ash)", 0.0, 0),
		_s("bench press -> window", 144.0, 0), _s("craft press -> working", 1.0, 0), _s(NEEDED[1], 141.0, 1)]
	check_eq(Feedback.verdict(run, 100.0, 134.0, NEEDED).size(), 0, "today's client passes")


func test_catches_slow_and_missing_feedback() -> void:
	var slow := Feedback.verdict([_s(NEEDED[0], 180.0), _s(NEEDED[1], 20.0)], 100.0, 16.7, NEEDED)
	check_eq(slow.size(), 1, "180 ms at 60 fps is too slow")
	check(slow[0].contains("180 ms"), "the problem names the time: %s" % slow[0])
	var never := Feedback.verdict([_s(NEEDED[0], -1.0), _s(NEEDED[1], 20.0)], 100.0, 16.7, NEEDED)
	check(never.size() == 1 and never[0].contains("nothing happened"), "no feedback at all fails")
	var frames := Feedback.verdict([_s(NEEDED[0], 60.0, 4), _s(NEEDED[1], 20.0)], 100.0, 10.0, NEEDED)
	check(frames.size() == 1 and frames[0].contains("4 frames"), "fast frames but a late answer still fails")
	var missing := Feedback.verdict([_s(NEEDED[0], 20.0)], 100.0, 16.7, NEEDED)
	check(missing.size() == 1 and missing[0].contains("never measured"), "a feedback kind that was never tried fails")


func test_a_slow_frame_on_the_runner_is_not_the_clients_fault() -> void:
	# main on 2026-12-06: the pine press answered on the very next frame, but that frame took
	# about 633 ms on a runner whose median frame was 260 ms (limit 621): a hitch, not a wait.
	var hitch := {"what": NEEDED[0], "ms": 633.0, "frames": 1, "frame": 640.0}
	check_eq(Feedback.verdict([hitch, _s(NEEDED[1], 279.0)], 100.0, 260.4, NEEDED).size(), 0,
		"one slow frame within the frame cap passes")
	check_near(Feedback.frame_for(260.4, 640.0), 260.4 * Feedback.SLOW_FRAME_SLACK, 0.01, "held to at most 1.5 medians")
	check_near(Feedback.frame_for(260.4, 100.0), 260.4, 0.01, "a fast frame never tightens the median")
	check_near(Feedback.frame_for(16.7, 0.0), 16.7, 0.01, "an answer on the press frame: the median")
	# A press that stalls a 60 fps client for 300 ms in one frame still fails: the slack is capped.
	var stall := {"what": NEEDED[0], "ms": 300.0, "frames": 1, "frame": 300.0}
	var out := Feedback.verdict([stall, _s(NEEDED[1], 20.0)], 100.0, 16.7, NEEDED)
	check(out.size() == 1 and out[0].contains("300 ms"), "a long stall on a fast machine still fails: %s" % [out])


func test_a_slow_press_frame_is_the_runners_too() -> void:
	# main on 2026-12-11 (run 48709165497): the craft window opened on the press frame itself
	# (0 frames after), but that one frame took 648 ms on a runner whose median was 262 ms.
	# The press frame now counts as the sample's own frame, so it is held to 1.5 medians.
	var window := {"what": "bench press -> window", "ms": 648.0, "frames": 0, "frame": 648.0}
	check_eq(Feedback.verdict([window, _s(NEEDED[0], 491.0), _s(NEEDED[1], 331.0)], 100.0, 262.0, NEEDED).size(), 0,
		"one slow press frame passes")
	# The same sample before the fix (press frame not counted) is what failed on main.
	var uncounted := {"what": "bench press -> window", "ms": 648.0, "frames": 0, "frame": 0.0}
	check_eq(Feedback.verdict([uncounted, _s(NEEDED[0], 491.0), _s(NEEDED[1], 331.0)], 100.0, 262.0, NEEDED).size(), 1,
		"held to the median, it failed")
	# A real slow window still fails: opening it stalls a 60 fps client for 250 ms in one frame.
	var stall := {"what": "bench press -> window", "ms": 250.0, "frames": 0, "frame": 250.0}
	var out := Feedback.verdict([stall, _s(NEEDED[0], 20.0), _s(NEEDED[1], 20.0)], 100.0, 16.7, NEEDED)
	check(out.size() == 1 and out[0].contains("250 ms"), "a window that stalls a fast client still fails: %s" % [out])
	# And on the slow runner, a window that takes more than 1.5 medians past two frames fails too.
	var hang := {"what": "bench press -> window", "ms": 1200.0, "frames": 0, "frame": 1200.0}
	check_eq(Feedback.verdict([hang, _s(NEEDED[0], 491.0), _s(NEEDED[1], 331.0)], 100.0, 262.0, NEEDED).size(), 1,
		"a 1.2 s window on the runner still fails")


func test_report() -> void:
	var r: Dictionary = Feedback.report([_s(NEEDED[0], 50.0), _s(NEEDED[0], 70.0)], 100.0, 20.0, [])
	check_eq(r.ok, true, "no problems is ok")
	check_eq(float(r.worst_ms[NEEDED[0]]), 70.0, "worst per kind")
	check_eq(float(r.limit_ms), 140.0, "limit in the report")
	check_eq(int(r.max_frames), Feedback.MAX_FRAMES, "frame cap in the report")
