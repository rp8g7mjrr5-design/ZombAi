extends TestCase
## The sack bots' answer to a "none" (main went red on #676, 2026-12-15: gameplay_sack opened its
## sack three times from 1.4 m with something between, and the server, now asking ReachSight,
## rightly said "none" each time). After a "none" the bots walk right up onto the sack (CLOSE)
## and open it from there. This pins why that works: with a wall beside the sack, the far side
## at the bots' usual 1.4 m is out of sight, but standing CLOSE to the sack on any side the
## wall leaves open is always in reach. On Ashgrove with a built wall; puts the lists back.

const SackBehaviour := preload("res://tests/bot_test/behaviours/gameplay_sack.gd")
const IslandSackBehaviour := preload("res://tests/bot_test/behaviours/gameplay_island_sack.gd")
const NightBehaviour := preload("res://tests/bot_test/behaviours/qa_night_walkers.gd")


## An open spot on Ashgrove where a foundation can go (as test_gameplay_reach_sight finds one).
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


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y), p.y)


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])


func test_the_bots_step_closer_than_they_stop() -> void:
	check(SackBehaviour.CLOSE < SackBehaviour.REACH, "gameplay_sack steps closer after a none")
	check(IslandSackBehaviour.CLOSE < IslandSackBehaviour.REACH, "gameplay_island_sack steps closer after a none")
	check(NightBehaviour.SACK_CLOSE < NightBehaviour.SACK_REACH, "qa_night_walkers steps closer after a none")
	for c in [SackBehaviour.CLOSE, IslandSackBehaviour.CLOSE, NightBehaviour.SACK_CLOSE]:
		check(float(c) >= 0.3, "not closer than a bot's walk can stop (%.2f)" % float(c))


func test_close_to_the_sack_is_in_reach_where_far_is_not() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	var st := BuildPieces.new_state()
	var bench := {"pos": _ground(at + Vector2(6.0, 0.0))}
	var f := BuildPieces.plan(st, "Fern", "foundation", at, 0.0, bench)
	check(f.ok, "foundation: %s" % f.get("reason", ""))
	BuildPieces.add(st, f)
	var w := BuildPieces.plan(st, "Fern", "wall", at + BuildPieces.axes(0.0)[1] * 1.3, 0.0, bench)
	check(w.ok, "wall: %s" % w.get("reason", ""))
	BuildPieces.add(st, w)
	BuildPieces.publish(BuildPieces.list(st))
	# The sack lies just inside the wall; the walk back came from outside.
	var sack := _ground(at + Vector2(0, 0.9))
	var far := _ground(at + Vector2(0, 0.9 + SackBehaviour.REACH))
	check(not ReachSight.clear(far, sack), "from 1.4 m outside the wall: out of sight (the CI failure)")
	# The open sides: across the floor from the wall (-z), and along it (+x, -x).
	for i in [0, 4, 5, 6, 7]:
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
		var q := at + Vector2(0, 0.9) + dir * SackBehaviour.CLOSE
		check(ReachSight.clear(_ground(q), sack), "standing CLOSE on side %d reaches the sack" % i)
	_clear()

