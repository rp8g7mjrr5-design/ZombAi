extends TestCase
## Ducking under a low door (LowDoor, AvatarClips.duck): on the real island your drawn head goes
## under a log hut's lintel at a walk and at a run, nobody ducks at a wall, and the feet stay put.

const SEED := 1126
const DT := 1.0 / 60.0
const HEAD_TOP := 0.24 ## m from the head bone to the top of the hair


## The top of the head over the soles, metres, in `pose` (its middle, front and back corners).
func _head_top(pose: Dictionary) -> float:
	var sk := AvatarSkeleton.build()
	AvatarAnimator.apply_pose(sk, pose)
	var head := sk.get_bone_global_pose(sk.find_bone("Head"))
	var top := maxf((head * Vector3(0.0, HEAD_TOP, 0.0)).y,
		maxf((head * Vector3(0.0, HEAD_TOP * 0.8, 0.08)).y, (head * Vector3(0.0, HEAD_TOP * 0.8, -0.09)).y))
	sk.free()
	return top


func _foot(pose: Dictionary, s: String) -> Vector3:
	var sk := AvatarSkeleton.build()
	AvatarAnimator.apply_pose(sk, pose)
	var at := sk.get_bone_global_pose(sk.find_bone(s + "Foot")).origin
	sk.free()
	return at


func test_the_duck_takes_off_what_it_is_asked_and_the_feet_stay() -> void:
	for p in [AvatarClips.gait(0.0, 0.0), AvatarClips.gait(0.15, 1.8), AvatarClips.gait(0.6, 5.0)]:
		for m in [0.1, 0.17, 0.3]:
			var low: Dictionary = (p as Dictionary).duplicate()
			AvatarClips.duck(low, m)
			var off := _head_top(p) - _head_top(low)
			check(off > m - 0.03 and off < m + 0.08, "asked for %.2f m, the head dips %.2f" % [m, off])
			for s in ["Left", "Right"]:
				check(_foot(p, s).distance_to(_foot(low, s)) < 0.03, "%s foot stays put" % s)
	var p := AvatarClips.gait(0.3, 1.0)
	var same: Dictionary = p.duplicate()
	AvatarClips.duck(same, 0.0)
	check_eq(same, p, "no duck changes nothing")


## A beam over the way, a wall behind it, and a wall whose top logs lean over your shoulder.
func test_a_beam_is_ducked_and_a_wall_is_not() -> void:
	var beam := func(z: float, y0: float, y1: float) -> Dictionary:
		return {"source": "ruin", "pos": Vector3(0.0, 0.0, z), "reach": 0.3, "columns": [[0.3, y0, y1, 0.0, 0.0]]}
	var on := Vector2(0.0, 3.0)
	check_eq(LowDoor.dip_under([beam.call(0.0, 1.66, 1.92)], Vector3.ZERO), 1.8 + LowDoor.ROOM - 1.66, "under it")
	check(LowDoor.dip_under([beam.call(0.9, 1.66, 1.92)], Vector3.ZERO, on) > 0.1, "coming up to it")
	check_eq(LowDoor.dip_under([beam.call(0.9, 1.66, 1.92)], Vector3.ZERO), 0.0, "standing short of it")
	check_eq(LowDoor.dip_under([beam.call(0.9, 1.66, 1.92)], Vector3.ZERO, -on), 0.0, "walking away")
	check_eq(LowDoor.dip_under([beam.call(-0.4, 0.0, 2.0)], Vector3.ZERO, on), 0.0, "a wall at your back")
	check_eq(LowDoor.dip_under([beam.call(0.0, 2.3, 2.5)], Vector3.ZERO), 0.0, "a tall door")
	check_eq(LowDoor.dip_under([beam.call(0.8, 1.66, 1.92), beam.call(0.8, 0.9, 1.2)], Vector3.ZERO, on), 0.0,
		"a wall's top log over its lower ones")
	check(LowDoor.dip_under([beam.call(0.0, 1.66, 1.92), beam.call(0.0, 0.0, 0.3)], Vector3.ZERO) > 0.1, "a low sill underfoot")


## Every log hut's door on the island: the drawn head clears the lintel, walking and running,
## and is up again outside.
func test_your_head_goes_under_every_log_huts_lintel() -> void:
	WorldGen.configure(SEED, 3000.0, 4)
	WorldSolids.set_all(WorldSolids.landmark_solids()) # the ruins alone: a whole build rolls the forest too
	var doors := 0
	var worst := -INF
	var stooped := 0
	for r in Ruins.all():
		if not RuinLayout.has_plan(str(r.kind)):
			continue
		for piece in RuinLayout.plan(r).pieces:
			if piece.piece != "hut":
				continue
			doors += 1
			for pace in [1.8, 5.0]:
				var got := _through(r, piece, pace)
				worst = maxf(worst, got.over)
				stooped += int(got.end > got.asked + 0.05)
	check(doors >= 10, "the island has log huts (%d)" % doors)
	check(worst < 0.0, "the head clears every lintel (worst %.3f m into it)" % worst)
	check_eq(stooped, 0, "and comes back up outside")
	WorldSolids.reset()
	WorldGen.reset()


## Out through the door at `pace`: the most the head top was over the lintel's underside while
## under it, and the duck left 2 m outside.
func _through(r: Dictionary, piece: Dictionary, pace: float) -> Dictionary:
	var hz: float = (piece.size as Vector2).y * 0.5
	var at := func(z: float) -> Vector3:
		return RuinLayout.to_world(r, (piece.pos as Vector2) + Vector2(piece.door_x, z).rotated(-float(piece.rot)))
	var a: Vector3 = at.call(hz - 1.4)
	var b: Vector3 = at.call(hz + 3.0)
	var door: Vector3 = at.call(hz)
	var lintel := INF
	for part in RuinParts.parts(r):
		var o: Vector3 = part.xform.origin
		if part.name == "hut_log" and o.y - door.y > 1.6 and o.y - door.y < 2.2 \
				and Vector2(o.x - door.x, o.z - door.z).length() < 3.0:
			lintel = minf(lintel, o.y - RuinParts.HUT_LOG * 0.5)
	var anim := AvatarAnimator.new()
	var way := (b - a) * Vector3(1.0, 0.0, 1.0)
	var yaw := atan2(way.x, way.z)
	var over := -INF
	var n := int(way.length() / (pace * DT))
	for i in n:
		var p := a.lerp(b, float(i) / n)
		p.y = Terrain.height(p.x, p.z)
		anim.step(DT, {"pos": p, "yaw": yaw, "ground": Callable(Terrain, "height")})
		if Vector2(p.x - door.x, p.z - door.z).length() < 0.25:
			over = maxf(over, p.y + _head_top(anim.pose()) - lintel)
	# An orchard's hut has apple boughs outside: up means no lower than what hangs there asks.
	return {"over": over, "end": anim.duck, "asked": LowDoor.new().dip(b, Vector2(way.x, way.z).normalized() * pace)}
