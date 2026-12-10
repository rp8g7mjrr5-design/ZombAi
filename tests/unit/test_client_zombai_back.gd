extends TestCase
## Client stream: at your back (ZombaiFigures.BACK_ANGLE): one of the dead that comes round
## behind you groans as it gets there, once, so a flanker is heard before it reaches you.

const FWD := Vector3(0, 0, 1)


func test_what_counts_as_your_back() -> void:
	var me := Vector3.ZERO
	check(ZombaiFigures.at_your_back(Vector3(0, 0, -3), me, FWD), "straight behind, close")
	check(ZombaiFigures.at_your_back(Vector3(2, 0, -2.5), me, FWD), "behind your shoulder")
	check(not ZombaiFigures.at_your_back(Vector3(0, 0, 3), me, FWD), "in front: you can see it")
	check(not ZombaiFigures.at_your_back(Vector3(3, 0, 0), me, FWD), "beside you: in the edge of view")
	check(not ZombaiFigures.at_your_back(Vector3(0, 0, -ZombaiFigures.BACK_NEAR - 1.0), me, FWD), "too far to matter yet")
	check(not ZombaiFigures.at_your_back(Vector3(0, 0, -3), Vector3.INF, FWD), "no ear, no cue")


func test_it_cues_once_as_it_comes_round() -> void:
	var f := {}
	check(not ZombaiFigures.back_cue(f, false, "hunt", 0.0), "not behind yet")
	check(ZombaiFigures.back_cue(f, true, "hunt", 0.1), "it came round: cue")
	check(not ZombaiFigures.back_cue(f, true, "hunt", 0.2), "still there: no more")
	check(not ZombaiFigures.back_cue(f, false, "hunt", 0.5), "out of it")
	check(not ZombaiFigures.back_cue(f, true, "hunt", 1.0), "back again too soon: quiet")
	ZombaiFigures.back_cue(f, false, "hunt", 3.0)
	check(ZombaiFigures.back_cue(f, true, "hunt", 3.1), "back again later: cue")
	check(not ZombaiFigures.back_cue({}, true, "wander", 0.0), "a wanderer that hasn't seen you doesn't")


func test_a_walker_coming_round_groans() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([11.0, 0.0, -3.0, 0.0, float(Gloam.STATES.find("hunt")), 0.0, 0.0]), 0.0)
	figs.ear_pos = Vector3.ZERO
	figs.ear_forward = FWD
	for i in 10:
		figs.sync(view, 0.016 * i, 0.016)
	check_eq(int(figs._figs[11].get("back_cues", 0)), 1, "one groan as it got behind you")
	figs.clear()
	figs.free()
