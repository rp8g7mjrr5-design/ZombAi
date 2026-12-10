extends TestCase
## Client stream: standing at a fire, a traveller holds their hands out to it and rubs them now and then (AvatarClips._warm).

const ClientScript := preload("res://client/client.gd")


func test_only_a_fire_close_and_in_front_warms() -> void:
	var fire := [{"pos": Vector3(0, 0, 1.5)}]
	check_near(ClientScript.warm_of(fire, Vector3.ZERO, 0.0), 1.0, 0.001, "facing it, close in")
	check_eq(ClientScript.warm_of(fire, Vector3.ZERO, PI), 0.0, "back to it: nothing to hold your hands to")
	check_eq(ClientScript.warm_of([{"pos": Vector3(0, 0, Campfires.WARM_RADIUS + 1.0)}], Vector3.ZERO, 0.0), 0.0, "out of its warmth")
	check_eq(ClientScript.warm_of([], Vector3.ZERO, 0.0), 0.0, "no fire")
	var edge := ClientScript.warm_of([{"pos": Vector3(0, 0, Campfires.WARM_RADIUS * 0.8)}], Vector3.ZERO, 0.0)
	check(edge > 0.0 and edge < 1.0, "fading towards the edge")


func test_hands_out_to_the_heat() -> void:
	var t := AvatarClips.WARM_RUB_LEN + 2.0 # between rubs
	var plain := AvatarClips.idle(t)
	var warm := AvatarClips.idle(t, 0.0, 0.0, 1.0)
	for s in ["Left", "Right"]:
		check((warm[s + "UpperArm"] as Vector3).x < (plain[s + "UpperArm"] as Vector3).x - 0.4, "%s arm forward" % s)
		check((warm[s + "LowerArm"] as Vector3).x < -1.0, "%s elbow bent, forearm up" % s)
		check((warm[s + "Hand"] as Vector3).x < -0.3, "%s wrist back, palm to the fire" % s)


func test_now_and_then_the_hands_meet_and_rub() -> void:
	var out := AvatarClips.idle(AvatarClips.WARM_RUB_LEN + 2.0, 0.0, 0.0, 1.0)
	var rub := AvatarClips.idle(AvatarClips.WARM_RUB * 3.0 + 0.8, 0.0, 0.0, 1.0)
	check(absf((rub.LeftUpperArm as Vector3).y) > absf((out.LeftUpperArm as Vector3).y) + 0.15, "the arms turn in to bring the hands together")


func test_a_fire_beats_the_cold() -> void:
	var anim := AvatarAnimator.new()
	anim.clock = AvatarClips.WARM_RUB_LEN + 2.0
	anim.cold = 1.0
	var cold := anim.body_pose()
	anim.warm = 1.0
	var warm := anim.body_pose()
	check((cold.LeftLowerArm as Vector3).x < -1.5, "soaked at night: arms folded tight")
	check((warm.LeftHand as Vector3).x < -0.3, "at the fire: hands out instead")
	check(absf((warm.LeftUpperArm as Vector3).y) < 0.5, "not hugging themselves any more")
