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


func test_walkers_stand_on_a_hillside() -> void:
	# across a slope (ground rising to its left) one foot is lifted and the hips sink to the other
	var figs := ZombaiFigures.new()
	var hill := func(x: float, _z: float) -> float: return 0.35 * x
	figs.ground = hill
	var pose := ZombaiBody.shamble(0.0, 0.0, 0.0, 1.0)
	var f := {"pose": pose, "kind": "walker", "plant": 1.0}
	var out: Dictionary = figs._on_ground(f, pose, "walk", Vector3.ZERO, 0.0, 1.0, 1.0 / 60.0)
	check(out != f.pose and not (f.pose as Dictionary).is_empty(), "the feet ride on a copy")
	var lifted := (out.LeftUpperLeg as Vector3).x - (pose.get("LeftUpperLeg", Vector3.ZERO) as Vector3).x
	check(absf(lifted) > 0.02, "the uphill leg bends to reach the hill (%.3f rad)" % lifted)
	check((out.root_pos as Vector3).y < (pose.get("root_pos", Vector3.ZERO) as Vector3).y - 0.01, "the hips sink to the downhill foot")
	var flat := func(_x: float, _z: float) -> float: return 0.0
	figs.ground = flat
	var same: Dictionary = figs._on_ground(f, pose, "walk", Vector3.ZERO, 0.0, 1.0, 1.0 / 60.0)
	check((same.get("root_pos", Vector3.ZERO) as Vector3).is_equal_approx(pose.get("root_pos", Vector3.ZERO)), "on flat ground nothing changes")
	figs.ground = hill
	var g := {"pose": pose, "kind": "walker", "plant": 1.0}
	for i in 30:
		figs._on_ground(g, pose, "down", Vector3.ZERO, 0.0, 1.0, 1.0 / 60.0)
	check(float(g.plant) == 0.0, "a body going down lets go of the ground, eased")
	var lope := SprinterBody.lope(0.0, 0.0, 0.0, 1.0)
	var sp := {"pose": lope, "kind": "sprinter", "plant": 1.0}
	var sp_out: Dictionary = figs._on_ground(sp, lope, "walk", Vector3.ZERO, 0.0, 1.0, 1.0 / 60.0)
	check((sp_out.root_pos as Vector3).y < (lope.get("root_pos", Vector3.ZERO) as Vector3).y - 0.01, "the sprinter stands on the hill too")
	var walker_sink := (pose.get("root_pos", Vector3.ZERO) as Vector3).y - (out.root_pos as Vector3).y
	var sprinter_sink := (lope.get("root_pos", Vector3.ZERO) as Vector3).y - (sp_out.root_pos as Vector3).y
	check(sprinter_sink < walker_sink + 0.05, "its longer legs reach with less sink (%.3f against %.3f)" % [sprinter_sink, walker_sink])
	figs.free()


func test_the_dead_lean_into_a_bend_too() -> void:
	for dir: float in [1.0, -1.0]:
		var g := ZombaiGear.new()
		var v := 7.0
		var w: float = 1.4 * dir
		var t := 0.0
		var pose := {}
		while t < 1.5:
			var pos := Vector3(v / w * (1.0 - cos(w * t)), 0.0, v / w * sin(w * t))
			pose = g.step(pos, w * t, {}, 1.0 / 60.0)
			t += 1.0 / 60.0
		check(g.momentum.y * dir > 0.05, "a sprinter banks into its bend (%.3f)" % g.momentum.y)
		check((pose.Root as Vector3).z * dir < -0.05, "the whole body tilts about its feet (%s)" % pose.Root)
		check(absf((pose.Neck as Vector3).z) < absf((pose.Root as Vector3).z), "the head kept level-ish")
	var h := ZombaiGear.new()
	var t2 := 0.0
	while t2 < 1.0:
		h.step(Vector3(0, 0, 0.5 * 14.0 * t2 * t2), 0.0, {}, 1.0 / 60.0, false)
		t2 += 1.0 / 60.0
	check(h.momentum == Vector2.ZERO, "no lean while it staggers, trips or grabs")
