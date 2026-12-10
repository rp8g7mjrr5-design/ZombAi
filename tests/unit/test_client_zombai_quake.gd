extends TestCase
## Client stream: the quake (ZombaiFigures.quake_threw): a brute's slam that throws others down
## lands with a deeper thump, once a slam; a plain slam doesn't.


func _entry(id: int, x: float, z: float, st: String, kind: String) -> Array:
	return [float(id), x, z, 0.0, float(Gloam.STATES.find(st)), 0.0, float(Gloam.KIND_ORDER.find(kind))]


func _run(second_falls: bool) -> int:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array(_entry(11, 0.0, 0.0, "grab", "brute") + _entry(12, 0.0, 2.1, "stagger", "walker")), 0.0)
	for i in 5:
		figs.sync(view, 0.016 * i, 0.016)
	view.feed(PackedFloat32Array(_entry(11, 0.0, 0.0, "recover", "brute") + _entry(12, 0.0, 2.1, "trip" if second_falls else "stagger", "walker")), 0.2)
	for i in 10:
		figs.sync(view, 0.2 + 0.016 * i, 0.016)
	var n := figs.quakes
	figs.clear()
	figs.free()
	return n


func test_where_it_throws() -> void:
	check(ZombaiFigures.quake_threw(Vector3.ZERO, 0.0, Vector3(0, 0, Gloam.QUAKE_AT)), "right where its fists land")
	check(not ZombaiFigures.quake_threw(Vector3.ZERO, 0.0, Vector3(0, 0, -2.0)), "behind it")
	check(not ZombaiFigures.quake_threw(Vector3.ZERO, 0.0, Vector3(0, 0, Gloam.QUAKE_AT + Gloam.QUAKE_RADIUS + 1.0)), "too far")


func test_the_quake_thumps_once() -> void:
	check_eq(_run(true), 1, "a slam that threw one down: the quake's thump")
	check_eq(_run(false), 0, "a plain slam: only its own thump")
