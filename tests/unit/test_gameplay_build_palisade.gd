extends TestCase
## Gameplay: the palisade (base building milestone 2, "Stake your land"; BuildPieces' palisade).
## A 3 m run of stakes on your own claimed land, no foundation: across your view, or on from the
## end of one of yours; walkers beat on it like a wall. On Ashgrove; puts lists back.

const Claim := preload("res://tests/unit/test_gameplay_build_claim.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


## A state with Fern's claim set down at an open spot, and that spot's bench: [state, at, bench].
func _claimed() -> Array:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var r := BuildPieces.plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), 0.0, bench)
	check(r.ok, "Fern's stone: %s" % r.reason)
	BuildPieces.add(st, r)
	BuildPieces.publish(BuildPieces.list(st))
	return [st, at, bench]


## A spot on Fern's land where a run across yaw 0 and the next one on from its +x end both fit.
func _run_spot(st: Dictionary, at: Vector2, bench: Dictionary) -> Vector2:
	for i in 80:
		var a := float(i) * 0.9
		var p := at + Vector2(cos(a), sin(a)) * (6.0 + float(i % 8) * 2.5)
		var r := BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench)
		if not r.ok:
			continue
		var r2 := BuildPieces.plan(st, "Fern", "palisade", p + Vector2(3.5, 0.0), 0.0, bench)
		var r3 := BuildPieces.plan(st, "Fern", "palisade", p + Vector2(-3.5, 0.0), 0.0, bench)
		if r2.ok and r3.ok:
			return p
	check(false, "found ground for a palisade on Fern's land")
	return at


func test_a_palisade_needs_your_own_land() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	check(BuildPieces.is_free("palisade") and BuildPieces.bashable("palisade"), "set freely, but bashed like a wall")
	var none := BuildPieces.plan(BuildPieces.new_state(), "Fern", "palisade", at, 0.0, bench)
	check_eq(none.reason, "no_claim", "no claim, no palisade")
	check(BuildPieces.refusal_text("no_claim").contains("boundary stone"), "the line says what to do")
	var s := _claimed()
	var st: Dictionary = s[0]
	var far := BuildPieces.plan(st, "Fern", "palisade", at + Vector2(2.0 + BuildPieces.CLAIM_RADIUS + 3.0, 0.0), 0.0, bench)
	check_eq(far.reason, "far", "not past the claim's edge")
	var ash_bench := {"pos": Vector3(at.x - 8.0, Terrain.height(at.x - 8.0, at.y), at.y)}
	check_eq(BuildPieces.plan(st, "Ash", "palisade", at - Vector2(5, 0), 0.0, ash_bench).reason, "claimed", "not on Fern's land")
	_clear()


func test_runs_join_end_to_end() -> void:
	var s := _claimed()
	var st: Dictionary = s[0]
	var bench: Dictionary = s[2]
	var p := _run_spot(st, s[1], bench)
	var r := BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench)
	check(r.ok, "the first run: %s" % r.reason)
	var first := BuildPieces.add(st, r)
	check(is_equal_approx(float(first.rot), 0.0), "across your view (yaw 0 runs along x)")
	check((first.at as Vector2).distance_to(p) < 0.01, "where you aim")
	BuildPieces.publish(BuildPieces.list(st))
	check_eq(BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench).reason, "taken", "not on top of the first")
	# Aimed past its +x end: the next run starts at that end and runs towards the aim.
	var end: Vector2 = BuildPieces.palisade_ends(first)[1]
	var aim := end + Vector2(2.0, 0.5)
	var r2 := BuildPieces.plan(st, "Fern", "palisade", aim, 1.3, bench)
	check(r2.ok, "the next run: %s" % r2.reason)
	if r2.ok:
		var second := BuildPieces.add(st, r2)
		var ends: Array = BuildPieces.palisade_ends(second)
		check((ends[0] as Vector2).distance_to(end) < 0.01, "it starts where the first ends")
		var dir := (aim - end).normalized()
		check((ends[1] as Vector2).distance_to(end + dir * BuildPieces.PALISADE_HALF.x * 2.0) < 0.01, "and runs towards the aim")
		BuildPieces.publish(BuildPieces.list(st))
		# That joint is taken: a third aimed by it goes on from the first run's other end only
		# if that is nearer; here nothing free is in reach.
		check(is_nan(BuildPieces.palisade_end_near(st, "fern", end).x), "two runs meeting leave no free end there")
		var other: Vector2 = BuildPieces.palisade_ends(first)[0]
		check(BuildPieces.palisade_end_near(st, "fern", other + Vector2(-1, 0)).distance_to(other) < 0.01, "the far end is free")
	_clear()


