extends TestCase
## Basics 4, the landmarks bite back, part 2 (generator v4): the burning ground's limed dead
## climb out of the lime pit at night (Gloam.rise_from_the_pit), a hound pack idles at a
## forest feeding ground at night (Gloam.rise_at_feeding_grounds), and the plague hamlet's
## cordon holds more dead than its grade alone (Gloam.ruin_guard_cap, guard_reach). The live
## island (v3) has none of it. Pure Gloam over a v4 island's config; puts the world back.

const DT := 0.05


func _v4() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)


func _done() -> void:
	WorldGen.reset()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _of_kind(kind: String) -> Array:
	return Ruins.all().filter(func(r): return str(r.kind) == kind)


func _of_ruin(g: Dictionary, r: Dictionary) -> Array:
	return g.walkers.filter(func(w): return int(w.ruin) == int(r.id))


func _pit_dead(g: Dictionary) -> Array:
	return g.walkers.filter(func(w): return bool(w.get("from_the_pit", false)))


## Dry ground `d` metres from `c`, or INF.
func _ground_near(c: Vector3, d: float) -> Vector3:
	for a in 24:
		var ang := TAU * a / 24.0
		var x := c.x + cos(ang) * d
		var z := c.z + sin(ang) * d
		if Gloam.good_ground(x, z):
			return Vector3(x, Terrain.height(x, z), z)
	return Vector3.INF


## A burning ground whose lime pit is on dry ground, or {}.
func _ground() -> Dictionary:
	for r in _of_kind("burning_ground"):
		var pit := Gloam.lime_pit(r)
		if pit != Vector3.INF and Gloam.good_ground(pit.x, pit.z):
			return r
	return {}


func test_the_live_island_has_none_of_it() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(Gloam.feeding_grounds().is_empty(), "no feeding grounds on v3")
	for r in Ruins.all():
		check(Gloam.lime_pit(r) == Vector3.INF, "no lime pit on v3")
		check_eq(Gloam.ruin_guard_cap(r, true), Gloam.guard_cap(int(r.grade), true), "every v3 ruin keeps its grade's guard")
	_done()


func test_the_lime_pit_is_on_the_burning_ground() -> void:
	_v4()
	var grounds := _of_kind("burning_ground")
	check(not grounds.is_empty(), "v4 has burning grounds")
	for r in grounds:
		var pit := Gloam.lime_pit(r)
		check(pit != Vector3.INF, "every burning ground has its pit")
		var off := _flat(pit, r.pos)
		check(off <= float(r.radius) and off > 3.0, "beside the pyre, on the pad (%.1f m)" % off)
	check(Gloam.lime_pit(_of_kind("barrow_tomb")[0]) == Vector3.INF, "only burning grounds have one")
	_done()


func test_coming_to_the_pit_at_night_gets_the_limed_dead_out() -> void:
	_v4()
	var r := _ground()
	check(not r.is_empty(), "a burning ground with its pit on dry land")
	if r.is_empty():
		_done()
		return
	var pit := Gloam.lime_pit(r)
	var near := _ground_near(pit, Gloam.PIT_WAKE - 2.0)
	var far := _ground_near(pit, Gloam.PIT_WAKE + 10.0)
	var g := Gloam.new_state(21)
	g.clumsy = false
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": far}], 100.0, true, [r])
	check_eq(_pit_dead(g).size(), 0, "on the pad but not at the pit: only its guards")
	var me := [{"id": 1, "pos": near}]
	var risen := Gloam.rise_at_ruins(g, me, 101.0, true, [r])
	var up := _pit_dead(g)
	check_eq(up.size(), Gloam.PIT_DEAD, "%d climb out of the lime" % Gloam.PIT_DEAD)
	for w in up:
		check(risen.has(int(w.id)), "reported as risen")
		check(_flat(w.pos, pit) <= Gloam.PIT_SPREAD + 0.01, "in the pit (%.1f m)" % _flat(w.pos, pit))
		check(_flat(w.pos, near) >= Gloam.PIT_CLEAR, "never under your feet (%.1f m)" % _flat(w.pos, near))
		check_eq(str(w.state), "trip", "down, clawing up")
		check(Gloam.is_down(w, 101.0), "lying there (a finishing blow lands)")
		check_eq(int(w.prey), 1, "it came up for you")
		check_eq(int(w.ruin), int(r.id), "one of the ground's own")
	Gloam.rise_at_ruins(g, me, 140.0, true, [r])
	check_eq(_pit_dead(g).size(), Gloam.PIT_DEAD, "once a visit")
	var t := 101.0
	while t < 101.0 + Gloam.LINE_LIE + Gloam.TRIP_GETUP + 0.2:
		t += DT
		Gloam.step(g, me, [], t, DT, true)
	for w in up:
		check_eq(str(w.state), "hunt", "out and coming for you")
	# Lay them to rest, walk far off, come back: the pit is ready again.
	g.walkers.clear()
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": _ground_near(r.pos, float(r.radius) + Gloam.GUARD_WAKE + 300.0)}], 200.0, true, [r])
	check(not g.pit_woke.has(int(r.id)), "the pit rests when nobody is near")
	Gloam.rise_at_ruins(g, me, 300.0, true, [r])
	check_eq(_pit_dead(g).size(), Gloam.PIT_DEAD, "a new visit, a new rising")
	_done()


