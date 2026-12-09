extends TestCase
## Gameplay: Building 3, the rules of the timber pieces (BuildPieces) and how they stand in the
## world (MoveSolids): the first foundation sets a 3 m grid, the rest snap to it, walls stand
## on foundations, lids on walls, everything within reach of your bench; walls stop you, a
## doorway lets you through, and you step up onto a foundation. On Ashgrove; puts the lists back.


## An open, gently sloped spot on Ashgrove away from nodes, ruins and benches.
func _open() -> Vector2:
	for r in range(0, 400):
		var a := float(r) * 0.7
		var p := Vector2(-34.0 + cos(a) * r * 0.5, 30.0 + sin(a) * r * 0.5)
		var probe := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", p, 0.0, {"pos": Vector3(p.x, 0, p.y)})
		if probe.ok:
			var ok := true
			for du in [-1, 0, 1]:
				for dv in [-1, 0, 1]:
					var q := p + Vector2(du, dv) * BuildPieces.CELL
					var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
					if not rq.ok or float(rq.piece.legs) > 0.45: # flat enough to step up onto from any side
						ok = false
			if ok:
				return p
	check(false, "found an open spot")
	return Vector2.ZERO


func _bench(at: Vector2) -> Dictionary:
	return {"pos": Vector3(at.x + 6.0, Terrain.height(at.x + 6.0, at.y), at.y)}


func _build(state: Dictionary, kind: String, aim: Vector2, yaw: float, bench: Dictionary) -> Dictionary:
	var r := BuildPieces.plan(state, "Fern", kind, aim, yaw, bench)
	check(r.ok, "%s set down at %s: %s" % [kind, aim, r.reason])
	return BuildPieces.add(state, r) if r.ok else {}


func _publish(state: Dictionary) -> void:
	BuildPieces.publish(BuildPieces.list(state))


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_the_first_foundation_sets_the_grid() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	check_eq(BuildPieces.plan(st, "Fern", "wall", at, 0.0, bench).reason, "no_support", "a wall needs a foundation first")
	check_eq(BuildPieces.plan(st, "Fern", "foundation", at, 0.0, {}).reason, "no_bench", "you build near your own bench")
	var f := _build(st, "foundation", at, 0.4, bench)
	var base := BuildPieces.base_of(st, "fern")
	check((base.origin as Vector2).distance_to(at) < 0.001 and is_equal_approx(float(base.turn), 0.4), "its spot and turn are free and set the grid")
	check_eq(f.cell, Vector2i.ZERO, "cell 0, 0")
	var lo := INF
	var hi := -INF
	for su in [-0.5, 0.0, 0.5]:
		for sv in [-0.5, 0.0, 0.5]:
			var ax := BuildPieces.axes(0.4)
			var q: Vector2 = at + ax[0] * (su * 3.0) + ax[1] * (sv * 3.0)
			hi = maxf(hi, Terrain.height(q.x, q.y))
			lo = minf(lo, Terrain.height(q.x, q.y))
	check_near(float(f.y), hi + BuildPieces.LIFT, 0.001, "level at the highest ground under it")
	check_near(float(f.legs), float(f.y) - lo, 0.001, "legs down to the lowest")
	# The next snaps: aim a little off the next cell and it lands square on it.
	var ax := BuildPieces.axes(0.4)
	var g := _build(st, "foundation", at + ax[0] * 3.4 + ax[1] * 0.3, 0.0, bench)
	check_eq(g.cell, Vector2i(1, 0), "the next one snaps to the grid")
	check(absf(float(g.y) - float(f.y)) <= BuildPieces.NEIGHBOUR_STEP, "near level with the first")
	check_eq(BuildPieces.plan(st, "Fern", "foundation", at + ax[0] * 0.2, 0.0, bench).reason, "taken", "one piece per spot")
	_clear()


func test_walls_lids_and_their_support() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	var f := _build(st, "foundation", at, 0.0, bench)
	var ax := BuildPieces.axes(0.0)
	check_eq(BuildPieces.plan(st, "Fern", "floor", at, 0.0, bench).reason, "no_support", "a floor needs a wall under it")
	var w := _build(st, "wall", at + ax[0] * 1.3, 0.0, bench)
	check_eq([w.cell, w.side], [Vector2i.ZERO, 0], "aimed near the +u edge: that edge")
	check_near(float(w.y), float(f.y), 0.001, "standing on the foundation")
	# The same edge named from the cell beyond is the same spot.
	check_eq(BuildPieces.plan(st, "Fern", "wall", at + ax[0] * 1.7, 0.0, bench).reason, "taken", "the shared edge is one spot")
	var d := _build(st, "doorway", at - ax[1] * 1.3, 0.0, bench)
	check_eq([d.cell, d.side], [Vector2i(0, -1), 1], "a doorway on the -v edge, named from the lower cell")
	check_eq(BuildPieces.plan(st, "Fern", "wall", at + ax[0] * 7.6, 0.0, bench).reason, "no_support", "no foundation either side: no wall")
	var lid := _build(st, "floor", at, 0.0, bench)
	check_near(float(lid.y), float(f.y) + BuildPieces.WALL_H, 0.001, "a floor sits a storey up")
	check_eq(BuildPieces.plan(st, "Fern", "roof", at + ax[0] * 9.0 + ax[1] * 6.0, 0.0, bench).reason, "no_support", "a roof over open ground: nothing holds it")
	# The wall on cell 0's +u edge is also cell 1's -u edge: it holds a roof over cell 1.
	var roof := _build(st, "roof", at + ax[0] * 3.0, PI * 0.5, bench)
	check_eq(roof.cell, Vector2i(1, 0), "the roof over the next cell")
	check_eq(int(roof.side), 0, "falling the way you faced (+u)")
	check_near(float(roof.y), float(w.y) + BuildPieces.WALL_H, 0.001, "on the wall's top")
	check_eq(BuildPieces.count_of(st, "FERN"), 5, "five pieces")
	_clear()


