extends TestCase
## Client stream: the brute's heavy walk (ZombaiBody.lumber).


func test_both_arms_hang_forward_and_swing_against_the_legs() -> void:
	var a := ZombaiBody.lumber(0.25, 0.8, 1.0) # sway +1: the left foot comes through
	var b := ZombaiBody.lumber(0.75, 0.8, 1.0) # sway -1: the right foot comes through
	for p in [a, b]:
		for arm in ["Left", "Right"]:
			check((p[arm + "UpperArm"] as Vector3).x < 0.1, "%s arm never swings far behind" % arm)
			check(absf((p[arm + "UpperArm"] as Vector3).z) > 0.2, "%s arm hangs out from the bulk" % arm)
	check((a.LeftUpperArm as Vector3).x > (b.LeftUpperArm as Vector3).x + 0.4, "the left arm goes back as the left foot comes through")
	check((a.RightUpperArm as Vector3).x < (b.RightUpperArm as Vector3).x - 0.4, "and the right arm the other way")
	var walker := ZombaiBody.shamble(0.25, 0.8, 1.0)
	check(absf((walker.LeftUpperArm as Vector3).x - (walker.RightUpperArm as Vector3).x) > 0.4, "a walker still reaches with one arm")


func test_it_sinks_onto_each_leg_and_rolls_its_shoulders() -> void:
	var mid := ZombaiBody.lumber(0.0, 0.8, 1.0) # passing: the weight between the legs
	var on := ZombaiBody.lumber(0.25, 0.8, 1.0) # over one leg
	var sink_on := (on.root_pos as Vector3).y - (ZombaiBody.shamble(0.25, 0.8, 1.0).root_pos as Vector3).y
	var sink_mid := (mid.root_pos as Vector3).y - (ZombaiBody.shamble(0.0, 0.8, 1.0).root_pos as Vector3).y
	check(sink_on < sink_mid - 0.03, "the weight comes down onto the leg (%.3f against %.3f)" % [sink_on, sink_mid])
	check((on.root_pos as Vector3).y < (ZombaiBody.shamble(0.25, 0.8, 1.0).root_pos as Vector3).y, "lower than a walker")
	var other := ZombaiBody.lumber(0.75, 0.8, 1.0)
	check(absf((on.Chest as Vector3).z - (other.Chest as Vector3).z) > 0.2, "the shoulders roll side to side")
	var still := ZombaiBody.lumber(0.25, 0.0, 1.0)
	check(absf((still.Chest as Vector3).z - (ZombaiBody.shamble(0.25, 0.0, 1.0).Chest as Vector3).z) < 0.001, "standing, no roll")


func test_the_brute_walks_heavy_and_a_walker_shambles() -> void:
	var b := ZombaiFigures.pose_for("hunt", 0.25, 0.8, 1.0, 0.0, -1.0, -1.0, -1.0, 1.0, "brute")
	var w := ZombaiFigures.pose_for("hunt", 0.25, 0.8, 1.0, 0.0, -1.0, -1.0, -1.0, 1.0, "walker")
	check_eq(b.LeftUpperArm, ZombaiBody.lumber(0.25, 0.8, 1.0).LeftUpperArm, "the brute lumbers")
	check_eq(w.LeftUpperArm, ZombaiBody.shamble(0.25, 0.8, 1.0).LeftUpperArm, "a walker shambles")
