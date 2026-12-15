extends TestCase
## No searching through walls (owner playtest, 2026-12-15): a crate, chest, sack or body on the
## far side of a wall is out of reach (ReachSight), however close it lies, and the server refuses
## the search. One on your side, or one you reach over a crate or a bench for, still counts. On
## Ashgrove with a built wall; puts the piece and bench lists back.

const ServerScript := preload("res://server/server.gd")


## An open spot on Ashgrove where a foundation can go (as test_gameplay_arrow_walls finds one).
func _open() -> Vector2:
	for r in range(0, 400):
		var a := float(r) * 0.7
		var p := Vector2(-34.0 + cos(a) * r * 0.5, 30.0 + sin(a) * r * 0.5)
		var ok := true
		for dv in [-2, -1, 0, 1, 2]:
			var q := p + Vector2(0, dv) * BuildPieces.CELL
			var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
			if not rq.ok or float(rq.piece.legs) > 0.45:
				ok = false
		if ok:
			return p
	check(false, "found an open spot")
	return Vector2.ZERO


## A foundation at `at` with a wall on its +z edge, published for MoveSolids.
func _wall(at: Vector2) -> void:
	var st := BuildPieces.new_state()
	var bench := {"pos": Vector3(at.x + 6.0, Terrain.height(at.x + 6.0, at.y), at.y)}
	var f := BuildPieces.plan(st, "Fern", "foundation", at, 0.0, bench)
	check(f.ok, "foundation: %s" % f.get("reason", ""))
	BuildPieces.add(st, f)
	var w := BuildPieces.plan(st, "Fern", "wall", at + BuildPieces.axes(0.0)[1] * 1.3, 0.0, bench)
	check(w.ok, "wall: %s" % w.get("reason", ""))
	BuildPieces.add(st, w)
	BuildPieces.publish(BuildPieces.list(st))


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y), p.y)


func test_a_wall_between_you_and_the_crate_hides_it() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	var outside := _ground(at + Vector2(0, 3.2)) # the wall stands about 1.5 m in from here
	var inside := _ground(at + Vector2(0, 0.9))
	var spot := {"ruin_id": 3, "index": 0, "kind": "crate", "pos": inside, "rot": 0.0}
	check(ReachSight.clear(outside, inside), "nothing built: in reach")
	check(not Loot.nearest([spot], outside).is_empty(), "nothing built: offered")
	_wall(at)
	check(not ReachSight.clear(outside, inside), "the wall stands between")
	check(Loot.nearest([spot], outside).is_empty(), "so the crate behind it isn't offered")
	check(not Loot.nearest([spot], outside, Loot.REACH, false).is_empty(), "though it is within arm's length")
	var same_side := _ground(at + Vector2(0, -0.8))
	check(ReachSight.clear(same_side, inside), "from inside the room it is in reach")
	check(not Loot.nearest([spot], same_side).is_empty(), "and offered")
	_clear()


func test_a_hidden_crate_does_not_shadow_one_in_reach() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	_wall(at)
	var me := _ground(at + Vector2(0, 2.4))
	var hidden := {"ruin_id": 3, "index": 0, "kind": "crate", "pos": _ground(at + Vector2(0, 0.9)), "rot": 0.0}
	var open := {"ruin_id": 3, "index": 1, "kind": "sack", "pos": _ground(at + Vector2(2.2, 2.4)), "rot": 0.0}
	check_eq(str(Loot.nearest([hidden, open], me).kind), "sack", "the nearer crate is walled off: the sack it is")
	_clear()


func test_the_crate_itself_and_a_bench_never_block() -> void:
	WorldGen.reset()
	_clear()
	var box := {"c": Vector2(0, 2), "ax": Vector2(1, 0), "half": Vector2(0.4, 0.33), "y0": 0.0, "y1": 2.0}
	check(ReachSight._inside(box, Vector2(0, 2)), "the crate's middle is inside its own box")
	check(not ReachSight._inside(box, Vector2(0, 0)), "you are not")
	var bench: Dictionary = MoveSolids.all()[0]
	var c: Vector2 = bench.c
	var across := Vector2(-(bench.ax as Vector2).y, (bench.ax as Vector2).x)
	var a := _ground(c - across * 1.1)
	var b := _ground(c + across * 1.1)
	check(ReachSight.clear(a, b), "over the spawn bench (%.2f m high) you reach" % MoveSolids.BENCH_TOP)
	_clear()


func test_the_server_refuses_a_search_through_the_wall() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	_wall(at)
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "Finder"})
	var outside := _ground(at + Vector2(0, 3.2))
	ch.x = outside.x
	ch.y = outside.y
	ch.z = outside.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	srv.loot_spots = [{"ruin_id": 3, "index": 1, "kind": "chest", "pos": _ground(at + Vector2(0, 0.9)), "rot": 0.0}]
	srv.loot_ruins = [{"id": 3, "grade": 1}]
	var r: Dictionary = srv.search_start(1)
	check(not r.ok, "refused through the wall")
	check_eq(str(r.reason), "none", "as if nothing were there to search")
	srv.free()
	_clear()


## Every loot spot on an island (every ruin kind and the landing beaches) still has somewhere
## free to stand within reach of it with nothing between: walls hide crates from outside, never
## from their own room. Rings round each spot, not a grid, to stay quick.
func test_every_spot_on_an_island_can_be_searched_from_its_own_side() -> void:
	WorldGen.configure(1126, 3000.0, 4)
	var bad: Array = []
	for s in RuinLayout.all_loot_spots():
		var sp: Vector3 = s.pos
		var ok := false
		for ring in [0.8, 1.2, 1.6, 2.0]:
			for i in 24:
				var a := TAU * float(i) / 24.0
				var x: float = sp.x + cos(a) * float(ring)
				var z: float = sp.z + sin(a) * float(ring)
				var p := Vector3(x, Terrain.height(x, z), z)
				if MoveSolids.push_out(p).distance_to(p) < 0.001 and ReachSight.clear(p, sp):
					ok = true
					break
			if ok:
				break
		if not ok:
			bad.append("%s %s at %s" % [s.get("ruin_id", "?"), s.kind, str(sp)])
	check(bad.is_empty(), "every spot can be searched from somewhere free: %s" % str(bad))
	WorldGen.reset()


func test_a_slumped_townhouse_floor_is_ducked_under_not_a_wall() -> void:
	var slumped := {"name": "townhouse_floor", "layer": "RuinWood",
		"xform": Transform3D(Basis(Vector3.FORWARD, 0.45) * Basis.from_scale(Vector3(3.3, 0.1, 3.0)), Vector3(0, 1.1, 0))}
	check(MoveSolids.ruin_part_box(slumped).is_empty(), "the slope fills no box")
