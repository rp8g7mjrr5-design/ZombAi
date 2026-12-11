extends TestCase
## Basics 2, the walk back to your sack, on the islands players really play (the live one,
## generator v2, and v3; gameplay "the sack on the island in the bot test"). Sacks' own tests
## use a flat made-up world; this one falls on the real ground: at the middle of every ruin
## (where the guards put you down) and on a coarse grid over the whole island. Wherever you
## fall you must come to on dry ground outside any ruin, a short walk from your sack, never on
## the spawn beach half the island away. Before the wider rings, a fall in the middle of the
## live island's market town (70 m across its middle) woke you about 600 m off, at spawn.

const ServerScript := preload("res://server/server.gd")
const ISLANDS := ["1126:2:3000", "1126:3:3000"]
const GRID := 150.0 ## metres between grid falls
const WALK_BACK_MAX := 45.0 ## seconds: "well under a minute", wading included
const REACH := 1.4 ## stop this close to the sack (Loot.REACH is 2.5)


func _server(spec: String) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.use_world(WorldGen.parse(spec))
	var ch := CharacterData.normalize({"name": "Ash"})
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _done(srv: Node) -> void:
	srv.use_world(WorldGen.parse(""))
	srv.free()


func _place(srv: Node, p: Vector3) -> void:
	var ch: Dictionary = srv.sessions[1].character
	ch.x = p.x
	ch.y = p.y
	ch.z = p.z


## Seconds on foot from `a` to `b` in a straight line, slowed where it wades.
func _walk_secs(a: Vector3, b: Vector3) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var k := maxi(1, ceili(d / 2.0))
	var t := 0.0
	for i in k:
		var p := a.lerp(b, (i + 0.5) / k)
		p.y = Terrain.height(p.x, p.z)
		t += (d / k) / (GameConfig.WALK_SPEED * Wade.factor(p))
	return t


## Every check on one fall at `fall`: where the server says you come to.
func _check_fall(srv: Node, spec: String, fall: Vector3, what: String) -> void:
	var at: Vector3 = srv.come_to_spot(1, fall)
	var d := Vector2(at.x - fall.x, at.z - fall.z).length()
	var label := "%s, %s at (%.0f, %.0f)" % [spec, what, fall.x, fall.z]
	check(d <= maxf(Sacks.COME_TO_LANDING, Sacks.COME_TO_FARTHEST) + 1.0, "%s: you come to %.0f m off, a short walk" % [label, d])
	check(Gloam.good_ground(at.x, at.z), "%s: on dry ground" % label)
	check(Ruins.at(at).is_empty(), "%s: outside any ruin" % label)
	check(_walk_secs(at, fall) <= WALK_BACK_MAX, "%s: back to the sack in %.0f s" % [label, _walk_secs(at, fall)])


func test_a_fall_at_any_ruin_or_anywhere_wakes_you_a_short_walk_off() -> void:
	for spec in ISLANDS:
		var srv := _server(spec)
		var ruins := 0
		for r in Ruins.all():
			var c: Vector3 = r.pos
			if Gloam.good_ground(c.x, c.z):
				ruins += 1
				_check_fall(srv, spec, Vector3(c.x, Terrain.height(c.x, c.z), c.z), "the middle of %s" % r.kind)
		check(ruins >= 20, "%s: falls at %d ruins" % [spec, ruins])
		var falls := 0
		var lim := WorldGen.half_size() - 60.0
		var x := -lim
		while x <= lim:
			var z := -lim
			while z <= lim:
				if Gloam.good_ground(x, z):
					falls += 1
					_check_fall(srv, spec, Vector3(x, Terrain.height(x, z), z), "a fall")
				z += GRID
			x += GRID
		check(falls >= 100, "%s: %d grid falls" % [spec, falls])
		_done(srv)


func test_falling_in_the_market_town_you_walk_back_and_take_it_all_back() -> void:
	var srv := _server("1126:2:3000")
	var town := {}
	for r in Ruins.all():
		if str(r.kind) == "market_town":
			town = r
	check(not town.is_empty(), "the live island has its market town")
	if town.is_empty():
		_done(srv)
		return
	var c: Vector3 = town.pos
	var fall := Vector3(c.x, Terrain.height(c.x, c.z), c.z)
	_place(srv, fall)
	srv.give_item(1, "ash_wood", 7)
	srv.give_item(1, "stone", 4)
	srv.hurt(1, 500.0)
	var ch: Dictionary = srv.sessions[1].character
	var woke := CharacterData.position(ch)
	var d := Vector2(woke.x - fall.x, woke.z - fall.z).length()
	check(d > float(town.radius) and d <= Sacks.COME_TO_FARTHEST + 0.5, "you wake just outside the town, %.0f m from the sack" % d)
	check(woke.distance_to(WorldGen.spawn_point()) > 100.0, "not back on the spawn beach")
	var sack: Dictionary = srv.sack_of(1)
	check_eq(sack.get("items", {}), {"ash_wood": 4, "stone": 2}, "the drop lies in the sack")
	# Walk back the way a player holds W, through the town's streets (ruins don't block feet).
	var spent := 0.0
	while spent < WALK_BACK_MAX:
		var p := CharacterData.position(ch)
		var to := Vector2(fall.x - p.x, fall.z - p.z)
		if to.length() <= REACH:
			break
		srv.sessions[1].move = to.normalized()
		srv.sessions[1].yaw = atan2(to.x, to.y)
		srv.test_now += GameConfig.TICK_DT
		srv._tick()
		spent += GameConfig.TICK_DT
	srv.sessions[1].move = Vector2.ZERO
	check(spent < WALK_BACK_MAX, "back at the sack in %.1f s" % spent)
	var r: Dictionary = srv.search_start(1)
	check(r.ok, "the search begins: %s" % str(r))
	var n := int(round((Loot.SEARCH_SECONDS + 0.2) / GameConfig.TICK_DT))
	for i in n:
		srv.test_now += GameConfig.TICK_DT
		srv._tick()
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 7, "all the wood back")
	check_eq(Inventory.count(ch.inventory, "stone"), 4, "and the stone")
	check_eq(srv.sack_of(1), {}, "the sack is gone")
	_done(srv)
