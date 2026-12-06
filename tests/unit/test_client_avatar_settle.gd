extends TestCase
## The traveller sitting in the world (AvatarAnimator._settle): gear that swings and settles,
## feet on sloping ground, feet that stay put and step round on a turn, and a head that looks.

const DT := 1.0 / 60.0


func _ankles(anim: AvatarAnimator) -> Dictionary:
	var sk := AvatarSkeleton.build()
	anim.apply(sk)
	var out := {}
	for s in ["Left", "Right"]:
		out[s] = sk.get_bone_global_pose(sk.find_bone(s + "Foot")).origin
	sk.free()
	return out


func _run(anim: AvatarAnimator, seconds: float, ctx_for: Callable, each := Callable()) -> void:
	var t := 0.0
	while t < seconds:
		anim.step(DT, ctx_for.call(t))
		if each.is_valid():
			each.call(anim)
		t += DT


func _within_limits(anim: AvatarAnimator) -> bool:
	for bone in anim.dangle:
		var g: Vector2 = anim.dangle[bone]
		var d: Dictionary = AvatarAnimator.DANGLES[bone]
		if g.x < d.pitch[0] - 0.0001 or g.x > d.pitch[1] + 0.0001 or g.y < d.roll[0] - 0.0001 or g.y > d.roll[1] + 0.0001:
			return false
	return true


func test_gear_swings_when_you_set_off_and_settles_when_you_stop() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.5, func(_t): return {"pos": Vector3.ZERO})
	var peak := {"pack": 0.0, "sheath_range": [9.0, -9.0], "ok": true}
	var watch := func(a: AvatarAnimator) -> void:
		peak.pack = maxf(peak.pack, (a.dangle.get("Pack", Vector2.ZERO) as Vector2).x)
		var sx: float = (a.dangle.get("Sheath", Vector2.ZERO) as Vector2).x
		peak.sheath_range = [minf(peak.sheath_range[0], sx), maxf(peak.sheath_range[1], sx)]
		if not _within_limits(a):
			peak.ok = false
	# off at a run from a standstill, two seconds, then a dead stop
	_run(anim, 2.0, func(t): return {"pos": Vector3(0, 0, t * 6.0)}, watch)
	check(peak.pack > 0.03, "the pack swings back as you set off (%.3f rad)" % peak.pack)
	check(peak.sheath_range[1] - peak.sheath_range[0] > 0.08, "the sheath swings with the stride (%.3f rad)" % (peak.sheath_range[1] - peak.sheath_range[0]))
	_run(anim, 3.0, func(_t): return {"pos": Vector3(0, 0, 12.0)}, watch)
	check(peak.ok, "gear never swings past its limits (into the body)")
	var then := anim.dangle.duplicate()
	_run(anim, 0.25, func(_t): return {"pos": Vector3(0, 0, 12.0)})
	for bone in AvatarAnimator.DANGLES:
		var g: Vector2 = anim.dangle.get(bone, Vector2.ZERO)
		var moved := g.distance_to(then.get(bone, Vector2.ZERO))
		check(moved < 0.01, "%s hangs still again (moved %.3f)" % [bone, moved])
		check(absf(g.x) < 0.08, "%s hangs near plumb (%.3f)" % [bone, g.x])


func test_gear_bones_are_posed_on_the_skeleton() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.6, func(t): return {"pos": Vector3(0, 0, t * t * 10.0)})
	var p := anim.pose()
	for bone in ["Pack", "Hood", "Sheath", "Pouch"]:
		check(p.has(bone), "the pose swings %s" % bone)
	var sk := AvatarSkeleton.build()
	anim.apply(sk)
	var q := sk.get_bone_pose_rotation(sk.find_bone("Pack"))
	check(q.get_angle() > 0.005, "the pack's bone turns on the skeleton")
	sk.free()


func test_a_slow_frame_never_throws_the_gear() -> void:
	var anim := AvatarAnimator.new()
	anim.step(DT, {"pos": Vector3.ZERO})
	anim.step(0.5, {"pos": Vector3(0, 0, 2.5)}) # a hitch: half a second in one frame
	anim.step(DT, {"pos": Vector3(0, 0, 2.6)})
	check(_within_limits(anim), "inside the limits after a hitch")
	for bone in anim.dangle:
		var g: Vector2 = anim.dangle[bone]
		check(is_finite(g.x) and is_finite(g.y), "%s finite" % bone)


