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
