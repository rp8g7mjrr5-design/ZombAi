extends TestCase
## Basics 4, the landmarks bite back (generator v4): one barrow in three keeps a risen dead in
## its broken doorway at night (Gloam.haunted, RuinLayout's barrow `mouth`), standing there
## facing out; the old battlefield's dead lie among the shields and get up as you cross its line
## (Gloam.rise_on_the_line), down on the ground first so they read as the fallen rising. The live
## island (v3) has neither. Pure Gloam over a v4 island's config; puts the world back to Ashgrove.

const DT := 0.05
const ServerScript := preload("res://server/server.gd")


func _v4() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)


func _done() -> void:
	WorldGen.reset()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _of_kind(kind: String) -> Array:
	return Ruins.all().filter(func(r): return str(r.kind) == kind)


## A player on dry ground `out` metres outside ruin `r`'s pad.
func _outside(r: Dictionary, out: float) -> Vector3:
	for a in 24:
		var ang := TAU * a / 24.0
		var d: float = float(r.radius) + out
		var x: float = r.pos.x + cos(ang) * d
		var z: float = r.pos.z + sin(ang) * d
		if Gloam.good_ground(x, z):
			return Vector3(x, Terrain.height(x, z), z)
	return Vector3(r.pos.x + float(r.radius) + out, 0, r.pos.z)


func _of_ruin(g: Dictionary, r: Dictionary) -> Array:
	return g.walkers.filter(func(w): return int(w.ruin) == int(r.id))


func test_the_live_island_has_no_barrow_or_battlefield_to_bite() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	for r in Ruins.all():
		check(not Gloam.haunted(r), "no haunted barrow on v3")
		check(Gloam.battle_line(r).is_empty(), "no battle line on v3")
	_done()


