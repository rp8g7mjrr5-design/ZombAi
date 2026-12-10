extends TestCase
## Client stream: badly hurt, your traveller holds their right side and favours the right leg (AvatarClips.wounded).

const ClientScript := preload("res://client/client.gd")


func test_only_low_health_wounds() -> void:
	check_eq(ClientScript.wound_of(100, 100), 0.0, "full health: no wound")
	check_eq(ClientScript.wound_of(50, 100), 0.0, "half health: still upright")
	check_near(ClientScript.wound_of(10, 100), 1.0, 0.001, "a tenth left: badly hurt")
	var mid := ClientScript.wound_of(30, 100)
	check(mid > 0.0 and mid < 1.0, "it comes on gradually")
	check_eq(ClientScript.wound_of(0, 100), 0.0, "down is the knockdown's pose, not this")
	check_eq(ClientScript.wound_of(5, 0), 0.0, "no health known yet")


func test_hand_holds_the_right_side_only() -> void:
	var fine := AvatarClips.idle(20.0)
	var hurt := AvatarClips.idle(20.0)
	AvatarClips.wounded(hurt, 0.0, 0.0, 1.0)
	check((hurt.RightLowerArm as Vector3).x < -1.5, "right elbow bent to bring the hand to the side")
	check((hurt.RightUpperArm as Vector3).x > 0.2, "right elbow drawn back, the hand against the body")
	check_near((hurt.LeftLowerArm as Vector3).x, (fine.LeftLowerArm as Vector3).x, 0.001, "the left arm hangs as before")
	check((hurt.Spine as Vector3).x > (fine.Spine as Vector3).x + 0.15, "hunched over it")


func test_the_body_dips_on_the_hurt_leg_only() -> void:
	var dip := {}
	for ph in [0.08, 0.58]: # the left, then the right foot carrying the weight
		var p := AvatarClips.gait(ph, 1.4)
		var y0: float = (p.root_pos as Vector3).y
		AvatarClips.wounded(p, ph, 1.4, 1.0)
		dip[ph] = y0 - (p.root_pos as Vector3).y
	check(dip[0.58] > 0.025, "drops as the hurt right leg takes the weight")
	check(dip[0.08] < 0.002, "steady on the good leg")


func test_unhurt_changes_nothing() -> void:
	var a := AvatarClips.gait(0.3, 2.0)
	var b := a.duplicate()
	AvatarClips.wounded(b, 0.3, 2.0, 0.0)
	check_eq(b, a, "no wound, no change")


func test_running_loosens_the_grip() -> void:
	var moved := {}
	for sp in [1.4, 6.0]:
		var p := AvatarClips.gait(0.3, sp)
		var before: Vector3 = p.RightLowerArm
		var target := Vector3(-1.85, 0.0, 0.0)
		AvatarClips.wounded(p, 0.3, sp, 1.0)
		# share of the way from the gait's elbow to the clutch's
		moved[sp] = (before - (p.RightLowerArm as Vector3)).length() / maxf((before - target).length(), 0.001)
	check_near(moved[1.4], 1.0, 0.01, "walking: the hand held tight to the side")
	check(moved[6.0] < 0.7, "running: the arm comes partway off to pump")
