extends TestCase
## Gameplay: the spiked barricade (roadmap Phase 3, base defence; BuildPieces' barricade). A low
## log of crossed stakes set freely on your own claimed land; a walker that beats on it tears
## itself on the spikes and, most nights, dies there first. On Ashgrove; puts lists back.

const Palisade := preload("res://tests/unit/test_gameplay_build_palisade.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_a_barricade_on_your_land() -> void:
	var pal: TestCase = Palisade.new()
	var s: Array = pal._claimed()
	var st: Dictionary = s[0]
	var at: Vector2 = s[1]
	var bench: Dictionary = s[2]
	check(BuildPieces.is_free("barricade") and BuildPieces.bashable("barricade"), "set freely, bashed like a wall")
	check_eq(BuildPieces.plan(BuildPieces.new_state(), "Fern", "barricade", at, 0.0, bench).reason, "no_claim", "no claim, no barricade")
	var r := {}
	for i in 80:
		var a := float(i) * 0.9
		var p := at + Vector2(cos(a), sin(a)) * (5.0 + float(i % 8) * 2.0)
		r = BuildPieces.plan(st, "Fern", "barricade", p, 0.0, bench)
		if r.ok:
			break
	check(r.get("ok", false), "found ground for a barricade on Fern's land: %s" % r.get("reason", ""))
	if not r.get("ok", false):
		_clear()
		return
	var b := BuildPieces.add(st, r)
	check_eq(BuildPieces.max_hp("barricade"), BuildPieces.BARRICADE_HP, "its own toughness")
	BuildPieces.publish(BuildPieces.list(st))
	var listed: Dictionary = BuildPieces.list(st).filter(func(p): return str(p.kind) == "barricade")[0]
	check_eq(BuildPieces.boxes(listed).size(), 1, "one box to walk round")
	var n := BuildPieceProps.parts(listed).size()
	check(n >= 5 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	check(BuildMode.WHEEL.has("barricade") and BuildMode.AIM.has("barricade"), "on the wheel")
	# Saved and loaded, it stands on the same ground.
	var back := BuildPieces.new_state()
	BuildPieces.restore(back, "Fern", "claim", Vector3(at.x + 2.0, Terrain.height(at.x + 2.0, at.y), at.y), 0.0)
	var again := BuildPieces.restore(back, "Fern", "barricade", Vector3((b.at as Vector2).x, float(b.y), (b.at as Vector2).y), float(b.rot))
	check(not again.is_empty(), "loads back")
	if not again.is_empty():
		check(absf(float(again.legs) - float(b.legs)) < 0.01, "on the same legs")
	_clear()


func test_the_spikes_tear_a_walker() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, Vector3(0, 0, 0), 0.0, -1, "walker")
	var hp := float(w.hp)
	check(not BuildPieces.spike(g, int(w.id), 1.0), "one blow doesn't kill it")
	check(absf(float(w.hp) - (hp - BuildPieces.SPIKE_DAMAGE)) < 0.01, "but it bleeds")
	var blows := 1
	while not BuildPieces.spike(g, int(w.id), 1.0) and blows < 100:
		blows += 1
	blows += 1
	check(Gloam.get_by_id(g, int(w.id)).is_empty(), "torn down on the stakes")
	check_eq(int(g.downs), 1, "counted as a down")
	check(blows * BuildPieces.BASH_DAMAGE < BuildPieces.BARRICADE_HP, "a lone walker dies before the barricade breaks (%d blows)" % blows)
	check(not BuildPieces.spike(g, 999, 1.0), "nobody there, nothing")


## Aimed near the free end of one of yours, a barricade carries on from it, end to end, the
## way you aim (as a palisade runs); an end two already share is taken.
func test_barricades_run_end_to_end() -> void:
	var pal: TestCase = Palisade.new()
	var s: Array = pal._claimed()
	var st: Dictionary = s[0]
	var at: Vector2 = s[1]
	var bench: Dictionary = s[2]
	var b := {}
	for i in 80:
		var a := float(i) * 0.9
		var r := BuildPieces.plan(st, "Fern", "barricade", at + Vector2(cos(a), sin(a)) * (5.0 + float(i % 8) * 2.0), 0.0, bench)
		if not r.ok:
			continue
		var ends := BuildPieces.barricade_ends(r.piece)
		var on := (ends[0] as Vector2) + ((ends[0] as Vector2) - (r.piece.at as Vector2)).normalized() * 0.9
		BuildPieces.add(st, r)
		BuildPieces.publish(BuildPieces.list(st))
		var r2 := BuildPieces.plan(st, "Fern", "barricade", on, 2.0, bench)
		if r2.ok:
			b = {"first": r.piece, "second": r2, "end": ends[0], "free": ends[1]}
			break
		st.pieces.erase(int(r.piece.id))
		BuildPieces.publish(BuildPieces.list(st))
	check(not b.is_empty(), "found ground for two in a row")
	if b.is_empty():
		_clear()
		return
	var end: Vector2 = b.end
	check(BuildPieces.barricade_end_near(st, "fern", end + Vector2(0.5, 0.3)) == end, "the end near the aim")
	var second: Dictionary = b.second.piece
	var meets := BuildPieces.barricade_ends(second).any(func(e): return (e as Vector2).distance_to(end) < 0.05)
	check(meets, "the second starts where the first ends")
	check(absf(wrapf(float(second.rot) - float(b.first.rot), -PI * 0.5, PI * 0.5)) < 0.01, "and carries on in line (aimed straight on)")
	BuildPieces.add(st, b.second)
	check(BuildPieces.barricade_end_near(st, "fern", end).distance_to(end) > 0.05 or is_nan(BuildPieces.barricade_end_near(st, "fern", end).x), "a shared end is taken")
	check(not is_nan(BuildPieces.barricade_end_near(st, "fern", b.free).x), "the far end is still free")
	_clear()


## The client hears the stakes bite: a blow on a spiked barricade (its hit points drop between
## lists) smacks the walker as well as thudding the boards; a blow on a wall only thuds.
func test_you_hear_the_stakes_bite_back() -> void:
	var st := BuildPieces.new_state()
	var bar := BuildPieces.restore(st, "fern", "barricade", Vector3(0, 1, 0), 0.0)
	var wall := BuildPieces.restore(st, "fern", "foundation", Vector3(10, 1, 0), 0.0)
	var bp := BuiltPieces.new()
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.bites, 0, "nothing yet")
	wall.hp = 300.0
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.bites, 0, "a blow on boards: only the thud")
	bar.hp = 200.0
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.bites, 1, "a blow on the stakes bites back")
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.bites, 1, "no blow, no bite")
	check(bp._bite_stream() != null, "the smack is made")
	bp.free()
	BuildPieces.publish([])


