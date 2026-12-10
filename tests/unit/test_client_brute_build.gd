extends TestCase
## Client stream: the brute's own bulk (Carved.brute_style): a heavy build under a man's head,
## not a walker scaled up whole.


## The furthest `axis` (0 x, 2 z) reach of `st`'s carved figure between heights y0 and y1 (m, before any node scale).
func _reach(st: Dictionary, y0: float, y1: float, axis: int) -> float:
	var w := 0.0
	for p in (Carved.geometry(st).verts as PackedVector3Array):
		if p.y > y0 and p.y < y1:
			w = maxf(w, absf(p[axis]))
	return w


func test_the_brute_wears_the_broadest_build() -> void:
	for v in ZombaiBody.VARIANTS:
		var b := Carved.brute_style(v)
		var w := Carved.zombai_style(v)
		check_eq(float(b.bulk), float(Carved.BUILDS[Carved.BUILDS.size() - 1]), "the heaviest build")
		check(b.zombai, "still one of the Zombai")
		check_eq(int(b.face), int(w.face), "the walker's face")
		check(RealBody.key_of(RealBody.shape_of(b)) != RealBody.key_of(RealBody.shape_of(w)) or float(w.bulk) == float(b.bulk),
			"its own near body")


func test_bulk_goes_to_the_body_not_the_head() -> void:
	for v in ZombaiBody.VARIANTS:
		var chest := _reach(Carved.brute_style(v), 1.1, 1.35, 2) / _reach(Carved.zombai_style(v), 1.1, 1.35, 2) * ZombaiFigures.BRUTE_SCALE.z
		var head := _reach(Carved.brute_style(v), 1.65, 1.8, 0) / _reach(Carved.zombai_style(v), 1.65, 1.8, 0) * ZombaiFigures.BRUTE_SCALE.x * ZombaiFigures.BRUTE_HEAD
		check(chest > head + 0.15, "a deep barrel of a chest under a man's head (%.2f against %.2f)" % [chest, head])
		check(chest >= 1.3, "heavier than the old walker scaled up (%.2f)" % chest)
		check(head > 1.05 and head < 1.2, "a big man's head, not a bobble (%.2f)" % head)


func test_a_brute_is_drawn_on_its_own_body() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	var view := ZombaiView.new()
	var wire := PackedFloat32Array([4.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find("hunt")), 0.0, float(Gloam.KIND_ORDER.find("brute")),
		11.0, 5.0, 0.0, 0.0, float(Gloam.STATES.find("hunt")), 0.0, 0.0])
	view.feed(wire, 0.0)
	figs.sync(view, 0.0, 0.016)
	var brute: Node3D = figs.get_node("Walker4")
	var walker: Node3D = figs.get_node("Walker11")
	check(brute.scale.is_equal_approx(ZombaiFigures.BRUTE_SCALE), "scaled tall")
	var mb: MeshInstance3D = brute.get_node("Skeleton/Mesh")
	var mw: MeshInstance3D = walker.get_node("Skeleton/Mesh")
	check(mb.mesh != mw.mesh, "its far figure is its own, not a walker's")
	var sk_b: Skeleton3D = brute.get_node("Skeleton")
	var sk_w: Skeleton3D = walker.get_node("Skeleton")
	check(sk_b.get_bone_pose_scale(sk_b.find_bone("Head")).is_equal_approx(Vector3.ONE * ZombaiFigures.BRUTE_HEAD), "its head scaled back")
	figs.sync(view, 0.5, 0.016)
	check(sk_b.get_bone_pose_scale(sk_b.find_bone("Head")).is_equal_approx(Vector3.ONE * ZombaiFigures.BRUTE_HEAD), "and it stays so as it moves")
	check(sk_w.get_bone_pose_scale(sk_w.find_bone("Head")).is_equal_approx(Vector3.ONE), "a walker's head is its own size")
	figs.clear()
	figs.free()


func test_the_brute_has_thick_arms_and_legs_not_wasted_ones() -> void:
	var b := RealBody.shape_of(Carved.brute_style(0))
	var w := RealBody.shape_of(Carved.zombai_style(0))
	check(b.brute and not w.brute, "the brute's near body knows it")
	var bp := RealBody.parts_of(b)
	check(bp.has("sleeves:%d:zb" % b.build) and bp.has("trousers:%d:zb" % b.build) and bp.has("body:%d:zb" % b.build),
		"its limbs and the rags over them are its own parts")
	check(bp.has("head:%d:%d:z" % [b.face, 1 if b.beard == 1 else 0]) and bp.has("eyes:z"), "its head is still a dead man's")
	check(not RealBody.parts_of(w).has("sleeves:%d:zb" % w.build), "a walker keeps its wasted limbs")
	var living := Carved.style({"body": 1}, 3)
	living.brute = true
	check(not RealBody.shape_of(living).brute, "only the dead are brutes")
	check(RealBody.BRUTE_LIMB > 1.0, "thicker than a living traveller's")
	# the upper arm, measured on the near body's distance function: thicker by the limb girth
	var arm_b: Callable = RealBody.part("body:%d:zb" % b.build).fn
	var arm_w: Callable = RealBody.part("body:%d" % b.build).fn
	var probe := Vector3(0.235, 1.18, 0.11) # in front of the left upper arm
	check(float(arm_b.call(probe)) < float(arm_w.call(probe)) - 0.006, "the brute's upper arm fills out toward the probe")


func test_the_far_brute_has_thick_limbs_too() -> void:
	var b := Carved.brute_style(2)
	var plain := b.duplicate()
	plain.brute = false
	var reach := func(st: Dictionary) -> float:
		var w := 0.0
		for p in (Carved.geometry(st).verts as PackedVector3Array):
			if p.y > 1.05 and p.y < 1.3:
				w = maxf(w, absf(p.x))
		return w
	check(float(reach.call(b)) > float(reach.call(plain)) + 0.002, "the arms stand out wider (%.3f against %.3f)" % [float(reach.call(b)), float(reach.call(plain))])