func test_walkers_beat_on_a_palisade() -> void:
	var s := _claimed()
	var st: Dictionary = s[0]
	var bench: Dictionary = s[2]
	var p := _run_spot(st, s[1], bench)
	var run := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench))
	BuildPieces.publish(BuildPieces.list(st))
	# A walker coming straight at it from +z (the run lies along x) meets it.
	var feet := Vector3(p.x, Terrain.height(p.x, p.y + 0.6), p.y + 0.6)
	check_eq(BuildPieces.blocking(feet, Vector2(0, -1), 0.45), int(run.id), "a walker heading in beats on it")
	check(not BuildPieces.can_upgrade(run), "not built up in stone")
	check_eq(BuildPieces.max_hp("palisade"), BuildPieces.HP, "timber hit points")
	var blows := 0
	while st.pieces.has(int(run.id)) and blows < 100:
		BuildPieces.damage(st, int(run.id), BuildPieces.BASH_DAMAGE)
		blows += 1
	check_eq(blows, int(BuildPieces.HP / BuildPieces.BASH_DAMAGE), "it breaks after as many blows as a wall")
	check_eq(BuildPieces.refund("palisade", 10.0), BuildPieces.COST.palisade, "all back within the minute")
	_clear()


func test_a_palisade_on_the_wire_drawn_and_saved() -> void:
	var s := _claimed()
	var st: Dictionary = s[0]
	var bench: Dictionary = s[2]
	var p := _run_spot(st, s[1], bench)
	var run := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench))
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern"))
	var mine: Array = back.filter(func(q): return str(q.kind) == "palisade")
	check_eq(mine.size(), 1, "a palisade on the wire")
	if mine.is_empty():
		_clear()
		return
	check(absf(float(mine[0].legs) - float(run.legs)) < 0.01, "with the rise of the ground along it")
	var parts := BuildPieceProps.parts(mine[0])
	check(parts.size() >= BuildPieceProps.PALISADE_STAKES and parts.size() <= BuildPieceProps.MAX_PARTS,
		"stakes, points and rails within the ghost's boxes (%d)" % parts.size())
	var b: Dictionary = BuildPieces.boxes(mine[0])[0]
	check(float(b.y1) >= float(run.y) + float(run.legs) + BuildPieces.PALISADE_H - 0.01, "solid to its top")
	# A restart: the table keeps where it stands and its turn; the rise comes back from the ground.
	var again := BuildPieces.new_state()
	var claim := BuildPieces.claim_of(st, "fern")
	BuildPieces.restore(again, "fern", "claim", Vector3((claim.at as Vector2).x, float(claim.y), (claim.at as Vector2).y), float(claim.rot))
	var r := BuildPieces.restore(again, "fern", "palisade", Vector3(p.x, float(run.y), p.y), float(run.rot))
	check(not r.is_empty(), "comes back")
	check(absf(float(r.legs) - float(run.legs)) < 0.01, "with the same rise (%.2f, %.2f)" % [float(r.legs), float(run.legs)])
	check(BuildPieces.mine_state(back).pieces.values().any(func(q): return str(q.kind) == "palisade"), "the client's ghost plans against it")
	_clear()