## Each end of the log stands on a post driven into the ground under it, so two barricades that
## meet at a corner meet on posts, not on two log ends in the air.
func test_its_log_rests_on_end_posts() -> void:
	var at := Vector3(12.0, 0.0, -7.0)
	at.y = Terrain.height(at.x, at.z)
	var p := {"id": 1, "kind": "barricade", "pos": at, "turn": 0.3, "legs": 0.0}
	var parts := BuildPieceProps.parts(p)
	check(parts.size() <= BuildPieceProps.MAX_PARTS, "in budget (%d boxes)" % parts.size())
	var ends := []
	for e in [-1.0, 1.0]:
		var local := Vector3(e * (BuildPieces.BARRICADE_HALF.x - BuildPieceProps.BARRICADE_POST * 0.5), 0, 0)
		ends.append(at + Basis(Vector3.UP, 0.3) * local)
	for end in ends:
		var posts: Array = parts.filter(func(q):
			var x: Transform3D = q.xform
			return Vector2(x.origin.x - end.x, x.origin.z - end.z).length() < 0.02 and x.basis.get_scale().y > 0.5)
		check_eq(posts.size(), 1, "a post under each end")
		if posts.size() == 1:
			var x: Transform3D = posts[0].xform
			var bottom := x.origin.y - x.basis.get_scale().y * 0.5
			var top := x.origin.y + x.basis.get_scale().y * 0.5
			check(bottom < Terrain.height(end.x, end.z), "driven into the ground")
			check(top > at.y + 0.55, "up past the log")
