extends TestCase
## Client stream: walking it off, out of breath, a traveller hunches and heaves on the move (AvatarClips.winded_walk).


func test_a_winded_walk_hunches() -> void:
	var fresh := AvatarClips.gait(0.3, 1.4)
	var spent := fresh.duplicate()
	AvatarClips.winded_walk(spent, 2.0, 1.4, 1.0)
	check((spent.Spine as Vector3).x > (fresh.Spine as Vector3).x + 0.1, "the back hunches")
	check(_swing(1.0) < _swing(0.0) * 0.8, "the arms swing shorter (%.2f vs %.2f)" % [_swing(1.0), _swing(0.0)])


func _swing(w: float) -> float:
	var a := AvatarClips.gait(0.0, 1.4)
	var b := AvatarClips.gait(0.5, 1.4)
	AvatarClips.winded_walk(a, 2.0, 1.4, w)
	AvatarClips.winded_walk(b, 2.0, 1.4, w)
	return absf((a.LeftUpperArm as Vector3).x - (b.LeftUpperArm as Vector3).x)


func test_the_chest_heaves_as_they_walk() -> void:
	var lo := INF
	var hi := -INF
	var t := 0.0
	while t < 2.0:
		var p := AvatarClips.gait(0.3, 1.4)
		AvatarClips.winded_walk(p, t, 1.4, 1.0)
		lo = minf(lo, (p.Chest as Vector3).x)
		hi = maxf(hi, (p.Chest as Vector3).x)
		t += 0.05
	check(hi - lo > 0.04, "each gasp lifts the chest (%.3f)" % (hi - lo))


func test_not_standing_running_or_fresh() -> void:
	for c in [[0.0, 1.0], [AvatarClips.RUN_AT + 1.0, 1.0], [1.4, 0.0]]:
		var a := AvatarClips.gait(0.3, c[0])
		var b := a.duplicate()
		AvatarClips.winded_walk(b, 2.0, c[0], c[1])
		check_eq(b, a, "nothing at %.1f m/s, winded %.1f" % [c[0], c[1]])


func test_the_animator_walks_it_off() -> void:
	var anim := AvatarAnimator.new()
	anim.speed = 1.4
	var fresh := anim.body_pose()
	anim.winded = 1.0
	var spent := anim.body_pose()
	check((spent.Spine as Vector3).x > (fresh.Spine as Vector3).x + 0.1, "a winded walk hunches")
