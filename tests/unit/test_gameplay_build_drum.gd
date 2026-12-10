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
	# The map shows the beat: a ring from the drum's spot, fading over DRUM_HOLD.
	var heard: Dictionary = MapWindow.drum_beats.get(int(loud.id), {})
	check(not heard.is_empty(), "the map heard it")
	var t := float(heard.at)
	var marks := MapWindow.drum_marks(t + 5.0)
	check_eq(marks.size(), 1, "one drum on the map")
	check(marks[0].uv.distance_to(MapWindow.uv_of(loud.pos)) < 0.0001, "at the drum")
	check_eq(bool(marks[0].mine), bool(loud.get("mine", false)), "whose it is")
	var early := MapWindow.drum_ring(0.1)
	var late := MapWindow.drum_ring(MapWindow.DRUM_HOLD - 1.0 + 0.1)
	check(float(late[1]) < float(early[1]) * 0.1, "an old beat is faint")
	check(float(MapWindow.drum_ring(MapWindow.DRUM_PULSE * 0.9)[0]) > float(early[0]), "the ring spreads")
	check(MapWindow.drum_marks(t + MapWindow.DRUM_HOLD + 1.0).is_empty(), "gone after DRUM_HOLD")
	check(MapWindow.drum_beats.is_empty(), "and forgotten")
	var w := Sfx.alarm_drum()
	var peak := 0
	for i in w.data.size() / 2:
		peak = maxi(peak, absi(w.data.decode_s16(i * 2)))
	check(peak > 4000 and peak <= int(0.6 * 32767.0), "loud enough to carry, never harsh (peak %d)" % peak)
	_clear()


## E by your drum beats it by hand (calling your friends home): it sounds for everyone near,
## not again while it sounds or under DRUM_HAND_GAP after; nobody else's drum, and not from afar.
func test_you_beat_it_by_hand() -> void:
	var p := {"kind": "drum", "open": false}
	check(BuildPieces.beat_drum(p, 10.0) and bool(p.open), "it sounds")
	check(not BuildPieces.beat_drum(p, 10.5), "not while it sounds")
	p.open = false
	check(not BuildPieces.beat_drum(p, 10.0 + BuildPieces.DRUM_HAND_GAP - 0.1), "nor straight after")
	check(BuildPieces.beat_drum(p, 10.0 + BuildPieces.DRUM_HAND_GAP + 0.1), "then again")
	check_eq(BuildMode.drum_text({}), "", "no drum, no prompt")
	check_eq(BuildMode.drum_text({"kind": "drum"}, "E"), "[E] Beat the drum", "the prompt")
	# On the server, through c2s_place("beat").
	WorldGen.reset()
	var Bash := load("res://tests/unit/test_gameplay_build_bash.gd")
	var Doors := load("res://tests/unit/test_gameplay_build_doors.gd")
	var b: TestCase = Bash.new()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_build_drum_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = b._server(store)
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	check_eq(srv.beat_request(1).reason, "nothing", "no drum of yours here")
	BuildPieces.restore(srv.pieces, "Fern", "claim", Vector3(at.x + 4.0, Terrain.height(at.x + 4.0, at.y), at.y), 0.0)
	var drum := BuildPieces.restore(srv.pieces, "Fern", "drum", Vector3(at.x + 1.2, ch.y, at.y), 0.0)
	check(not drum.is_empty(), "a drum by you")
	srv._pieces_changed()
	var lists: int = srv.test_outbox.filter(func(m): return m[1] == "s2c_pieces").size()
	var r: Dictionary = srv.beat_request(1)
	check(r.ok, "beaten: %s" % r.text)
	check(bool(drum.open), "sounding")
	check_eq(srv.test_outbox.filter(func(m): return m[1] == "s2c_pieces").size(), lists + 1, "everyone gets the list that beats it")
	check_eq(srv.beat_request(1).reason, "sounding", "not again while it sounds")
	# The dead hear it too: a drum beat draws every walker within DRUM_NOISE that isn't busy.
	srv.gloam_on = true
	var near := Gloam.rise(srv.gloam, Vector3(at.x + 1.2 + srv.DRUM_NOISE - 5.0, 0.0, at.y), srv.now_seconds())
	var far := Gloam.rise(srv.gloam, Vector3(at.x + 1.2 + srv.DRUM_NOISE + 10.0, 0.0, at.y), srv.now_seconds())
	check(srv.DRUM_NOISE > Gloam.NOISE_RADIUS and srv.DRUM_NOISE > srv.BUILD_NOISE, "heard further than a swing or a hammer")
	drum.open = false
	drum.hand_at = -INF
	check(srv.beat_request(1).ok, "beaten again")
	check_eq(str(near.state), "drawn", "the one in earshot comes")
	check((near.target as Vector3).distance_to(Vector3(at.x + 1.2, ch.y, at.y)) < 0.5, "to the drum")
	check(str(far.state) != "drawn", "the one past it doesn't")
	BuildPieces.din.erase("fern") # other tests' hammering (the count is capped)
	var din := BuildPieces.din_points("Fern", srv.now_seconds())
	drum.open = false
	drum.hand_at = -INF
	check(srv.beat_request(1).ok, "and again")
	check_eq(BuildPieces.din_points("Fern", srv.now_seconds()), din + 1, "each beat counts in the camp's din")
	ch.x = at.x - 10.0
	drum.open = false
	drum.hand_at = -INF
	check_eq(srv.beat_request(1).reason, "nothing", "not from afar")
	srv.free()
	_clear()