func test_the_wheel_reaches_the_palisade() -> void:
	check(BuildMode.WHEEL.has("palisade"), "on the wheel")
	check_eq(BuildMode.step("claim", 1), "palisade", "after the boundary stone")
	check_eq(BuildMode.step("palisade", 1), "gate", "then its gate")
	check_eq(BuildMode.step("gate", 1), "foundation", "and round to the foundation")
	check(BuildMode.hint_text("palisade", "").begins_with("Palisade (4 pine wood, 1 plant fibre)"), BuildMode.hint_text("palisade", ""))


func test_a_gate_hangs_in_a_run_and_opens() -> void:
	var s := _claimed()
	var st: Dictionary = s[0]
	var bench: Dictionary = s[2]
	var p := _run_spot(st, s[1], bench)
	var run := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "palisade", p, 0.0, bench))
	BuildPieces.publish(BuildPieces.list(st))
	var end: Vector2 = BuildPieces.palisade_ends(run)[1]
	var r := BuildPieces.plan(st, "Fern", "gate", end + Vector2(1.5, 0.0), 0.0, bench)
	check(r.ok, "a gate on from the run: %s" % r.reason)
	if not r.ok:
		_clear()
		return
	var gate := BuildPieces.add(st, r)
	check(((BuildPieces.palisade_ends(gate)[0]) as Vector2).distance_to(end) < 0.01, "joined to the run's end")
	check(BuildPieces.bashable("gate") and BuildPieces.max_hp("gate") == BuildPieces.DOOR_HP, "bashed, and gives first like a door")
	var near := Vector3((gate.at as Vector2).x, float(gate.y), (gate.at as Vector2).y + 1.0)
	check_eq(int(BuildPieces.door_near(st, "fern", near).get("id", -1)), int(gate.id), "E by it finds the gate")
	check(BuildPieces.door_near(st, "ash", near).is_empty(), "nobody else's")
	check_eq(BuildMode.door_text(gate), "[E] Open the gate", "the prompt names the gate")
	# Shut, the opening is solid; open, the way through is clear.
	var mid := Vector3((gate.at as Vector2).x, float(gate.y) + 1.0, (gate.at as Vector2).y)
	var shut: Dictionary = BuildPieces.list(st).filter(func(q): return int(q.id) == int(gate.id))[0]
	check_eq(BuildPieces.boxes(shut).size(), 3, "shut: three boxes, the gate across the gap")
	gate.open = true
	var wire := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")).filter(func(q): return str(q.kind) == "gate")
	check_eq(wire.size(), 1, "the gate on the wire")
	check(bool(wire[0].open), "open on the wire")
	check(absf(float(wire[0].legs) - float(gate.legs)) < 0.01, "with its rise as well (%.2f)" % float(wire[0].legs))
	var bs := BuildPieces.boxes(wire[0])
	var gap := Vector2(mid.x, mid.z)
	var blocked := false
	for b in bs:
		var rel: Vector2 = gap - (b.c as Vector2)
		if absf(rel.dot(b.ax)) <= (b.half as Vector2).x and absf(rel.dot(Vector2(-(b.ax as Vector2).y, (b.ax as Vector2).x))) <= (b.half as Vector2).y:
			blocked = true
	check(not blocked, "open: nothing stands in the gap")
	for q in [wire[0], shut]:
		var n := BuildPieceProps.parts(q).size()
		check(n > 8 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	_clear()


func test_no_run_goes_under_a_floor() -> void:
	var s := _claimed()
	var st: Dictionary = s[0]
	var at: Vector2 = s[1]
	var bench: Dictionary = s[2]
	var f := BuildPieces.plan(st, "Fern", "foundation", at, 0.0, bench)
	check(f.ok, "a foundation: %s" % f.reason)
	if f.ok:
		BuildPieces.add(st, f)
		BuildPieces.publish(BuildPieces.list(st))
		check_eq(BuildPieces.plan(st, "Fern", "palisade", at, 0.0, bench).reason, "taken", "not through the deck")
		check_eq(BuildPieces.plan(st, "Fern", "gate", at, 0.0, bench).reason, "taken", "nor a gate")
	_clear()
