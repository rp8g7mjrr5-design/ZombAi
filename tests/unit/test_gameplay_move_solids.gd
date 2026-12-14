extends TestCase
## Gameplay: Building 1, movement solids (MoveSolids). Travellers and walkers walk round the
## workbenches instead of through them, sliding along the side they meet; a dodge stops at one;
## someone a bench was set down on steps out. On Ashgrove; puts the bench list back.


func _bench() -> Dictionary:
	return MoveSolids.all()[0]


## A point `d` metres out from the spawn bench's centre along its own axes (x along its length).
func _from_bench(along: float, across: float) -> Vector3:
	var s := _bench()
	var ax: Vector2 = s.ax
	var c: Vector2 = (s.c as Vector2) + ax * along + Vector2(-ax.y, ax.x) * across
	return Vector3(c.x, Terrain.height(c.x, c.y), c.y)


func _walk(from: Vector3, dir: Vector2, seconds: float) -> Vector3:
	var p := from
	var dt := GameConfig.TICK_DT
	for i in int(seconds / dt):
		p = Movement.step(p, dir, dt)
	return p


func test_the_bench_box_is_the_drawn_bench() -> void:
	WorldGen.reset()
	Benches.publish([])
	check_near(MoveSolids.BENCH_HALF.x, Workbench.TOP_LENGTH * 0.5, 0.001, "as long as the drawn top")
	check_near(MoveSolids.BENCH_HALF.y, Workbench.TOP_DEPTH * 0.5, 0.001, "as deep as the drawn top")
	check_near(MoveSolids.BENCH_TOP, Workbench.TOP_HEIGHT, 0.001, "as high")
	check_near(MoveSolids.spawn_bench_rot(), float(Workbench.spot().rot), 0.0001, "turned as it is drawn")
	check_eq(MoveSolids.all().size() - MoveSolids.tree_solids().size() - MoveSolids.flora_solids().size() - MoveSolids.node_solids().size(), 1, "on its own (past the forest's trunks), the spawn bench is the one solid")
	check((_bench().c as Vector2).distance_to(Vector2(Crafting.workbench_pos().x, Crafting.workbench_pos().z)) < 0.001, "where it stands")


func test_walking_into_the_bench_stops_at_its_side() -> void:
	WorldGen.reset()
	Benches.publish([])
	var s := _bench()
	var start := _from_bench(0.0, -4.0)
	var across: Vector2 = Vector2(-(s.ax as Vector2).y, (s.ax as Vector2).x)
	var end := _walk(start, across, 2.0)
	var reached := Vector2(end.x, end.z) - (s.c as Vector2)
	var gap := absf(reached.dot(across)) - MoveSolids.BENCH_HALF.y
	check_near(gap, MoveSolids.BODY_RADIUS, 0.02, "head on, you stop with your body against its side (%.3f m off)" % gap)
	check(not MoveSolids.overlaps(s, end), "and never inside it")


func test_walking_at_an_angle_slides_along_it() -> void:
	WorldGen.reset()
	Benches.publish([])
	var s := _bench()
	var ax: Vector2 = s.ax
	var across := Vector2(-ax.y, ax.x)
	var start := _from_bench(-0.5, -1.5)
	var dir := (across + ax * 0.6).normalized()
	var end := _walk(start, dir, 1.5)
	var moved := Vector2(end.x - start.x, end.z - start.z)
	check(moved.dot(ax) > 1.0, "you slide along its length (%.2f m)" % moved.dot(ax))
	check(not MoveSolids.overlaps(s, end), "outside it all the way")
	var past := _walk(end, dir, 2.0)
	check((Vector2(past.x, past.z) - (s.c as Vector2)).dot(across) > MoveSolids.BENCH_HALF.y, "and round its end onto the far side")


func test_someone_a_bench_was_set_down_on_steps_out() -> void:
	WorldGen.reset()
	Benches.publish([])
	var at := Crafting.workbench_pos() + Vector3(20.0, 0.0, 6.0)
	at.y = Terrain.height(at.x, at.z)
	var stand := at + Vector3(0.3, 0.0, 0.1)
	check_eq(Movement.step(stand, Vector2.ZERO, GameConfig.TICK_DT), Terrain.clamp_to_world(stand), "no bench there yet: you stand where you are")
	Benches.publish([{"id": 7, "pos": at, "rot": 0.4}])
	check_eq(MoveSolids.all().size() - MoveSolids.tree_solids().size() - MoveSolids.flora_solids().size() - MoveSolids.node_solids().size(), 2, "a bench a player set down is solid at once")
	var out := Movement.step(stand, Vector2.ZERO, GameConfig.TICK_DT)
	check(not MoveSolids.overlaps(MoveSolids.all()[1], out), "standing still inside it, you step out")
	check(Vector2(out.x - stand.x, out.z - stand.z).length() < 1.0, "by the short way")
	Benches.publish([])
	check_eq(MoveSolids.all().size() - MoveSolids.tree_solids().size() - MoveSolids.flora_solids().size() - MoveSolids.node_solids().size(), 1, "taken away, it is gone from the solids")


func test_a_dodge_ends_against_the_bench() -> void:
	WorldGen.reset()
	Benches.publish([])
	var s := _bench()
	var ax: Vector2 = s.ax
	var across := Vector2(-ax.y, ax.x)
	var start := _from_bench(0.0, -2.0)
	var d := Dodge.start(atan2(across.x, across.y), 0.0)
	var p := start
	var t := 0.0
	while t < 1.0:
		t += 1.0 / 60.0
		p = Dodge.advance(d, p, t)
	check(not MoveSolids.overlaps(s, p), "the roll stops at the bench, not through it")
	check((Vector2(p.x, p.z) - (s.c as Vector2)).dot(across) < 0.0, "on the side it started")


func test_walkers_go_round_it_too() -> void:
	WorldGen.reset()
	Benches.publish([])
	var s := _bench()
	var across := Vector2(-(s.ax as Vector2).y, (s.ax as Vector2).x)
	var start := _from_bench(0.1, -3.0)
	var w := {"pos": start}
	for i in 60:
		Gloam._place(w, Gloam._flat(w.pos) + across * 0.1)
		check(not MoveSolids.overlaps(s, w.pos, MoveSolids.WALKER_RADIUS), "a walker never stands in the bench")
	check(Vector2(w.pos.x, w.pos.z).distance_to(Vector2(start.x, start.z)) > 1.0, "it still moved")


func test_far_off_and_over_the_top_change_nothing() -> void:
	WorldGen.reset()
	Benches.publish([])
	var far := Crafting.workbench_pos() + Vector3(40.0, 0.0, 0.0)
	check_eq(MoveSolids.push_out(far), far, "nowhere near a bench, nothing moves")
	var above := _from_bench(0.0, 0.0) + Vector3(0.0, MoveSolids.BENCH_TOP + 0.05, 0.0)
	check_eq(MoveSolids.push_out(above), above, "a body above the top (on a roof, later) isn't pushed")
	var start := Time.get_ticks_usec()
	for i in 10000:
		MoveSolids.push_out(far + Vector3(float(i % 50), 0.0, 0.0))
	var us := float(Time.get_ticks_usec() - start) / 10000.0
	check(us < 20.0, "a query away from the solids is cheap (%.1f us)" % us)
