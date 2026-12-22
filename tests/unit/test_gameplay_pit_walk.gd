extends TestCase
## Gameplay: the hut lived in, the stake pit (the bot test's build bot, gameplay_build's pitwalk
## steps). /raise pitwalk raises a walker bound to you past your newest stake pit, on the far side
## from you and already hunting you, so it walks straight at you over the pit: it goes over on
## the stakes (BuildPieces.spring_pits), takes PIT_DAMAGE, climbs out and comes on. /raise pitrest
## lays it to rest. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")
const Build := preload("res://tests/bot_test/behaviours/gameplay_build.gd")
const HUT := ["foundation", "wall", "doorway", "floor"]
const OUT_FRONT := ["claim", "pit"]


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	BuildPieces.guard_offline = false
	BuildPieces.awake = {}
	WorldGen.reset()


func _server() -> Node:
	WorldGen.reset()
	var store := JsonStore.new()
	store.path = "user://test_pit_walk_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	return srv


## Fern logged in, standing where the bench, a hut's first cell and a stake pit go up through
## /raise (as the build bot does). {} if no spot did.
func _camp(srv: Node) -> Dictionary:
	var d: TestCase = Doors.new()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	for r in 40:
		var a := float(r) * 2.4
		var q := Vector2(cos(a), sin(a)) * (45.0 + r * 1.5)
		srv.pieces = BuildPieces.new_state()
		srv.benches = Benches.new_state()
		srv._pieces_changed()
		ch.x = q.x
		ch.z = q.y
		ch.y = Terrain.height(q.x, q.y)
		srv.sessions[1].yaw = 0.0
		var ok: bool = str(srv.bench_command(1)).begins_with("A workbench stands")
		for k in HUT:
			ok = ok and str(srv.raise_command(1, k)).begins_with("You raise a ")
		if not ok:
			continue
		# Out in front of the doorway, where the bot stands after its door walk.
		var base := BuildPieces.base_of(srv.pieces, "Fern")
		var front: Vector2 = BuildPieces.centre(base, _mine(srv, "foundation")) - BuildPieces.axes(float(base.turn))[1] * 2.35
		ch.x = front.x
		ch.z = front.y
		ch.y = Terrain.height(front.x, front.y)
		for k in OUT_FRONT:
			ok = ok and str(srv.raise_command(1, k)).begins_with("You raise a ")
		if ok:
			return ch
	check(false, "found a spot for the hut and its pit")
	return {}


func _mine(srv: Node, kind: String) -> Dictionary:
	for pid in srv.pieces.pieces:
		var p: Dictionary = srv.pieces.pieces[pid]
		if str(p.kind) == kind and str(p.owner) == "fern":
			return p
	return {}


func _pit(srv: Node) -> Dictionary:
	return _mine(srv, "pit")


## Ticks the walkers (Gloam.step) and the pits (spring_pits) for `seconds`, with Fern standing
## still, the way the server's tick does. Returns what happened to walker `wid`.
func _walk(srv: Node, ch: Dictionary, wid: int, seconds: float, busy: Dictionary) -> Dictionary:
	var seen := {"fell": false, "over_pit": false, "up": false, "hp": -1.0, "closest": INF}
	var pit := _pit(srv)
	var me := CharacterData.position(ch)
	var dt := GameConfig.TICK_DT
	for i in int(seconds / dt):
		srv.test_now += dt
		Gloam.step(srv.gloam, [{"id": 1, "pos": me}], [], srv.test_now, dt, false)
		for sp in BuildPieces.spring_pits(srv.pieces, srv.gloam, srv.test_now, busy):
			if int(sp.walker) == wid:
				seen.fell = true
		var w := Gloam.get_by_id(srv.gloam, wid)
		if w.is_empty():
			break
		seen.hp = float(w.hp)
		seen.closest = minf(seen.closest, Vector2(w.pos.x - me.x, w.pos.z - me.z).length())
		if str(w.state) == "trip" and BuildPieces.over_pit(pit.at, float(pit.rot), Vector2(w.pos.x, w.pos.z)):
			seen.over_pit = true
		if bool(seen.fell) and not str(w.state) in ["trip", "stumble"]:
			seen.up = true
			break
	return seen


