extends TestCase
## Gameplay: the alarm drum (roadmap Phase 3, "a warning bell"; BuildPieces' drum). A hollowed
## ash log hung in a pine frame on your land with a tripline round it: a walker within
## DRUM_RANGE beats it for DRUM_RING, then it hangs quiet for DRUM_GAP. The server sends it as
## "open" in s2c_pieces and the client beats it, heard far. On Ashgrove; puts lists back.

const Palisade := preload("res://tests/unit/test_gameplay_build_palisade.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func _drum_on_land() -> Array:
	var pal: TestCase = Palisade.new()
	var s: Array = pal._claimed()
	var st: Dictionary = s[0]
	var at: Vector2 = s[1]
	var bench: Dictionary = s[2]
	for i in 80:
		var a := float(i) * 0.9
		var r := BuildPieces.plan(st, "Fern", "drum", at + Vector2(cos(a), sin(a)) * (5.0 + float(i % 8) * 2.0), 0.0, bench)
		if r.ok:
			return [st, BuildPieces.add(st, r), bench]
	return [st, {}, bench]


func test_a_drum_stands_on_your_land() -> void:
	check(BuildPieces.is_free("drum") and not BuildPieces.bashable("drum"), "set freely; walkers walk round it")
	check(BuildMode.WHEEL.has("drum") and BuildMode.AIM.has("drum"), "on the wheel")
	var s := _drum_on_land()
	var d: Dictionary = s[1]
	check(not d.is_empty(), "found ground for a drum on Fern's land")
	if d.is_empty():
		_clear()
		return
	check_eq(BuildPieces.plan(BuildPieces.new_state(), "Fern", "drum", d.at, 0.0, s[2]).reason, "no_claim", "no claim, no drum")
	var listed: Dictionary = BuildPieces.list(s[0]).filter(func(p): return str(p.kind) == "drum")[0]
	check_eq(BuildPieces.boxes(listed).size(), 1, "one box to walk round")
	var n := BuildPieceProps.parts(listed).size()
	check(n >= 6 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	var back := BuildPieces.from_wire(BuildPieces.to_wire(s[0], "Fern")).filter(func(p): return str(p.kind) == "drum")
	check(back.size() == 1 and not bool(back[0].open), "sent quiet")
	_clear()


func test_a_walker_at_the_line_beats_it() -> void:
	var s := _drum_on_land()
	var d: Dictionary = s[1]
	if d.is_empty():
		_clear()
		return
	var st: Dictionary = s[0]
	var at: Vector2 = d.at
	var g := Gloam.new_state()
	var far := Gloam.rise(g, Vector3(at.x + BuildPieces.DRUM_RANGE + 5.0, 0.0, at.y), 0.0, -1, "walker")
	var r := BuildPieces.beat_drums(st, g, 10.0)
	check((r[0] as Array).is_empty(), "a walker out past the line: quiet")
	far.pos = Vector3(at.x + BuildPieces.DRUM_RANGE - 1.0, 0.0, at.y)
	r = BuildPieces.beat_drums(st, g, 11.0)
	check_eq((r[0] as Array).size(), 1, "at the line: it beats")
	check(bool(d.open), "sounding")
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")).filter(func(p): return str(p.kind) == "drum")
	check(back.size() == 1 and bool(back[0].open), "sent sounding")
	check(absf(float(back[0].legs)) < 0.01, "on its own legs, not the gate's swing")
	r = BuildPieces.beat_drums(st, g, 11.0 + BuildPieces.DRUM_RING + 0.1)
	check_eq((r[1] as Array).size(), 1, "it falls quiet after DRUM_RING")
	check(not bool(d.open), "quiet")
	r = BuildPieces.beat_drums(st, g, 11.0 + BuildPieces.DRUM_RING + 0.2)
	check((r[0] as Array).is_empty(), "the line settles before it beats again")
	r = BuildPieces.beat_drums(st, g, 11.0 + BuildPieces.DRUM_GAP + 0.1)
	check_eq((r[0] as Array).size(), 1, "then the walker still there beats it again")
	# The client beats it once as it starts, heard far.
	var node := BuiltPieces.new()
	node.setup()
	var quiet: Dictionary = BuildPieces.list(st).filter(func(p): return str(p.kind) == "drum")[0].duplicate()
	quiet.open = false
	node.sync([quiet])
	check_eq(node.drums_beat, 0, "quiet in the first list")
	var loud := quiet.duplicate()
	loud.open = true
	node.sync([loud])
	check_eq(node.drums_beat, 1, "it starts: one beat")
	node.sync([loud])
	check_eq(node.drums_beat, 0, "still sounding: not again")
	node.free()
	var w := Sfx.alarm_drum()
	var peak := 0
	for i in w.data.size() / 2:
		peak = maxi(peak, absi(w.data.decode_s16(i * 2)))
	check(peak > 4000 and peak <= int(0.6 * 32767.0), "loud enough to carry, never harsh (peak %d)" % peak)
	_clear()
