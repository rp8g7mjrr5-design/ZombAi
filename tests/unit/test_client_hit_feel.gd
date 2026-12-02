extends TestCase
## The fight answers at once, part 2 (HitFeel): a landed blow holds your swing a hair and dips
## the camera; a grab on you jolts it and brings a restrained red edge in; hunger's slow wear
## never does; everything settles back to exactly nothing.


func test_heavy_blows_hold_longer_and_kick_harder() -> void:
	check(HitFeel.stop_seconds("heavy") > HitFeel.stop_seconds("light"), "heavy holds longer")
	check(HitFeel.kick_amount("heavy") > HitFeel.kick_amount("light"), "heavy kicks harder")
	check(HitFeel.stop_seconds("heavy") <= 0.08, "a hit-stop stays under 80 ms (owner's ~60 ms heavy)")
	check(HitFeel.stop_seconds("light") >= 0.02, "a light hit-stop is still felt")
	check_eq(HitFeel.stop_seconds("odd"), HitFeel.stop_seconds("light"), "an unknown kind is light")
	check(HitFeel.kick_amount("heavy") < deg_to_rad(1.0), "the kick is a nudge, under a degree")


func test_settle_starts_full_and_ends_at_zero() -> void:
	check_near(HitFeel.settle(0.0, 0.2), 1.0, 0.0001, "full at once")
	check_eq(HitFeel.settle(0.2, 0.2), 0.0, "gone at the end")
	check_eq(HitFeel.settle(-0.01, 0.2), 0.0, "nothing before it starts")
	check_eq(HitFeel.settle(0.0, 0.0), 0.0, "no length, no kick")
	for i in range(1, 20):
		var s := HitFeel.settle(0.2 * i / 20.0, 0.2)
		check(s <= 1.0 and s > -0.05, "eases back with at most a tiny overshoot (step %d)" % i)
	check(absf(HitFeel.settle(0.19, 0.2)) < 0.01, "lands softly, no snap at the end")


func test_edge_comes_in_fast_and_fades() -> void:
	check_eq(HitFeel.edge_alpha(-0.1), 0.0, "nothing before")
	check_near(HitFeel.edge_alpha(HitFeel.EDGE_IN), HitFeel.EDGE_PEAK, 0.0001, "peak after EDGE_IN")
	check(HitFeel.EDGE_PEAK <= 0.3, "restrained: never covers the fight")
	check(HitFeel.EDGE_IN <= 0.1, "comes in within 100 ms")
	check_eq(HitFeel.edge_alpha(HitFeel.EDGE_LEN), 0.0, "gone by EDGE_LEN")
	check(HitFeel.edge_alpha(0.3) < HitFeel.edge_alpha(0.1), "fading")


func test_blow_kicks_and_holds_then_settles() -> void:
	var f := HitFeel.new()
	check_eq(f.camera_tilt(10.0), Vector3.ZERO, "no kick before a blow")
	var stop := f.blow_landed("heavy", 10.0)
	check_eq(stop, HitFeel.stop_seconds("heavy"), "returns the heavy hit-stop")
	check(f.holding(10.03), "holding inside the stop")
	check(not f.holding(10.0 + stop + 0.001), "free after it")
	var t := f.camera_tilt(10.0)
	check(t.x < 0.0, "a blow dips the camera towards it")
	check_eq(t.z, 0.0, "no roll on your own blow")
	check_eq(f.camera_tilt(10.0 + HitFeel.KICK_LEN), Vector3.ZERO, "settled")
	check_eq(f.edge(10.0 + 0.02), 0.0, "your own blow never reddens the screen")
	check_eq(f.blows, 1)


func test_grab_jolts_and_reddens_but_hunger_does_not() -> void:
	var f := HitFeel.new()
	check(not f.hurt(1, 5.0), "a point of hunger's wear is not a blow")
	check(not f.hurt(HitFeel.JOLT_MIN_LOST - 1, 5.0), "nor a couple")
	check_eq(f.edge(5.02), 0.0, "no edge for it")
	check_eq(f.camera_tilt(5.0), Vector3.ZERO, "no jolt for it")
	check(f.hurt(15, 6.0), "a walker's grab (15) is")
	check(f.edge(6.0 + HitFeel.EDGE_IN) > 0.2, "edge in")
	var a := f.camera_tilt(6.0)
	check(a.x > 0.0 and a.z != 0.0, "the jolt throws the camera up and rolls it")
	f.hurt(15, 7.0)
	check(signf(f.camera_tilt(7.0).z) == -signf(a.z), "the roll alternates grab to grab")
	check_eq(f.jolts, 2)


func test_a_blow_does_not_cut_a_jolt_short() -> void:
	var f := HitFeel.new()
	f.hurt(15, 1.0)
	f.blow_landed("light", 1.02)
	check(f.camera_tilt(1.02).x > 0.0, "the grab's jolt keeps playing")
	f.blow_landed("light", 1.5)
	check(f.camera_tilt(1.5).x < 0.0, "a later blow kicks as usual")


func test_kick_turns_the_view_not_the_spot() -> void:
	var xf := Transform3D(ActionCamera.basis_for(0.3, -0.2), Vector3(1, 2, 3))
	check_eq(HitFeel.kicked(xf, Vector3.ZERO), xf, "no tilt, same transform")
	var k := HitFeel.kicked(xf, Vector3(0.01, 0, 0.01))
	check_eq(k.origin, xf.origin, "the camera never moves")
	check(k.basis.z.angle_to(xf.basis.z) < 0.03, "only a nudge")
	check(k.basis.z.angle_to(xf.basis.z) > 0.001, "but a real one")


func test_animator_holds_a_landed_swing() -> void:
	var a := AvatarAnimator.new()
	a.swing("light", 0.2, 0.1, 0.3)
	a.step(0.1, {"pos": Vector3.ZERO, "yaw": 0.0})
	var t0 := a.action_t
	a.hit_stop(0.05)
	a.step(0.03, {"pos": Vector3.ZERO, "yaw": 0.0})
	check_near(a.action_t, t0, 0.0001, "held inside the stop")
	a.step(0.03, {"pos": Vector3.ZERO, "yaw": 0.0})
	check_near(a.action_t, t0 + 0.01, 0.0001, "carries on after it from the same spot")
	a.hit_stop(0.05)
	a.cancel_swing()
	check_eq(a.hold, 0.0, "a cut swing drops its hold")
	var b := AvatarAnimator.new()
	b.hit_stop(0.05)
	check_eq(b.hold, 0.0, "nothing to hold without a swing")
