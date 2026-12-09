extends TestCase
## Client stream: the body leans with its momentum (AvatarAnimator._momentum): into a bend,
## forward driving off, back into a hard stop, upright at a steady run, the head kept level.

const DT := 1.0 / 60.0


func _run(anim: AvatarAnimator, from: float, seconds: float, at: Callable) -> void:
	var t := from
	while t < from + seconds:
		var c: Array = at.call(t)
		anim.step(DT, {"pos": c[0], "yaw": c[1], "height": 0.0})
		t += DT


func test_steady_run_stands_tall_and_driving_off_leans_forward() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.0, 0.5, func(_t): return [Vector3.ZERO, 0.0])
	check(anim.momentum == Vector2.ZERO, "standing still, no lean")
	_run(anim, 0.0, 0.35, func(t): return [Vector3(0, 0, 0.5 * 14.0 * t * t), 0.0])
	check(anim.momentum.x > 0.04, "driving off, the body leans into it (%.3f)" % anim.momentum.x)
	check(absf(anim.momentum.y) < 0.01, "and not to a side (%.3f)" % anim.momentum.y)
	_run(anim, 1.0, 2.0, func(t): return [Vector3(0, 0, 6.0 * t), 0.0])
	check(anim.momentum.length() < 0.01, "a steady run is upright (%s)" % anim.momentum)


func test_a_hard_stop_sits_back() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.0, 1.5, func(t): return [Vector3(0, 0, 6.0 * t), 0.0])
	var stop := Vector3(0, 0, 6.0 * 1.5)
	_run(anim, 0.0, 0.2, func(_t): return [stop, 0.0])
	check(anim.momentum.x < -0.03, "the body sits back against the stop (%.3f)" % anim.momentum.x)
	check(anim.momentum.x >= -AvatarAnimator.MOMENTUM_BACK, "never past MOMENTUM_BACK")
	_run(anim, 0.0, 1.5, func(_t): return [stop, 0.0])
	check(anim.momentum == Vector2.ZERO, "and comes upright")


func test_leans_into_a_bend_with_the_head_level() -> void:
	for dir: float in [1.0, -1.0]: # +1 a left-hand bend (left is +X facing +Z), -1 a right
		var anim := AvatarAnimator.new()
		var v := 6.0
		var w: float = 1.6 * dir
		var at := func(t: float) -> Array:
			return [Vector3(v / w * (1.0 - cos(w * t)), 0.0, v / w * sin(w * t)), w * t]
		_run(anim, 0.0, 1.5, at)
		check(anim.momentum.y * dir > 0.06, "leans into the bend (%.3f, side %d)" % [anim.momentum.y, dir])
		check(absf(anim.momentum.y) <= AvatarAnimator.MOMENTUM_BANK + 0.0001, "never past MOMENTUM_BANK")
		var sk := AvatarSkeleton.build()
		AvatarAnimator.apply_pose(sk, anim.pose())
		var hips := sk.get_bone_global_pose(sk.find_bone("Hips"))
		var head := sk.get_bone_global_pose(sk.find_bone("Head"))
		var body_tilt := hips.basis.y.angle_to(Vector3.UP)
		var head_tilt := head.basis.y.angle_to(Vector3.UP)
		check(body_tilt > 0.05, "the body tilts (%.3f)" % body_tilt)
		var inward: float = hips.origin.x * dir
		check(inward > 0.03, "the hips swing in toward the bend's centre (%.3f)" % inward)
		check(head_tilt < body_tilt * 0.75, "the head stays more level than the body (%.3f vs %.3f)" % [head_tilt, body_tilt])
		sk.free()


func test_a_swing_keeps_its_own_balance() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.0, 0.1, func(_t): return [Vector3.ZERO, 0.0])
	anim.swing("heavy", 0.3, 0.1, 0.3)
	_run(anim, 0.0, 0.3, func(t): return [Vector3(0, 0, 0.5 * 14.0 * t * t), 0.0])
	check(absf(anim.momentum.x) < 0.02, "no lean under a swing (%.3f)" % anim.momentum.x)
