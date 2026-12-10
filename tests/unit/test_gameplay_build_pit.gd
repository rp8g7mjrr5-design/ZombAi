extends TestCase
## Gameplay: the stake pit (vision, "Defences": pit traps; BuildPieces' pit). Dug on your own
## claimed land on level ground; a Zombai that walks over it goes in, takes the stakes and lies
## there for your swing; one at a time. On Ashgrove; puts lists back.

const Palisade := preload("res://tests/unit/test_gameplay_build_palisade.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


## [state, pit] with Fern's pit dug on Fern's land, or [state, {}].
func _dug() -> Array:
	var pal: TestCase = Palisade.new()
	var s: Array = pal._claimed()
	var st: Dictionary = s[0]
	var at: Vector2 = s[1]
	var bench: Dictionary = s[2]
	for i in 120:
		var a := float(i) * 0.9
		var q := at + Vector2(cos(a), sin(a)) * (4.0 + float(i % 10) * 2.0)
		var r := BuildPieces.plan(st, "Fern", "pit", q, 0.0, bench)
		if r.ok:
			return [st, BuildPieces.add(st, r)]
	check(false, "found level ground for a pit on Fern's land")
	return [st, {}]


func test_a_pit_on_your_land() -> void:
	check(BuildPieces.is_free("pit") and not BuildPieces.bashable("pit"), "set freely; walkers don't beat on it")
	var d := _dug()
	var st: Dictionary = d[0]
	var pit: Dictionary = d[1]
	if pit.is_empty():
		_clear()
		return
	check_eq(float(pit.legs), 0.0, "dug in level")
	BuildPieces.publish(BuildPieces.list(st))
	var listed: Dictionary = BuildPieces.list(st).filter(func(p): return str(p.kind) == "pit")[0]
	var bs := BuildPieces.boxes(listed)
	check(bs.size() == 1 and bool(bs[0].top) and float(bs[0].y1) - float(bs[0].y0) < BuildPieces.BEDROLL_H, "a rim you walk across")
	var n := BuildPieceProps.parts(listed).size()
	check(n >= 8 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	check(BuildMode.WHEEL.has("pit") and BuildMode.AIM.has("pit"), "on the wheel")
	var at: Vector2 = pit.at
	var bench := {"pos": Vector3(at.x + 2.0, Terrain.height(at.x + 2.0, at.y), at.y)}
	var none := BuildPieces.plan(BuildPieces.new_state(), "Fern", "pit", at, 0.0, bench)
	check_eq(none.reason, "no_claim", "no claim, no pit")
	_clear()


func test_a_walker_falls_in() -> void:
	var d := _dug()
	var st: Dictionary = d[0]
	var pit: Dictionary = d[1]
	if pit.is_empty():
		_clear()
		return
	var g := Gloam.new_state()
	var at: Vector2 = pit.at
	var off := Gloam.rise(g, Vector3(at.x + 3.0, 0.0, at.y), 0.0)
	off.state = "hunt"
	var w := Gloam.rise(g, Vector3(at.x + 0.3, 0.0, at.y - 0.2), 0.0)
	w.state = "hunt"
	var busy := {}
	var r := BuildPieces.spring_pits(st, g, 10.0, busy)
	check_eq(r.size(), 1, "one goes in")
	check_eq(str(w.state), "trip", "it goes over")
	check_eq(str(off.state), "hunt", "the one beside it doesn't")
	check(absf(float(w.hp) - (Gloam.max_hp("walker") - BuildPieces.PIT_DAMAGE)) < 0.01, "the stakes bite")
	# While it lies there, the next walks over it.
	var next := Gloam.rise(g, Vector3(at.x - 0.2, 0.0, at.y + 0.2), 10.0)
	next.state = "hunt"
	check(BuildPieces.spring_pits(st, g, 11.0, busy).is_empty(), "one at a time")
	next.state = "hunt"
	var later := BuildPieces.spring_pits(st, g, 10.0 + Gloam.TRIP_SECONDS + 0.1, busy)
	check_eq(later.size(), 1, "free again once it's up")
	# A worn one dies on the stakes.
	var worn := Gloam.rise(g, Vector3(at.x, 0.0, at.y), 20.0)
	worn.state = "hunt"
	worn.hp = BuildPieces.PIT_DAMAGE
	var dead := BuildPieces.spring_pits(st, g, 30.0, busy)
	var mine: Array = dead.filter(func(x): return int(x.walker) == int(worn.id))
	check(mine.size() == 1 and bool(mine[0].down), "dies on the stakes")
	check(Gloam.get_by_id(g, int(worn.id)).is_empty(), "and is gone")
	_clear()


## The client hears and sees it: a walker that goes over on your stakes crunches and throws
## splinters out of the pit; one that goes over anywhere else (a haymaker, a stumble) doesn't.
func test_the_stakes_crunch_when_one_goes_in() -> void:
	var d := _dug()
	var st: Dictionary = d[0]
	var pit: Dictionary = d[1]
	if pit.is_empty():
		_clear()
		return
	var listed := BuildPieces.list(st)
	var bp := BuiltPieces.new()
	bp.sync(listed)
	var at: Vector2 = pit.at
	var y := float(listed.filter(func(p): return str(p.kind) == "pit")[0].pos.y)
	check(BuildPieces.over_pit(at, float(pit.rot), at + Vector2(0.5, -0.5)), "its middle is over it")
	check(not BuildPieces.over_pit(at, float(pit.rot), at + Vector2(1.2, 0.0)), "a step beside it isn't")
	check(not bp.pit_sprung(Vector3(at.x + 3.0, y, at.y)), "over three metres off: no crunch")
	check_eq(bp.flying(), 0, "and no splinters")
	check(bp.pit_sprung(Vector3(at.x + 0.3, y, at.y - 0.2)), "over the pit: the stakes take it")
	check_eq(bp.pits_sprung, 1, "heard once")
	check_eq(bp.flying(), BuiltPieces.PIT_SPLINTERS, "splinters fly out of it")
	bp._process(1.0)
	check_eq(bp.flying(), 0, "down and gone within a second")
	check(not bp.pit_sprung(Vector3(at.x, y + 4.0, at.y)), "a walker on a floor above it isn't in it")
	bp.free()
	_clear()
