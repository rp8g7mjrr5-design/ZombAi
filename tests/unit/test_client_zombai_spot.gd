extends TestCase
## Client stream: a Zombai that has just seen you jolts: head up, back rearing, arms flung out (ZombaiBody.spot).


func test_the_jolt_rears_up_and_flings_the_arms() -> void:
	var base := ZombaiBody.shamble(0.3, 0.6, 2.0)
	var p := base.duplicate()
	ZombaiBody.spot(p, 0.15)
	check((p.Head as Vector3).x < (base.Head as Vector3).x - 0.25, "the head snaps up")
	check((p.Spine as Vector3).x < (base.Spine as Vector3).x - 0.2, "the back rears")
	check((p.LeftUpperArm as Vector3).x < (base.LeftUpperArm as Vector3).x - 0.3, "the arms come up")


func test_it_is_over_quickly() -> void:
	var base := ZombaiBody.shamble(0.3, 0.6, 2.0)
	for s in [-1.0, ZombaiBody.SPOT, ZombaiBody.SPOT + 2.0]:
		var p := base.duplicate()
		ZombaiBody.spot(p, s)
		check_eq(p, base, "nothing at %.1f s" % s)


func _head_x(states: Array, settle: float) -> float:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var now := 0.0
	for st in states:
		view.feed(PackedFloat32Array([11.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find(st)), 0.0, 0.0]), now)
		for i in 10:
			now += 0.016
			figs.sync(view, now, 0.016)
	var end := now + settle
	while now < end - 0.0001:
		now += 0.016
		figs.sync(view, now, 0.016)
	var sk: Skeleton3D = figs.get_node("Walker11/Skeleton")
	var x := sk.get_bone_pose_rotation(sk.find_bone("Head")).get_euler().x
	figs.clear()
	figs.free()
	return x


func test_seeing_you_from_a_wander_jolts_it() -> void:
	var jolt := _head_x(["wander", "hunt"], 0.0)
	var calm := _head_x(["hunt", "hunt"], 0.0)
	check(jolt < calm - 0.1, "the head flung up as it turns on you (%.2f vs %.2f)" % [jolt, calm])
	var later := _head_x(["wander", "hunt"], ZombaiBody.SPOT + 0.5)
	check_near(later, calm, 0.05, "and then it's simply hunting")