func test_the_pit_lies_still_by_day_and_for_the_newly_ashore() -> void:
	_v4()
	var r := _ground()
	if r.is_empty():
		check(false, "a burning ground with its pit on dry land")
		_done()
		return
	var near := _ground_near(Gloam.lime_pit(r), Gloam.PIT_WAKE - 2.0)
	var g := Gloam.new_state(22)
	Gloam.rise_at_ruins(g, [{"id": 1, "pos": near}], 100.0, false, [r])
	check_eq(_pit_dead(g).size(), 0, "by day the limed dead lie still")
	var g2 := Gloam.new_state(23)
	Gloam.rise_at_ruins(g2, [{"id": 2, "pos": near, "ashore": near}], 100.0, true, [r])
	check_eq(_pit_dead(g2).size(), 0, "not in your first minute ashore")
	var g3 := Gloam.new_state(24)
	for i in Gloam.MAX_WALKERS - 1:
		Gloam.rise(g3, Vector3(9999, 0, 9999), 0.0)
	Gloam.rise_from_the_pit(g3, r, [{"id": 1, "pos": near}], 100.0)
	check(Gloam.count(g3) <= Gloam.MAX_WALKERS, "inside MAX_WALKERS")
	_done()


func test_v4_forests_have_feeding_grounds() -> void:
	_v4()
	var feeds := Gloam.feeding_grounds()
	check(feeds.size() >= 3, "a few feeding grounds on a 3 km v4 island (%d)" % feeds.size())
	for f in feeds.slice(0, 10):
		check_eq(WorldGen.biome_at(f.x, f.z), "forest", "in the forest")
	check_eq(Gloam.feeding_grounds(), feeds, "the same every time")
	# Exactly where every client draws a carcass (the country dressing), no more and no fewer.
	var drawn: Array = CountryDressing.spots().filter(func(sp): return str(sp.kind) == "feeding_ground")
	check_eq(feeds.size(), drawn.size(), "one pack ground for every carcass drawn")
	for i in mini(feeds.size(), drawn.size()):
		check(Vector2(feeds[i].x, feeds[i].z).distance_to(drawn[i].pos) < 0.001, "at the carcass")
	_done()


## A feeding ground with dry ground FEED_CLEAR + 10 m off, and that spot; or [].
func _feed() -> Array:
	var sp := WorldGen.spawn_point()
	for f in Gloam.feeding_grounds():
		if Vector2(f.x - sp.x, f.z - sp.z).length() < Gloam.SAFE_RADIUS + 10.0 or not Gloam.good_ground(f.x, f.z):
			continue
		var at := _ground_near(f, Gloam.FEED_CLEAR + 10.0)
		if at != Vector3.INF:
			return [f, at]
	return []