func test_the_rules_say_no() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	check_eq(BuildPieces.plan(st, "Fern", "foundation", at + Vector2(40, 0), 0.0, bench).reason, "far", "out of reach of your bench")
	check_eq(BuildPieces.plan(st, "Fern", "tower", at, 0.0, bench).reason, "kind", "no such piece")
	var spawn := Crafting.workbench_xz()
	check_eq(BuildPieces.plan(st, "Fern", "foundation", spawn, 0.0, {"pos": Crafting.workbench_pos()}).reason, "bench", "not on a workbench")
	var node: Dictionary = ResourceNodes.all()[0]
	var np := Vector2(node.pos.x, node.pos.z)
	check_eq(BuildPieces.plan(st, "Fern", "foundation", np, 0.0, {"pos": node.pos}).reason, "node", "not on a resource node")
	check(BuildPieces.can_pay({"pine_wood": 4, "stone": 2}, "foundation"), "a foundation is 4 pine and 2 stone")
	check(not BuildPieces.can_pay({"pine_wood": 3, "stone": 2}, "foundation"), "short of pine: no")
	check(not BuildPieces.can_pay({}, "tower"), "nothing pays for nothing")
	_clear()


func test_the_wire_round_trip() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	_build(st, "foundation", at, 0.3, bench)
	_build(st, "wall", at + BuildPieces.axes(0.3)[1] * 1.4, 0.0, bench)
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st))
	var want := BuildPieces.list(st)
	check_eq(back.size(), 2, "both pieces")
	for i in back.size():
		check_eq(back[i].kind, want[i].kind, "kind kept")
		check((back[i].pos as Vector3).distance_to(want[i].pos) < 0.01, "where it stands")
		check_near(float(back[i].turn), float(want[i].turn), 0.0001, "turned the same")
	# A restart: rows back through restore land in the same cells.
	var again := BuildPieces.new_state()
	for p in want:
		var r := BuildPieces.restore(again, str(p.owner), str(p.kind), p.pos, float(p.turn), float(p.legs))
		check(not r.is_empty(), "%s restored" % p.kind)
	var relist := BuildPieces.list(again)
	for i in relist.size():
		check((relist[i].pos as Vector3).distance_to(want[i].pos) < 0.01, "%s back where it was" % relist[i].kind)
	_clear()


func test_walls_stop_you_and_doorways_let_you_through() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	_build(st, "foundation", at, 0.0, bench)
	_build(st, "foundation", at + Vector2(0, 3), 0.0, bench)
	_build(st, "wall", at + Vector2(1.4, 0), 0.0, bench) # the +u edge of cell (0, 0): x = at.x + 1.5
	_build(st, "doorway", at + Vector2(1.4, 3), 0.0, bench) # the +u edge of cell (0, 1)
	_publish(st)
	# From the far side of the wall, walking -x at the wall: stopped.
	var p := Vector3(at.x + 3.5, Terrain.height(at.x + 3.5, at.y), at.y)
	for i in 120:
		p = Movement.step(p, Vector2(-1, 0), GameConfig.TICK_DT)
	check(p.x > at.x + 1.5, "the wall stops you on its far side (x %.2f, wall at %.2f)" % [p.x - at.x, 1.5])
	# Through the doorway: you end up inside, standing on the foundation.
	var q := Vector3(at.x + 3.5, Terrain.height(at.x + 3.5, at.y + 3.0), at.y + 3.0)
	for i in 120:
		if q.x < at.x:
			break # inside, in the middle of the floor
		q = Movement.step(q, Vector2(-1, 0), GameConfig.TICK_DT)
	check(q.x < at.x + 1.0, "through the doorway (x %.2f)" % (q.x - at.x))
	var top := float((BuildPieces.list(st)[1]).pos.y)
	check_near(q.y, top, 0.01, "stepped up onto the floor inside")
	_clear()


func test_a_lid_overhead_lets_you_walk_under() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	_build(st, "foundation", at, 0.0, bench)
	_build(st, "wall", at + Vector2(0, 1.4), 0.0, bench)
	_build(st, "floor", at, 0.0, bench)
	_publish(st)
	var p := Vector3(at.x - 4.0, Terrain.height(at.x - 4.0, at.y - 0.5), at.y - 0.5)
	for i in 90:
		p = Movement.step(p, Vector2(1, 0), GameConfig.TICK_DT)
	check(p.x > at.x, "walked in under the floor above (x %.2f)" % (p.x - at.x))
	check(p.y < float(BuildPieces.list(st)[0].pos.y) + 0.01, "standing on the foundation, not on the lid")
	_clear()
