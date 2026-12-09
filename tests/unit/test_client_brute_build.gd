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