func test_one_barrow_in_three_is_haunted_the_same_every_time() -> void:
	_v4()
	var barrows: Array = []
	for s in [1126, 7, 99, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		barrows.append_array(_of_kind("barrow_tomb"))
	check(barrows.size() >= 12, "v4 islands have a good few barrows (%d)" % barrows.size())
	var n := 0
	for r in barrows:
		if Gloam.haunted(r):
			n += 1
		check_eq(Gloam.haunted(r), Gloam.haunted(r.duplicate()), "the same barrow every time")
	var share := float(n) / float(maxi(1, barrows.size()))
	check(share > 0.12 and share < 0.6, "about one in three is haunted (%d of %d)" % [n, barrows.size()])
	for r in _of_kind("old_battlefield"):
		check(not Gloam.haunted(r), "only barrows are haunted")
	_done()


func test_the_doorway_is_on_the_pad_and_faces_out_of_the_mound() -> void:
	_v4()
	for r in _of_kind("barrow_tomb"):
		var m := Gloam.barrow_mouth(r)
		check(not m.is_empty(), "every barrow has a doorway")
		if m.is_empty():
			continue
		var off := _flat(m.pos, r.pos)
		check(off <= float(r.radius), "the doorway is on the pad (%.1f m)" % off)
		check(off >= 2.5, "and at the mound's end, not its middle (%.1f m)" % off)
		var out := Vector2(m.pos.x - r.pos.x, m.pos.z - r.pos.z).normalized()
		var facing := Vector2(sin(float(m.yaw)), cos(float(m.yaw)))
		check(facing.dot(out) > 0.9, "it faces out of the mound")
	_done()


func test_a_haunted_barrow_at_night_has_its_dead_standing_in_the_doorway() -> void:
	_v4()
	var haunted: Array = _of_kind("barrow_tomb").filter(func(r): return Gloam.haunted(r))
	var plain: Array = _of_kind("barrow_tomb").filter(func(r): return not Gloam.haunted(r))
	check(not haunted.is_empty() and not plain.is_empty(), "the island has both kinds of barrow")
	var tried := 0
	for r in haunted:
		var m := Gloam.barrow_mouth(r)
		if not Gloam.good_ground(m.pos.x, m.pos.z):
			continue
		tried += 1
		var me := _outside(r, 35.0)
		var players := [{"id": 1, "pos": me}]
		var g := Gloam.new_state(int(r.id))
		g.clumsy = false
		Gloam.rise_at_ruins(g, players, 100.0, true, [r])
		var held: Array = _of_ruin(g, r).filter(func(w): return bool(w.get("mouth", false)))
		check_eq(held.size(), 1, "one dead in barrow %d's doorway at night" % int(r.id))
		check_eq(_of_ruin(g, r).size(), Gloam.guard_cap(int(r.grade), true), "inside the barrow's night guard")
		if held.is_empty():
			continue
		var w: Dictionary = held[0]
		check(_flat(w.pos, m.pos) < 0.3, "it rises in the doorway")
		check(_flat(w.pos, me) >= Gloam.GUARD_MIN, "out of the player's sight as it rises")
		# Nobody near enough to see: it stands its ground, facing out.
		var t := 100.0
		for i in 200:
			t += DT
			Gloam.step(g, players, [], t, DT, true)
		check(_flat(w.pos, m.pos) < 0.5, "it holds the doorway (%.2f m off)" % _flat(w.pos, m.pos))
		check(absf(angle_difference(float(w.yaw), float(m.yaw))) < 0.2, "still facing out")
		# By day a haunted barrow keeps its doorway empty.
		var d := Gloam.new_state(int(r.id))
		Gloam.rise_at_ruins(d, players, 100.0, false, [r])
		check(_of_ruin(d, r).all(func(x): return not bool(x.get("mouth", false))), "nobody in the doorway by day")
		if tried >= 3:
			break
	check(tried > 0, "a haunted barrow was tried")
	for r in plain.slice(0, 3):
		var g := Gloam.new_state(int(r.id))
		Gloam.rise_at_ruins(g, [{"id": 1, "pos": _outside(r, 35.0)}], 100.0, true, [r])
		check(_of_ruin(g, r).all(func(x): return not bool(x.get("mouth", false))), "a plain barrow's doorway stays empty")
	_done()


func test_the_doorways_dead_goes_back_to_it_after_a_chase() -> void:
	_v4()
	var r: Dictionary = {}
	for b in _of_kind("barrow_tomb"):
		var m := Gloam.barrow_mouth(b)
		if Gloam.haunted(b) and Gloam.good_ground(m.pos.x, m.pos.z):
			r = b
			break
	if r.is_empty():
		check(false, "a haunted barrow on good ground")
		_done()
		return
	var m := Gloam.barrow_mouth(r)
	var g := Gloam.new_state(3)
	g.clumsy = false
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": _outside(r, 35.0)}], 100.0, true, [r])
	var w: Dictionary = _of_ruin(g, r).filter(func(x): return bool(x.get("mouth", false)))[0]
	# Something drew it off (a noise 6 m away); then nothing: it walks home and stands.
	var noise_at := Vector3(m.pos.x + 6.0, 0.0, m.pos.z)
	Gloam.noise(g, noise_at, 100.0, 10.0)
	var far := [{"id": 1, "pos": _outside(r, 45.0)}]
	var t := 100.0
	for i in 1200:
		t += DT
		Gloam.step(g, far, [], t, DT, true)
	check(_flat(w.pos, m.pos) < 0.6, "back in its doorway (%.2f m off)" % _flat(w.pos, m.pos))
	check(absf(angle_difference(float(w.yaw), float(m.yaw))) < 0.2, "and facing out again")
	_done()


func _field() -> Dictionary:
	var fs := _of_kind("old_battlefield")
	return fs[0] if not fs.is_empty() else {}


## A standing spot on battlefield `r`'s line (the middle run's middle), or INF.
func _on_line(r: Dictionary) -> Vector3:
	for seg in Gloam.battle_line(r):
		var mid: Vector2 = (seg.from + seg.to) * 0.5
		if Gloam.good_ground(mid.x, mid.y):
			return Vector3(mid.x, Terrain.height(mid.x, mid.y), mid.y)
	return Vector3.INF


func test_the_line_runs_across_the_field() -> void:
	_v4()
	var r := _field()
	check(not r.is_empty(), "v4 has a battlefield")
	var line := Gloam.battle_line(r)
	check_eq(line.size(), 3, "three runs of shields")
	for seg in line:
		var mid: Vector2 = (seg.from + seg.to) * 0.5
		check(mid.distance_to(Vector2(r.pos.x, r.pos.z)) <= float(r.radius), "the line is on the field")
		check(seg.from.distance_to(seg.to) > 5.0, "a run is metres long")
	check(not Gloam.on_the_line(line, r.pos), "the field's middle is behind the line, not on it")
	_done()


func test_crossing_the_line_gets_the_dead_up_among_the_shields() -> void:
	_v4()
	var r := _field()
	var on := _on_line(r)
	check(on != Vector3.INF, "the line has dry ground")
	if on == Vector3.INF:
		_done()
		return
	var g := Gloam.new_state(11)
	g.clumsy = false
	# Near the field but off the line: only its guards.
	var near := _outside(r, 20.0)
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": near}], 100.0, false, [r])
	var line_dead := func(): return g.walkers.filter(func(w): return bool(w.get("from_the_line", false)))
	check_eq(line_dead.call().size(), 0, "nobody on the line yet: the fallen lie still")
	# On the line.
	var me := [{"id": 1, "pos": on}]
	var risen := Gloam.rise_at_ruins(g, me, 101.0, false, [r])
	var up: Array = line_dead.call()
	check_eq(up.size(), Gloam.LINE_DEAD_DAY, "crossing by day gets %d up" % Gloam.LINE_DEAD_DAY)
	var line := Gloam.battle_line(r)
	for w in up:
		check(risen.has(int(w.id)), "reported as risen")
		var d := _flat(w.pos, on)
		check(d >= Gloam.LINE_NEAR_MIN and d <= Gloam.LINE_NEAR_MAX + 0.01, "close enough to see, not on top of you (%.1f m)" % d)
		check(Gloam.on_the_line(line, w.pos), "among the shields")
		check_eq(str(w.state), "trip", "down on the ground")
		check(Gloam.is_down(w, 101.0), "lying there (a finishing blow lands)")
		check_eq(int(w.prey), 1, "it got up for you")
		check_eq(int(w.ruin), int(r.id), "one of the field's own")
		var left := Gloam.windup_left(w, 101.0)
		check(absf(left - (Gloam.LINE_LIE + Gloam.TRIP_GETUP)) < 0.01, "on the wire: %.2f s to stand" % left)
	# Once a visit: standing on the line any longer wakes no more.
	Gloam.rise_at_ruins(g, me, 130.0, false, [r])
	check_eq(line_dead.call().size(), Gloam.LINE_DEAD_DAY, "once a visit")
	# Up and after you once the get-up is over.
	var t := 101.0
	while t < 101.0 + Gloam.LINE_LIE + Gloam.TRIP_GETUP + 0.2:
		t += DT
		Gloam.step(g, me, [], t, DT, false)
	for w in up:
		check_eq(str(w.state), "hunt", "on its feet and coming for you")
	_done()


func test_by_night_more_get_up_and_the_line_rests_when_you_leave() -> void:
	_v4()
	var r := _field()
	var on := _on_line(r)
	if on == Vector3.INF:
		check(false, "the line has dry ground")
		_done()
		return
	var g := Gloam.new_state(12)
	var me := [{"id": 1, "pos": on}]
	Gloam.rise_at_ruins(g, me, 100.0, true, [r])
	var n: int = g.walkers.filter(func(w): return bool(w.get("from_the_line", false))).size()
	check_eq(n, Gloam.LINE_DEAD_NIGHT, "more get up at night")
	# Somebody in their first minute ashore doesn't wake it.
	var g2 := Gloam.new_state(13)
	Gloam.rise_at_ruins(g2, [{"id": 2, "pos": on, "ashore": on}], 100.0, true, [r])
	check_eq(g2.walkers.filter(func(w): return bool(w.get("from_the_line", false))).size(), 0, "not in your first minute ashore")
	# Lay them to rest, walk away far, come back: the line is ready again.
	g.walkers.clear()
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": _outside(r, Gloam.GUARD_WAKE + 300.0)}], 200.0, true, [r])
	check(not g.line_woke.has(int(r.id)), "the field rests when nobody is near")
	Gloam.rise_at_ruins(g, me, 300.0, true, [r])
	check_eq(g.walkers.filter(func(w): return bool(w.get("from_the_line", false))).size(), Gloam.LINE_DEAD_NIGHT, "a new visit, a new rising")
	_done()


func test_the_line_never_breaks_the_world_cap() -> void:
	_v4()
	var r := _field()
	var on := _on_line(r)
	if on == Vector3.INF:
		_done()
		return
	var g := Gloam.new_state(14)
	for i in Gloam.MAX_WALKERS - 1:
		Gloam.rise(g, Vector3(9999, 0, 9999), 0.0)
	Gloam.rise_on_the_line(g, r, [{"id": 1, "pos": on}], 100.0, true)
	check(Gloam.count(g) <= Gloam.MAX_WALKERS, "inside MAX_WALKERS")
	_done()


func test_dev_command_rigs_one_of_the_fallen_getting_up() -> void:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = 60.0
	ch.y = Terrain.height(60.0, 60.0)
	ch.z = 60.0
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var line: String = srv.gloam_command(1, "risen")
	check(line.begins_with("A Zombai gets up off the ground"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.state), "trip", "down on the ground")
	check_eq(int(w.prey), 1, "it gets up for you")
	var wire := Gloam.from_wire(Gloam.to_wire_near(srv.gloam, Vector3(60.0, 0.0, 60.0), 50.0, 100.0))
	check_eq(wire.size(), 1, "on the wire")
	if wire.size() == 1:
		check_eq(str(wire[0].state), "trip", "every client sees it down")
		check(absf(float(wire[0].windup_left) - (Gloam.LINE_LIE + Gloam.TRIP_GETUP)) < 0.01, "with the get-up still to come")
	srv.free()
