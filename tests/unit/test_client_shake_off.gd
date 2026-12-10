extends TestCase
## Client stream: coming up out of deep water, a traveller flicks it off their hands (AvatarClips.shake_off).


func test_the_hands_flick() -> void:
	var base := AvatarClips.idle(5.0)
	var lo := INF
	var hi := -INF
	var s := 0.15
	while s < 0.6:
		var p := base.duplicate()
		AvatarClips.shake_off(p, s)
		var h := (p.LeftHand as Vector3).x - (base.LeftHand as Vector3).x
		lo = minf(lo, h)
		hi = maxf(hi, h)
		check((p.LeftLowerArm as Vector3).x < (base.LeftLowerArm as Vector3).x - 0.2, "the forearms come up at %.2f s" % s)
		s += 0.02
	check(hi > 0.4 and lo < -0.4, "the wrists snap back and forth (%.2f..%.2f)" % [lo, hi])


func test_only_for_a_moment() -> void:
	var base := AvatarClips.gait(0.3, 1.4)
	for s in [-1.0, AvatarClips.SHAKE, AvatarClips.SHAKE + 3.0, INF]:
		var p := base.duplicate()
		AvatarClips.shake_off(p, s)
		check_eq(p, base, "nothing at %.1f s" % s)


func _wade_out(depth: float) -> Array:
	var anim := AvatarAnimator.new()
	var dry := anim.body_pose()
	anim.wade = depth
	for i in 30:
		anim.step(0.016, {})
	anim.wade = 0.0
	for i in 15:
		anim.step(0.016, {})
	return [dry, anim.body_pose(), anim]


func test_out_of_deep_water_the_animator_shakes() -> void:
	var r := _wade_out(AvatarClips.WADE_FULL)
	check(((r[1] as Dictionary).LeftLowerArm as Vector3).x < ((r[0] as Dictionary).LeftLowerArm as Vector3).x - 0.2, "shaking it off")
	var anim: AvatarAnimator = r[2]
	for i in 80:
		anim.step(0.016, {})
	check_eq(anim.shake_t > AvatarClips.SHAKE, true, "and then it's done")


func test_wet_feet_are_not_worth_shaking() -> void:
	var r := _wade_out(AvatarClips.WADE_FROM + 0.1)
	check_eq((r[2] as AvatarAnimator).shake_t, INF, "a paddle doesn't shake")