func test_feet_meet_a_slope() -> void:
	var slope := func(x: float, _z: float) -> float: return 0.5 * x # the left (+X) side is uphill
	var anim := AvatarAnimator.new()
	_run(anim, 2.0, func(_t): return {"pos": Vector3.ZERO, "ground": slope})
	var a := _ankles(anim)
	var ankle := AvatarSkeleton.ANKLE_HEIGHT
	var lx: float = (a.Left as Vector3).x
	var rx: float = (a.Right as Vector3).x
	check_near((a.Left as Vector3).y, ankle + 0.5 * lx, 0.015, "uphill foot on the turf")
	check_near((a.Right as Vector3).y, ankle + 0.5 * rx, 0.015, "downhill foot on the turf")
	check((anim.pose().root_pos as Vector3).y < -0.03, "the hips sink so the lower foot reaches")
	# flat ground leaves the clip as it was
	var flat := AvatarAnimator.new()
	var plain := AvatarAnimator.new()
	_run(flat, 1.0, func(_t): return {"pos": Vector3.ZERO, "ground": func(_x: float, _z: float) -> float: return 0.0})
	_run(plain, 1.0, func(_t): return {"pos": Vector3.ZERO})
	check_near((_ankles(flat).Left as Vector3).y, (_ankles(plain).Left as Vector3).y, 0.0005, "flat ground changes nothing")


func test_feet_leave_a_floor_alone() -> void:
	# standing on a floor a metre above the turf: no reaching down to the grass below
	var anim := AvatarAnimator.new()
	var plain := AvatarAnimator.new()
	_run(anim, 1.0, func(_t): return {"pos": Vector3(0, 1.0, 0), "ground": func(x: float, _z: float) -> float: return 0.5 * x})
	_run(plain, 1.0, func(_t): return {"pos": Vector3(0, 1.0, 0)})
	check_near((_ankles(anim).Right as Vector3).y, (_ankles(plain).Right as Vector3).y, 0.0005, "feet as the clip has them")


func test_walking_uphill_keeps_the_feet_on_it() -> void:
	var hill := func(_x: float, z: float) -> float: return 0.3 * z
	var anim := AvatarAnimator.new()
	var worst := {"bad": 0.0}
	_run(anim, 3.0, func(t): return {"pos": Vector3(0, 0.3 * t * 1.5, t * 1.5), "ground": hill}, func(a: AvatarAnimator) -> void:
		for s in ["Left", "Right"]:
			if not is_finite(float(a.ground_offsets[s])):
				worst.bad = 1.0)
	var p := anim.pose()
	for bone in ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]:
		var e: Vector3 = p[bone]
		check(is_finite(e.x) and absf(e.x) < 3.0, "%s sane on a hill" % bone)
	check(worst.bad == 0.0, "no blow-up")


func test_turning_on_the_spot_steps_round() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.5, func(_t): return {"pos": Vector3.ZERO, "yaw": 0.0})
	var before := anim.footsteps
	var seen := {"twist": 0.0}
	_run(anim, 1.5, func(t): return {"pos": Vector3.ZERO, "yaw": minf(t / 0.15, 1.0) * 1.2},
		func(a: AvatarAnimator) -> void: seen.twist = maxf(seen.twist, absf(a.twist)))
	check(seen.twist > 0.4, "the feet stay put while the body turns (%.2f rad of twist)" % seen.twist)
	check(anim.footsteps - before >= 2, "then step round, one foot and the other (%d)" % (anim.footsteps - before))
	check_near(anim.twist, 0.0, 0.01, "squared up again")
	# a small turn just twists, no step
	before = anim.footsteps
	_run(anim, 1.0, func(t): return {"pos": Vector3.ZERO, "yaw": 1.2 + minf(t / 0.2, 1.0) * 0.3})
	check_eq(anim.footsteps, before, "a small turn needs no step")
	check_near(anim.twist, 0.3, 0.02, "it twists the hips instead")


func test_the_head_looks_but_never_behind() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 1.5, func(_t): return {"pos": Vector3.ZERO, "look": 0.7, "look_pitch": 0.2})
	check_near(anim.look, 0.7, 0.02, "looks to the side")
	check_near(anim.look_pitch, 0.2, 0.02, "and down")
	_run(anim, 1.5, func(_t): return {"pos": Vector3.ZERO, "look": 1.6})
	check_near(anim.look, AvatarAnimator.LOOK_MAX, 0.02, "only as far as a neck turns")
	_run(anim, 1.5, func(_t): return {"pos": Vector3.ZERO, "look": 2.6})
	check_near(anim.look, 0.0, 0.02, "lets go of what is behind")
	_run(anim, 0.5, func(_t): return {"pos": Vector3.ZERO, "look": 0.7})
	anim.knock_down()
	_run(anim, 1.5, func(_t): return {"pos": Vector3.ZERO, "look": 0.7})
	check_near(anim.look, 0.0, 0.02, "not while lying on the ground")


func test_a_teleport_hangs_the_gear_still() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.6, func(t): return {"pos": Vector3(0, 0, t * t * 10.0)})
	anim.step(DT, {"pos": Vector3(100, 0, 0)})
	for bone in anim.dangle:
		check((anim.dangle[bone] as Vector2).length() < 0.05, "%s still after a snap" % bone)
