extends TestCase
## Walking round (Gloam._detour): a walker hunting someone on the far side of a workbench (a solid
## it can't beat down) steps round it instead of standing against it forever.

const DT := 0.05


func _bench_and_sides() -> Array:
	WorldGen.reset()
	Benches.publish([])
	BuildPieces.publish([])
	var bench: Dictionary = MoveSolids.all()[0]
	var c: Vector2 = bench.c
	var across := Vector2(-(bench.ax as Vector2).y, (bench.ax as Vector2).x)
	return [bench, c, across]


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y), p.y)


func _hunt_across(walker_id_parity: int) -> Dictionary:
	var b := _bench_and_sides()
	var c: Vector2 = b[1]
	var across: Vector2 = b[2]
	var g := Gloam.new_state()
	g.next_id = walker_id_parity
	var w := Gloam.rise(g, _ground(c - across * (MoveSolids.BENCH_HALF.y + MoveSolids.WALKER_RADIUS + 0.1)), 0.0, 1)
	w.state = "hunt"
	w.prey = 1
	var me := {"id": 1, "pos": _ground(c + across * 1.6)}
	var t := 0.0
	var reached := -1.0
	while t < 12.0:
		t += DT
		Gloam.step(g, [me], [], t, DT, false)
		check(not MoveSolids.overlaps(b[0], w.pos), "never inside the bench")
		if str(w.state) == "grab" or Vector2(w.pos.x - me.pos.x, w.pos.z - me.pos.z).length() <= Gloam.blow_start("walker"):
			reached = t
			break
	return {"w": w, "reached": reached}


func test_it_walks_round_a_bench_to_you() -> void:
	var r := _hunt_across(0)
	check(float(r.reached) > 0.0, "it got round the bench to us (at %.1f s)" % float(r.reached))
	check(int((r.w as Dictionary).get("detours", 0)) >= 1, "by stepping round it")


func test_either_side() -> void:
	var r := _hunt_across(1)
	check(float(r.reached) > 0.0, "the other way round works too (at %.1f s)" % float(r.reached))


func test_a_bashable_wall_is_still_beaten_on() -> void:
	# Building 5 stays: a wall it can break is beaten on, not walked round (test_gameplay_build_bash
	# covers the bash itself); _detour only runs when nothing in the way can be beaten down.
	var w := {"id": 4}
	Gloam._detour(w, 1.0)
	check(is_equal_approx(float(w.detour_until), 1.0 + Gloam.DETOUR_SECONDS), "a detour starts")
	check_eq(float(w.detour_side), 1.0, "even ids go one way first")
	Gloam._detour(w, 1.0 + Gloam.DETOUR_SECONDS * 0.6)
	check_eq(float(w.detour_side), -1.0, "still stuck halfway through: the other way")
