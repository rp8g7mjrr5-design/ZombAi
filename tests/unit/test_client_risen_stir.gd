extends TestCase
## Client stream: the risen dead (Gloam.get_up: the battlefield's fallen, the lime pit's dead)
## come into view already lying. Watched on a real client at night (v4, 1126): the first frame
## shows them down, not a stander snapping flat. Their unseen fall makes no thud; they stir with
## one low groan as they start to get up (ZombaiFigures.seen_lying, STIR_PITCH).



func _wire(id: int, st: String, left: float) -> PackedFloat32Array:
	return PackedFloat32Array([float(id), 0.0, 4.0, 0.0, float(Gloam.STATES.find(st)), left, 0.0])


func test_what_counts_as_seen_lying() -> void:
	check(ZombaiFigures.seen_lying("trip", Gloam.TRIP_FALL + 0.1), "down on the ground")
	check(ZombaiFigures.seen_lying("trip", Gloam.TRIP_FALL + Gloam.TRIP_LIE - Gloam.LINE_LIE), "as get_up puts it")
	check(not ZombaiFigures.seen_lying("trip", 0.1), "still going over: that fall is seen")
	check(not ZombaiFigures.seen_lying("trip", Gloam.TRIP_FALL + Gloam.TRIP_LIE + 0.1), "already getting up")
	check(not ZombaiFigures.seen_lying("hunt", INF), "on its feet")


func test_a_risen_walker_is_drawn_lying_from_its_first_frame() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var w := {"pos": Vector3.ZERO, "yaw": 0.0}
	Gloam.get_up(w, 10.0, Vector3(0.0, 0.0, 5.0))
	view.feed(_wire(7, "trip", Gloam.windup_left(w, 10.0)), 10.0)
	figs.sync(view, 10.0, 0.016)
	var first: Dictionary = figs.poses[7]
	var standing := ZombaiFigures.pose_for("hunt", 0.0, 0.0, 0.0, 0.0, INF, INF, INF, 0.0)
	var root_y := (first.get("root_pos", Vector3.ZERO) as Vector3).y
	check(root_y < -0.3, "its first frame is down on the ground (root %.2f)" % root_y)
	check(root_y < (standing.get("root_pos", Vector3.ZERO) as Vector3).y - 0.3, "far below a stander: no blend in from standing")
	figs.clear()
	figs.free()


func test_a_risen_walker_makes_no_thud_and_stirs_once() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var w := {"pos": Vector3.ZERO, "yaw": 0.0}
	Gloam.get_up(w, 10.0, Vector3(0.0, 0.0, 5.0))
	var t := 10.0
	var stirred_at := -1.0
	while t < 10.0 + Gloam.LINE_LIE + Gloam.TRIP_GETUP:
		view.feed(_wire(7, "trip", Gloam.windup_left(w, t)), t)
		figs.sync(view, t, 0.05)
		if stirred_at < 0.0 and int(figs._figs[7].get("stirs", 0)) > 0:
			stirred_at = t - 10.0
		t += 0.05
	check(bool(figs._figs[7].thudded), "its fall was never seen: marked heard, so no thud plays")
	check_eq(int(figs._figs[7].get("stirs", 0)), 1, "one stir")
	check(stirred_at >= Gloam.LINE_LIE - 0.06 and stirred_at <= Gloam.LINE_LIE + 0.06, "as it starts to get up (%.2f s)" % stirred_at)
	figs.clear()
	figs.free()


func test_a_walker_seen_tripping_thuds_and_never_stirs() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(_wire(8, "hunt", 0.0), 0.0)
	figs.sync(view, 0.0, 0.05)
	var t := 0.05
	while t < Gloam.TRIP_SECONDS:
		view.feed(_wire(8, "trip", maxf(Gloam.TRIP_SECONDS - t, 0.0)), t)
		figs.sync(view, t, 0.05)
		t += 0.05
	check(bool(figs._figs[8].thudded), "it went over in view: the thud played")
	check_eq(int(figs._figs[8].get("stirs", 0)), 0, "an ordinary trip doesn't stir")
	figs.clear()
	figs.free()
