extends TestCase
## The block on the client (GuardInput, protocol v18): right click held raises the guard on
## the press, let go lowers it once, held while busy it asks again until the arms come up, and
## the body shows it (AvatarAnimator.block, AvatarClips.block) with a knock when a blow lands.


func test_press_raises_release_lowers_once() -> void:
	var g := GuardInput.new()
	check_eq(g.update(false, true, 1.0), "", "nothing held, nothing sent")
	check_eq(g.update(true, true, 1.0), "raise", "the press raises")
	check(g.up, "shown at once, before the server answers")
	check_eq(g.update(true, true, 1.05), "", "held: nothing more")
	g.on_server(true, 1.1)
	check(g.up, "confirmed")
	check_eq(g.update(false, true, 1.5), "lower", "let go: lower")
	check(not g.up, "down at once")
	check_eq(g.update(false, true, 1.6), "", "once")


func test_held_while_busy_waits_then_raises() -> void:
	var g := GuardInput.new()
	check_eq(g.update(true, false, 1.0), "", "mid-swing: don't ask yet")
	check(not g.up, "arms stay on the swing")
	check_eq(g.update(true, true, 1.2), "raise", "free: up it comes, still held")


func test_a_refusal_asks_again() -> void:
	var g := GuardInput.new()
	check_eq(g.update(true, true, 1.0), "raise")
	g.on_server(false, 1.05) # "busy" from the server
	check(not g.up, "taken back")
	check_eq(g.update(true, true, 1.1), "", "not straight away")
	check_eq(g.update(true, true, 1.05 + GuardInput.RETRY), "raise", "again after RETRY")


func test_the_server_dropping_it_while_held_brings_it_back() -> void:
	var g := GuardInput.new()
	g.update(true, true, 1.0)
	g.on_server(true, 1.05)
	g.on_server(false, 2.0) # a dodge or a knock-down dropped it
	check(not g.up, "dropped")
	check_eq(g.update(true, true, 2.0 + GuardInput.RETRY), "raise", "still held: up again")


func test_a_late_raise_after_letting_go_stays_down() -> void:
	var g := GuardInput.new()
	g.update(true, true, 1.0)
	g.update(false, true, 1.02)
	g.on_server(true, 1.05)
	check(not g.up, "the lower is on its way")
	g.reset()
	check_eq(g.update(false, true, 2.0), "", "reset: nothing to lower")


func test_the_body_guards_and_takes_the_knock() -> void:
	var a := AvatarAnimator.new()
	var ctx := {"pos": Vector3.ZERO, "yaw": 0.0}
	for i in 10:
		a.step(1.0 / 60.0, ctx)
	a.block(true)
	check_eq(a.action, "block")
	for i in 30:
		a.step(1.0 / 60.0, ctx)
	check(a.action_weight > 0.9, "arms up within half a second")
	var up: Vector3 = a.pose().get("LeftUpperArm", Vector3.ZERO)
	check(up.x < -0.8, "forearms raised in front: %s" % up)
	a.block_hit()
	check_near(a.jolt, 1.0, 0.001, "the knock rocks it")
	for i in 30:
		a.step(1.0 / 60.0, ctx)
	check(a.jolt < 0.01, "and settles")
	a.step(1.0 / 60.0, {"pos": Vector3.ZERO, "yaw": 0.0, "gather": {"kind": "ember_ash", "pos": Vector3(0, 0, 1)}})
	check_eq(a.action, "block", "a node nearby doesn't take the arms off the guard")
	a.swing("light", 0.1, 0.05, 0.2)
	check_eq(a.action, "swing", "a swing takes over")
	a.block(false)
	check_eq(a.action, "swing", "lowering doesn't cut the swing")
	a.block(true)
	check_eq(a.action, "swing", "no guard mid-swing")


func test_block_clip_and_knock_sound() -> void:
	var b := AvatarClips.block()
	var hit := AvatarClips.block(1.0)
	check(float(b.crouch) > float(AvatarClips.guard().crouch), "braced lower than the fists-up guard")
	check((hit.Spine as Vector3).x < (b.Spine as Vector3).x, "a knock rocks the chest back")
	var w := Sfx.guard_knock()
	check_eq(w.data.size(), int(Sfx.RATE * Sfx.GUARD_KNOCK_LENGTH) * 2)
	var peak := 0
	for i in range(0, w.data.size(), 2):
		peak = maxi(peak, absi(w.data.decode_s16(i)))
	check(peak > 1000, "audible")
	check(peak < 32767 * 0.45, "restrained: under 0.45 full scale")
	check(w.data != Sfx.thwack().data, "not the same as landing a blow")


func test_a_parry_shoves_the_forearms_out() -> void:
	# a parry throws the crossed forearms out from the face (elbows open) and brings them back
	var b := AvatarClips.block()
	var s := AvatarClips.block(0.0, 1.0)
	check((s.LeftLowerArm as Vector3).length() < (b.LeftLowerArm as Vector3).length() - 0.3, "the left elbow opens")
	check((s.RightLowerArm as Vector3).length() < (b.RightLowerArm as Vector3).length() - 0.3, "and the right")
	check((s.Chest as Vector3).x > (b.Chest as Vector3).x, "the chest drives in behind them")
	var a := AvatarAnimator.new()
	a.parry()
	check(a.shove() == 0.0, "no shove without a raised guard")
	a.block(true)
	a.parry()
	var most := 0.0
	var at := 0.0
	var t := 0.0
	while t < 0.6:
		a.step(1.0 / 60.0, {"pos": Vector3.ZERO, "yaw": 0.0})
		t += 1.0 / 60.0
		if a.shove() > most:
			most = a.shove()
			at = t
	check(most > 0.9, "it goes all the way out (%.2f)" % most)
	check(at < 0.12, "out fast: %.2f s" % at)
	check(a.shove() == 0.0, "and back to the guard by %.2f s" % AvatarAnimator.SHOVE_SECONDS)


func test_a_spear_comes_off_the_back() -> void:
	# long weapons are drawn over the shoulder: the hand goes up behind it instead of to the hip
	check(HeldItems.drawn_from_back("stone_spear") and HeldItems.drawn_from_back("wooden_spear"), "spears ride on the back")
	check(not HeldItems.drawn_from_back("wooden_club") and not HeldItems.drawn_from_back(""), "the rest at the hip")
	var hip := AvatarClips.draw(AvatarClips.DRAW_SWAP)
	var back := AvatarClips.draw(AvatarClips.DRAW_SWAP, true)
	check((back.RightUpperArm as Vector3).x < -1.5 and (hip.RightUpperArm as Vector3).x > 0.0, "up over the shoulder, not down to the hip")
	check(AvatarClips.draw(AvatarClips.DRAW, true) == AvatarClips.draw(AvatarClips.DRAW), "both end carrying it the same way")
	var a := AvatarAnimator.new()
	check(a.draw(true), "the animator plays it")
	check(bool(a.action_args.back), "from the back")
