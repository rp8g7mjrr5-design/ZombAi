extends TestCase
## Client stream: sitting at a fire, the hands go out over the knees to it (AvatarClips.sitting's warm).


func test_sitting_at_a_fire_the_hands_go_out_over_the_knees() -> void:
	var t := AvatarClips.WARM_RUB_LEN + 2.0
	var plain := AvatarClips.sitting(t)
	var warm := AvatarClips.sitting(t, 1.0)
	for s in ["Left", "Right"]:
		check((warm[s + "UpperArm"] as Vector3).x < -0.9, "%s arm reaching out over the knee" % s)
		check((warm[s + "Hand"] as Vector3).x < -0.3, "%s palm to the fire" % s)
		check(not (warm[s + "Hand"] as Vector3).is_equal_approx(plain[s + "Hand"]), "%s not resting on the knee" % s)
	check_eq(warm.root_pos, plain.root_pos, "still sitting just the same")


func test_its_eyes_stay_on_the_flames() -> void:
	for t in [3.0, 9.0, 14.0]:
		check_near((AvatarClips.sitting(t, 1.0).Neck as Vector3).y, 0.0, 0.001, "no looking round at %.0f s" % t)


func test_the_animator_passes_the_warmth_to_a_sitter() -> void:
	var anim := AvatarAnimator.new()
	anim.body = "sit"
	anim.body_t = AvatarClips.SIT + AvatarClips.WARM_RUB_LEN + 2.0
	var cold := anim.body_pose()
	anim.warm = 1.0
	var warm := anim.body_pose()
	check((warm.LeftHand as Vector3).x < (cold.LeftHand as Vector3).x - 0.5, "the hands come off the knees, palms to the fire")
