extends TestCase
## Client stream: wading, a traveller lifts their arms out of the water and shoves through it (AvatarClips.wade).


func test_ankle_deep_changes_nothing() -> void:
	var a := AvatarClips.gait(0.3, 1.4)
	var b := a.duplicate()
	AvatarClips.wade(b, 1.4, AvatarClips.WADE_FROM * 0.5)
	check_eq(b, a, "just wet feet")


func test_thigh_deep_the_arms_come_out_and_up() -> void:
	var dry := AvatarClips.gait(0.3, 1.4)
	var wet := dry.duplicate()
	AvatarClips.wade(wet, 1.4, AvatarClips.WADE_FULL)
	for s in ["Left", "Right"]:
		var sg := 1.0 if s == "Left" else -1.0
		check(((wet[s + "UpperArm"] as Vector3).z - (dry[s + "UpperArm"] as Vector3).z) * sg > 0.25, "%s arm out to the side" % s)
		check((wet[s + "LowerArm"] as Vector3).x < -0.6, "%s forearm up off the water" % s)
	check(absf((wet.Hips as Vector3).y) >= absf((dry.Hips as Vector3).y), "the hips twist harder into the stride")


func test_waist_deep_the_arms_go_higher() -> void:
	var thigh := AvatarClips.idle(5.0)
	var waist := thigh.duplicate()
	AvatarClips.wade(thigh, 0.0, AvatarClips.WADE_FULL)
	AvatarClips.wade(waist, 0.0, AvatarClips.WADE_DEEP)
	check((waist.LeftUpperArm as Vector3).z > (thigh.LeftUpperArm as Vector3).z + 0.2, "higher still")


func test_the_animator_wades() -> void:
	var anim := AvatarAnimator.new()
	anim.speed = 1.4
	var dry := anim.body_pose()
	anim.wade = AvatarClips.WADE_FULL
	var wet := anim.body_pose()
	check((wet.LeftLowerArm as Vector3).x < (dry.LeftLowerArm as Vector3).x - 0.2, "in water the move pose wades")
