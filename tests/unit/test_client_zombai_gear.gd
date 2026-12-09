extends TestCase
## Client stream: a Zombai's hanging gear (ZombaiGear) swings on the traveller's springs.


func _run(gear: ZombaiGear, from: Vector3, vel: Vector3, seconds: float, pose := {}) -> Vector3:
	var dt := 1.0 / 60.0
	var p := from
	var t := 0.0
	while t < seconds:
		p += vel * dt
		gear.step(p, 0.0, pose.duplicate(), dt)
		t += dt
	return p


func test_still_gear_hangs_still() -> void:
	var g := ZombaiGear.new()
	_run(g, Vector3.ZERO, Vector3.ZERO, 1.0)
	for bone in AvatarAnimator.DANGLES:
		check((g.dangle[bone] as Vector2).length() < 0.001, "%s hangs straight" % bone)


func test_a_lurch_and_a_stop_swing_the_sheath() -> void:
	var g := ZombaiGear.new()
	var p := _run(g, Vector3.ZERO, Vector3.ZERO, 0.2)
	var most := 0.0
	var dt := 1.0 / 60.0
	for i in 30: # lurches off forward (+z, the way it faces at yaw 0)
		p += Vector3(0, 0, 1.6) * dt
		g.step(p, 0.0, {}, dt)
		most = maxf(most, absf((g.dangle["Sheath"] as Vector2).x))
	check(most > 0.005, "the sheath is left behind as it sets off (%.4f rad)" % most)
	for i in 120:
		g.step(p, 0.0, {}, dt)
	check((g.dangle["Sheath"] as Vector2).length() < 0.01, "and settles once it stands")
	for bone in AvatarAnimator.DANGLES:
		var d: Dictionary = AvatarAnimator.DANGLES[bone]
		var a: Vector2 = g.dangle[bone]
		check(a.x >= float(d.pitch[0]) - 0.0001 and a.x <= float(d.pitch[1]) + 0.0001, "%s stays off the body" % bone)


func test_a_blow_kicks_it_and_a_teleport_does_not() -> void:
	var g := ZombaiGear.new()
	_run(g, Vector3.ZERO, Vector3.ZERO, 0.5)
	g.kick()
	g.step(Vector3.ZERO, 0.0, {}, 1.0 / 60.0)
	check((g.dangle["Pouch"] as Vector2).x > 0.01, "the pouch flies back from the blow")
	var h := ZombaiGear.new()
	_run(h, Vector3.ZERO, Vector3.ZERO, 0.5)
	h.step(Vector3(30, 0, 0), 0.0, {}, 1.0 / 60.0)
	check((h.dangle["Sheath"] as Vector2).length() < 0.001, "a jump in the feed swings nothing")


func test_figures_draw_the_swing() -> void:
	# ZombaiFigures writes the gear into the pose it applies, not the pose it blends
	var f := {"pose": {"Spine": Vector3(0.1, 0, 0)}}
	var figs := ZombaiFigures.new()
	var out: Dictionary = figs._with_gear(f, "walk", Vector3.ZERO, 0.0, INF, 1.0 / 60.0)
	check(out.has("Sheath") and not (f.pose as Dictionary).has("Sheath"), "the swing rides on a copy")
	check(figs._with_gear(f, "down", Vector3.ZERO, 0.0, INF, 1.0 / 60.0) == f.pose, "a body that's down lies still")
	figs.free()