func test_a_pack_idles_at_a_feeding_ground_at_night() -> void:
	_v4()
	var fa := _feed()
	check(not fa.is_empty(), "a feeding ground to walk up to")
	if fa.is_empty():
		_done()
		return
	var f: Vector3 = fa[0]
	var me := [{"id": 1, "pos": fa[1]}]
	var g := Gloam.new_state(31)
	g.clumsy = false
	# Too close (inside FEED_CLEAR): nothing pops in in front of you.
	check(Gloam.rise_at_feeding_grounds(g, [{"id": 1, "pos": _ground_near(f, 12.0)}], 100.0, [f]).is_empty(), "nothing rises in sight")
	var ids := Gloam.rise_at_feeding_grounds(g, me, 101.0, [f])
	check_eq(ids.size(), Gloam.HOUND_PACK, "a pack of %d" % Gloam.HOUND_PACK)
	for id in ids:
		var w := Gloam.get_by_id(g, int(id))
		check_eq(str(w.kind), "hound", "hounds")
		check(_flat(w.pos, f) <= Gloam.HOUND_PACK_GAP + 0.1, "at the carcass")
		check(Gloam.of_the_night(w), "night's own: gone at dawn")
	check(Gloam.rise_at_feeding_grounds(g, me, 102.0, [f]).is_empty(), "one pack a ground at a time")
	# Out of their sight, they idle round the carcass.
	var t := 101.0
	for i in 200:
		t += DT
		Gloam.step(g, me, [], t, DT, true)
	for id in ids:
		var w := Gloam.get_by_id(g, int(id))
		check(str(w.state) != "hunt", "they haven't seen you yet")
		check(_flat(w.pos, f) <= Gloam.WANDER_RADIUS + Gloam.HOUND_PACK_GAP + 1.0, "still round the carcass (%.1f m)" % _flat(w.pos, f))
	# Put them down: the ground rests FEED_REST before the next pack.
	g.walkers.clear()
	check(Gloam.rise_at_feeding_grounds(g, me, t + 1.0, [f]).is_empty(), "a rest after a pack")
	check_eq(Gloam.rise_at_feeding_grounds(g, me, t + Gloam.FEED_REST + 2.0, [f]).size(), Gloam.HOUND_PACK, "then another")
	_done()


func test_feeding_grounds_only_bite_at_night_and_inside_the_cap() -> void:
	_v4()
	var fa := _feed()
	if fa.is_empty():
		check(false, "a feeding ground to walk up to")
		_done()
		return
	var me := [{"id": 1, "pos": fa[1]}]
	var g := Gloam.new_state(32)
	g.rise_at["1"] = 1e9 # nothing in the open: only the ruins and feeding grounds
	Gloam.rise_near_players(g, me, 100.0, false)
	check(g.walkers.all(func(w): return not w.has("feed")), "nothing at the carcass by day")
	Gloam.rise_near_players(g, me, 100.0, true)
	check(g.walkers.any(func(w): return w.has("feed")), "rise_near_players raises the pack at night")
	var g2 := Gloam.new_state(33)
	for i in Gloam.MAX_WALKERS - 1:
		Gloam.rise(g2, Vector3(9999, 0, 9999), 0.0)
	Gloam.rise_at_feeding_grounds(g2, me, 100.0, [fa[0]])
	check(Gloam.count(g2) <= Gloam.MAX_WALKERS, "inside MAX_WALKERS")
	var g3 := Gloam.new_state(34)
	Gloam.rise_at_feeding_grounds(g3, [{"id": 2, "pos": fa[1], "ashore": fa[1]}], 100.0, [fa[0]])
	check_eq(Gloam.count(g3), 0, "not in your first minute ashore")
	_done()


func test_the_plague_hamlets_cordon_holds_more_dead() -> void:
	_v4()
	var hamlets := _of_kind("plague_hamlet")
	check(not hamlets.is_empty(), "v4 has a plague hamlet")
	for r in hamlets:
		check_eq(Gloam.ruin_guard_cap(r, false), Gloam.guard_cap(3, false) + Gloam.PLAGUE_EXTRA_DAY, "more by day")
		check_eq(Gloam.ruin_guard_cap(r, true), Gloam.guard_cap(3, true) + Gloam.PLAGUE_EXTRA_NIGHT, "more by night")
		var me := _ground_near(r.pos, float(r.radius) + 35.0)
		if me == Vector3.INF:
			continue
		var g := Gloam.new_state(int(r.id))
		g.clumsy = false
		Gloam.rise_at_ruins(g, [{"id": 1, "pos": me}], 100.0, true, [r])
		var guards := _of_ruin(g, r)
		check(guards.size() >= Gloam.guard_cap(3, true) + 1, "the cordon is fuller than any grade 3 ruin (%d)" % guards.size())
		for w in guards:
			check(_flat(w.pos, r.pos) <= Gloam.PLAGUE_REACH + 0.01, "inside the cordon (%.1f m)" % _flat(w.pos, r.pos))
		check(Gloam.PLAGUE_REACH < RuinLayout.PLAGUE_CORDON, "the reach is inside the stakes")
	var other: Dictionary = _of_kind("burning_ground")[0]
	check_eq(Gloam.ruin_guard_cap(other, true), Gloam.guard_cap(int(other.grade), true), "other ruins keep their grade's guard")
	_done()


