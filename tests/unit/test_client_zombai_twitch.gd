extends TestCase
## Client stream: an unaware Zombai twitches now and then, a dead nerve firing (ZombaiBody.twitch).


func _twitches(id: int, seconds: float) -> Array:
	var starts := []
	var was := 0.0
	var t := 0.0
	while t < seconds:
		var k := ZombaiBody.twitch_k(t, id)
		if k > 0.0 and was <= 0.0:
			starts.append(t)
		was = k
		t += 0.01
	return starts


func test_it_twitches_now_and_then() -> void:
	var starts := _twitches(11, 60.0)
	check(starts.size() >= 6 and starts.size() <= 16, "a twitch every few seconds, not a fit (%d in a minute)" % starts.size())
	for i in range(1, starts.size()):
		check(starts[i] - starts[i - 1] > ZombaiBody.TWITCH, "each one is over before the next")


func test_each_twitch_is_short_and_sharp() -> void:
	var start: float = _twitches(11, 60.0)[0]
	check(ZombaiBody.twitch_k(start + 0.06, 11) > 0.9, "it snaps in")
	check_eq(ZombaiBody.twitch_k(start + ZombaiBody.TWITCH + 0.01, 11), 0.0, "and is gone in TWITCH")


func test_no_two_walkers_twitch_together() -> void:
	check(_twitches(11, 30.0) != _twitches(12, 30.0), "each walker keeps its own time")


func test_the_twitch_moves_the_head_or_a_shoulder() -> void:
	var base := ZombaiBody.shamble(0.3, 0.0, 2.0)
	var moved := 0
	for id in [3, 4, 5, 6, 7, 8, 9, 10]:
		var t: float = _twitches(id, 60.0)[0] + 0.07
		var p := base.duplicate()
		ZombaiBody.twitch(p, t, id)
		var d := 0.0
		for bone in ["Head", "LeftUpperArm", "RightUpperArm"]:
			d = maxf(d, ((p[bone] as Vector3) - (base[bone] as Vector3)).length())
		if d > 0.2:
			moved += 1
	check_eq(moved, 8, "every twitch shows")
	var p := base.duplicate()
	ZombaiBody.twitch(p, 0.0, 11) # windows start at 0: a twitch can't begin at the very start
	check_eq(p, base, "between twitches nothing moves")


func _head_wobble(st: String) -> float:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var now := 0.0
	view.feed(PackedFloat32Array([11.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find(st)), 0.0, 0.0]), now)
	var sk: Skeleton3D
	var lo := INF
	var hi := -INF
	for i in 1200: # 20 s standing where it is
		now += 0.016
		figs.sync(view, now, 0.016)
		sk = figs.get_node("Walker11/Skeleton")
		var y := sk.get_bone_pose_rotation(sk.find_bone("Head")).get_euler().y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	figs.clear()
	figs.free()
	return hi - lo


func test_only_unaware_ones_twitch() -> void:
	var wander := _head_wobble("wander")
	var hunt := _head_wobble("hunt")
	check(wander > hunt + 0.1, "a wandering walker's head jerks about (%.2f), a hunting one's holds on you (%.2f)" % [wander, hunt])