func test_a_walker_led_over_your_pit_falls_in_and_climbs_out() -> void:
	var srv: Node = _server()
	var ch: Dictionary = _camp(srv)
	if ch.is_empty():
		srv.free()
		_clear()
		return
	var pit := _pit(srv)
	var me := CharacterData.position(ch)
	var line: String = srv.raise_command(1, "pitwalk")
	check(line.begins_with("A Zombai rises beyond your stake pit (walker "), "it rises: %s" % line)
	var wid := int(line.get_slice("walker ", 1).trim_suffix(")."))
	var w := Gloam.get_by_id(srv.gloam, wid)
	check(not w.is_empty(), "walker %d stands" % wid)
	if w.is_empty():
		srv.free()
		_clear()
		return
	check_eq(int(w.bound), 1, "bound to the caller: it hunts only them and walks straight")
	check_eq(str(w.state), "hunt", "already hunting you")
	var at: Vector2 = pit.at
	var from := Vector2(w.pos.x, w.pos.z)
	var flat_me := Vector2(me.x, me.z)
	check(from.distance_to(flat_me) > at.distance_to(flat_me), "on the far side of the pit from you")
	check(not BuildPieces.over_pit(at, float(pit.rot), from), "not already standing in it")
	var seen := _walk(srv, ch, wid, 20.0, {})
	check(bool(seen.fell), "it went over on the stakes")
	check(bool(seen.over_pit), "lying in the pit")
	check(bool(seen.up), "and climbed out")
	check(absf(float(seen.hp) - (Gloam.max_hp("walker") - BuildPieces.PIT_DAMAGE)) < 0.01, "the stakes took %.0f (%.1f left)" % [BuildPieces.PIT_DAMAGE, float(seen.hp)])
	check_eq(srv.raise_command(1, "pitrest"), "The walker from your pit crumbles (walker %d)." % wid, "laid to rest")
	check(Gloam.get_by_id(srv.gloam, wid).is_empty(), "gone")
	check_eq(srv.raise_command(1, "pitrest"), "No walker of your pit is standing.", "once")
	srv.free()
	_clear()


func test_no_pit_or_too_close_is_refused() -> void:
	var srv: Node = _server()
	var d: TestCase = Doors.new()
	d._login(srv, 1, "Fern")
	check_eq(srv.raise_command(1, "pitwalk"), "No stake pit of yours to lead a walker over.", "no pit")
	var ch: Dictionary = _camp(srv)
	if ch.is_empty():
		srv.free()
		_clear()
		return
	var pit := _pit(srv)
	ch.x = float(pit.at.x) + 1.0
	ch.z = float(pit.at.y)
	check_eq(srv.raise_command(1, "pitwalk"), "Stand back from your stake pit to lead a walker over it.", "too close: its arms would be up over the pit")
	check_eq(Gloam.count(srv.gloam), 0, "nothing rose")
	srv.free()
	_clear()


func test_a_pit_whose_owner_is_offline_takes_nobody() -> void:
	var srv: Node = _server()
	var ch: Dictionary = _camp(srv)
	if ch.is_empty():
		srv.free()
		_clear()
		return
	var line: String = srv.raise_command(1, "pitwalk")
	var wid := int(line.get_slice("walker ", 1).trim_suffix(")."))
	BuildPieces.guard_offline = true # as the live server: a base is only attacked while its owner is here
	BuildPieces.awake = {}
	var seen := _walk(srv, ch, wid, 8.0, {})
	check(not bool(seen.fell), "an absent owner's pit springs on nothing")
	srv.free()
	_clear()


## main's CI on cbca0cf: "walker 0 came across its stake pit ... without going over". A campfire
## beside the way in turns the walker aside (wary) and it comes round the pit: not a broken pit.
func test_a_fire_beside_the_way_in_sends_it_round_the_pit() -> void:
	WorldGen.reset()
	BuildPieces.publish([])
	var me := Vector3(32.52436, 0.0, 4.945623)
	me.y = Terrain.height(me.x, me.z)
	var pit := Vector2(31.06475, 0.693069)
	var spot := pit + (pit - Vector2(me.x, me.z)).normalized() * ServerScript.PITWALK_BEYOND
	for fire in [null, Vector3(pit.x + 3.0, 0.0, pit.y - 5.0)]:
		var g := Gloam.new_state()
		var w := Gloam.rise(g, Vector3(spot.x, 0.0, spot.y), 100.0, 1)
		w.state = "hunt"
		w.prey = 1
		w.target = me
		var track: Array = []
		var came := false
		for i in 300:
			Gloam.step(g, [{"id": 1, "pos": me}], [] if fire == null else [fire], 100.0 + i * GameConfig.TICK_DT, GameConfig.TICK_DT, false)
			var at := Vector2(w.pos.x, w.pos.z)
			track.append([str(w.state), at.distance_to(pit)])
			if at.distance_to(Vector2(me.x, me.z)) <= Build.PIT_PAST:
				came = true
				break
		check(came, "it reached you (fire: %s)" % fire)
		check_eq(Build.crossed_unsprung(track), fire == null, "straight over an unsprung pit is a failure, round it isn't (fire: %s)" % fire)
	_clear()


func test_only_a_walk_over_the_pit_on_its_feet_is_a_failure() -> void:
	check(Build.crossed_unsprung([["hunt", 2.4], ["hunt", 0.3], ["hunt", 3.0]]), "over the middle, never tripped")
	check(not Build.crossed_unsprung([["hunt", 2.4], ["hunt", 1.5], ["hunt", 3.0]]), "came round it")
	check(not Build.crossed_unsprung([["hunt", 2.4], ["stagger", 1.0], ["hunt", 0.3], ["hunt", 3.0]]), "knocked about on the way")
	check(not Build.crossed_unsprung([]), "never seen")