func test_dev_command_rigs_an_idle_pack() -> void:
	var srv: Node = load("res://server/server.gd").new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = 60.0
	ch.y = Terrain.height(60.0, 60.0)
	ch.z = 60.0
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var line: String = srv.gloam_command(1, "feeding")
	check(line.begins_with("A pack of %d hounds idles" % Gloam.HOUND_PACK), "the reply says so: %s" % line)
	var pack: Array = srv.sessions[1].gloam_pack
	check_eq(pack.size(), Gloam.HOUND_PACK, "a whole pack")
	var me := Vector3(60.0, 0.0, 60.0)
	for id in pack:
		var w := Gloam.get_by_id(srv.gloam, int(id))
		check_eq(str(w.kind), "hound", "hounds")
		check(_flat(w.pos, me) > Gloam.HOUND_SIGHT, "past a hound's sight (%.1f m)" % _flat(w.pos, me))
		check_eq(int(w.bound), 1, "bound to the one who asked")
	# Bound, but it still has to see you: past its sight they idle.
	var players := [{"id": 1, "pos": me}]
	var t := 100.0
	for i in 60:
		t += DT
		Gloam.step(srv.gloam, players, [], t, DT, true)
	for id in pack:
		check(str(Gloam.get_by_id(srv.gloam, int(id)).state) != "hunt", "idling, not hunting you from %d m" % roundi(srv.FEED_RIG_DISTANCE))
	check(srv.gloam_command(1, "rest").begins_with("The pack crumbles"), "/gloam rest lays them to rest")
	check_eq(Gloam.count(srv.gloam), 0, "gone")
	srv.free()


func test_the_rigged_pack_never_wanders_into_sight() -> void:
	# The bot test's red run (#652): the rig was 30 m out and a hound wandering its 8 m came to
	# 22 m, inside a hound's 24 m sight, and hunted. Every spot a hound can wander to must stay
	# past its sight, and a long night of idling (every wander target drawn many times) too.
	var srv_script: GDScript = load("res://server/server.gd")
	check(srv_script.FEED_RIG_DISTANCE - Gloam.WANDER_RADIUS - Gloam.HOUND_SIGHT >= 2.0,
		"the nearest wander spot (%.1f m) is past a hound's sight (%.1f m)" % [srv_script.FEED_RIG_DISTANCE - Gloam.WANDER_RADIUS, Gloam.HOUND_SIGHT])
	check(srv_script.FEED_RIG_DISTANCE < GameConfig.VIEW_RANGE, "the pack is still on the wire")
	for yaw in [0.0, 1.3, 2.9, 4.4]:
		var srv: Node = srv_script.new()
		srv.test_now = 100.0
		srv.dev_commands = true
		var ch := CharacterData.normalize({"name": "p1"})
		ch.x = 60.0
		ch.y = Terrain.height(60.0, 60.0)
		ch.z = 60.0
		srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": yaw, "seq": -1,
			"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
			"channel": {}, "login_attempts": 0, "inv_dirty": false}
		srv.gloam_command(1, "feeding")
		var pack: Array = srv.sessions[1].gloam_pack
		var me := Vector3(60.0, ch.y, 60.0)
		var players := [{"id": 1, "pos": me}]
		var t := 100.0
		var closest := INF
		var hunter := -1
		for i in 2400: # two minutes of night
			t += DT
			Gloam.step(srv.gloam, players, [], t, DT, true)
			for id in pack:
				var w := Gloam.get_by_id(srv.gloam, int(id))
				closest = minf(closest, _flat(w.pos, me))
				if str(w.state) == "hunt":
					hunter = int(id)
			if hunter >= 0:
				break
		check(hunter < 0, "no hound hunts from the rig (hound %d did, yaw %.1f)" % [hunter, yaw])
		check(closest > Gloam.HOUND_SIGHT, "closest a hound came: %.1f m (yaw %.1f)" % [closest, yaw])
		srv.free()
	_done()
