extends TestCase
## Basics 2, the walk back to your sack in the bot test, on the island (behaviour
## gameplay_island_sack, run_bot_test.run_island_fall): its rules here. It draws a guard off its
## ruin before it lets it grab, waits out a Zombai standing over its sack, accepts only a come-to
## the server's rule allows, and plays the fall, the walk back and the open in order; it stays
## quiet on every other bot. The island the phase plays (generator v4) has a ruin near every
## landing and a short walk back from a fall at every ruin.

const IslandSack := preload("res://tests/bot_test/behaviours/gameplay_island_sack.gd")
const ServerScript := preload("res://server/server.gd")
const WORLD := "1126:4:3000" ## run_bot_test.BASICS_WORLD, where the phase plays


class FakeBot:
	extends Node
	var args := {}
	var failures: Array = []
	var bot_name := "botx_fall"
	var elapsed := 0.0
	var my_pos := Vector3.ZERO
	var have_pos := true
	var move := Vector2.ZERO
	var yaw := 0.0
	var duration := 300.0
	var sent: Array = []

	func _fail(msg: String) -> void:
		failures.append(msg)

	func send_play(method: String, call_args: Array = []) -> bool:
		sent.append([method, call_args])
		return true


class FakeNet:
	extends Node
	signal gloam_changed(entries: PackedFloat32Array)
	signal sack_changed(entries: PackedFloat32Array)
	signal place_result(item: String, ok: bool, reason: String, text: String)
	signal system_message(text: String)
	signal inventory_changed(items: Dictionary)


func _behaviour(args: Dictionary) -> Array:
	var bot := FakeBot.new()
	bot.args = args
	var net := FakeNet.new()
	var b = IslandSack.new()
	b.bot = bot
	b.name = "gameplay_island_sack"
	b.setup(net)
	return [b, bot, net]


func _free(parts: Array) -> void:
	parts[1].free()
	parts[2].free()


func test_it_stays_quiet_on_every_other_bot() -> void:
	var p := _behaviour({})
	var b = p[0]
	b.on_login(false, {"inventory": {"ash_wood": 8}})
	b.on_play(0.1)
	check(not b.active, "off without --island-fall")
	check_eq(p[1].sent, [], "sends nothing")
	check_eq(p[1].failures, [], "fails nothing")
	_free(p)


func test_it_draws_a_guard_off_its_ruin_before_it_lets_it_grab() -> void:
	var centre := Vector2(100, 50)
	var me := Vector2(110, 50) # 10 m out on a 20 m pad
	var walker := Vector2(106, 50)
	var d: Vector2 = IslandSack.lure_dir(me, centre, 20.0, walker)
	check(d.x > 0.9, "straight out from the ruin's middle: %s" % d)
	# The walker stands between us and the way out: go round its side, never into it.
	var round: Vector2 = IslandSack.lure_dir(me, centre, 20.0, Vector2(113, 50))
	check(round.dot((me - Vector2(113, 50)).normalized()) > 0.0, "away from it, not into it: %s" % round)
	check_eq(IslandSack.lure_dir(Vector2(151, 50), centre, 20.0, walker), Vector2.ZERO,
		"past the pad's edge by LURE_OUT: stand and take it")
	check(IslandSack.lure_dir(centre, centre, 20.0, walker).length() > 0.99, "even from the very middle")


func test_a_zombai_over_the_sack_is_waited_out() -> void:
	var at := Vector3(10, 0, 10)
	var near := {"id": 3, "x": 15.0, "z": 10.0, "kind": "walker", "state": "wander"}
	var far := {"id": 4, "x": 40.0, "z": 10.0, "kind": "walker", "state": "wander"}
	check_eq(int(IslandSack.guarding([far, near], at).get("id", -1)), 3, "the one 5 m off stands over it")
	check(IslandSack.guarding([far], at).is_empty(), "30 m off is clear")


func test_every_landing_has_a_ruin_and_every_ruin_a_short_walk_back() -> void:
	WorldGen.apply(WorldGen.parse(WORLD))
	var landings := WorldGen.landings()
	check(landings.size() >= 4, "%d landings" % landings.size())
	for l in landings:
		var at := Vector3((l as Vector2).x, 0.0, (l as Vector2).y)
		var r: Dictionary = IslandSack.pick_ruin(at)
		check(not r.is_empty(), "a ruin to walk to from the landing at %s" % at)
		if not r.is_empty():
			# The phase plays BASICS_PLAY-like time: the walk out must leave room for the fall and back.
			check(IslandSack.flat_distance(at, r.pos) <= 900.0, "%s is %.0f m from the landing at %s" % [Ruins.title(r), IslandSack.flat_distance(at, r.pos), at])
	# Wherever the guard puts us down, on the pad or drawn off it, the server's come-to passes.
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.use_world(WorldGen.parse(WORLD))
	srv.sessions[1] = {"logged_in": true, "character": CharacterData.normalize({"name": "Ash"})}
	var falls := 0
	for r in Ruins.all():
		var c: Vector3 = r.pos
		for k in 4:
			var a := TAU * k / 4.0
			var f := c + Vector3(cos(a), 0.0, sin(a)) * (float(r.radius) + IslandSack.LURE_OUT * 0.5 * float(k % 2))
			if not Gloam.good_ground(f.x, f.z):
				continue
			f.y = Terrain.height(f.x, f.z)
			var woke: Vector3 = srv.come_to_spot(1, f)
			falls += 1
			check_eq(IslandSack.came_to_problem(woke, f, landings), "", "a fall at %s by %s" % [f, Ruins.title(r)])
	check(falls >= 40, "%d falls checked" % falls)
	srv.use_world(WorldGen.parse(""))
	srv.free()
	WorldGen.apply(WorldGen.parse(""))


func test_a_come_to_far_off_or_in_a_ruin_is_wrong() -> void:
	WorldGen.apply(WorldGen.parse(WORLD))
	var r: Dictionary = Ruins.all()[0]
	var in_ruin := Vector3(r.pos.x, 0.0, r.pos.z)
	check(IslandSack.came_to_problem(in_ruin, in_ruin + Vector3(60, 0, 0), []).begins_with("came to inside"), "inside a ruin")
	var dry := Vector3.INF
	var lim := WorldGen.half_size() - 300.0
	var x := -lim
	while dry == Vector3.INF and x <= lim:
		var z := -lim
		while z <= lim:
			if Gloam.good_ground(x, z) and Ruins.at(Vector3(x, 0, z)).is_empty():
				dry = Vector3(x, 0, z)
				break
			z += 97.0
		x += 97.0
	check(dry != Vector3.INF, "some dry ground outside the ruins")
	check_eq(IslandSack.came_to_problem(dry, dry + Vector3(60, 0, 0), []), "", "60 m off on dry ground is right")
	check(IslandSack.came_to_problem(dry, dry + Vector3(400, 0, 0), []).begins_with("came to 400 m"), "400 m off is not")
	WorldGen.apply(WorldGen.parse(""))


func test_the_fall_the_walk_back_and_the_open() -> void:
	WorldGen.apply(WorldGen.parse(WORLD))
	var p := _behaviour({"island-fall": true})
	var b = p[0]
	var bot: FakeBot = p[1]
	var net: FakeNet = p[2]
	var l: Vector2 = WorldGen.landings()[0]
	bot.my_pos = Vector3(l.x, 0.0, l.y)
	b.on_login(false, {"inventory": {"ash_wood": 8, "stone": 6}})
	check_eq(b.step, "out", "out to the ruin")
	bot.elapsed = 3.0
	b.on_play(0.1)
	check(not b.ruin.is_empty(), "picked a ruin")
	check(bot.move.length() > 0.5, "walking to it")
	# Knocked down by its guard: the sack where we fell, and we come to a walk off.
	var fall := Vector3(b.ruin.pos.x + float(b.ruin.radius) + IslandSack.LURE_OUT, 0.0, b.ruin.pos.z)
	bot.my_pos = fall
	net.system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	check_eq(b.step, "down", "down")
	net.sack_changed.emit(Sacks.to_wire({"pos": fall, "items": {"ash_wood": 4, "stone": 3}}))
	var srv: Node = ServerScript.new()
	srv.use_world(WorldGen.parse(WORLD))
	srv.sessions[1] = {"logged_in": true, "character": CharacterData.normalize({"name": "Ash"})}
	bot.my_pos = srv.come_to_spot(1, Vector3(fall.x, Terrain.height(fall.x, fall.z), fall.z))
	srv.free()
	bot.elapsed = 6.0
	b.on_play(0.1)
	check_eq(b.step, "back", "walking back")
	check_eq(bot.failures, [], "a good come-to")
	# A walker stands over the sack: hold off.
	bot.my_pos = fall + Vector3(26, 0, 0)
	net.gloam_changed.emit(PackedFloat32Array([9, fall.x + 3.0, fall.z, 0.0, 0, 0.0, 0]))
	b.on_play(0.1)
	check_eq(bot.move, Vector2.ZERO, "waits it out %.0f m off" % IslandSack.HOLD_M)
	bot.elapsed = 9.0
	net.gloam_changed.emit(PackedFloat32Array())
	b.on_play(0.1)
	check(bot.move.x < -0.5, "then walks in once it's gone: %s" % bot.move)
	check(float(b.sack.waited_secs) >= 2.9, "the wait is counted: %s" % b.sack.waited_secs)
	# At the sack: stand a beat, then open it.
	bot.my_pos = fall + Vector3(1.0, 0, 0)
	b.on_play(0.1)
	check_eq(b.step, "open", "at the sack")
	bot.elapsed = 9.5
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["search"]], "opens it with the E key's search")
	b._pack_before = 7
	net.inventory_changed.emit({"ash_wood": 8, "stone": 6})
	net.place_result.emit("search", true, "", "You take back 4 Ash Wood, 3 Stone.")
	check_eq(b.step, "done", "done")
	bot.elapsed = 10.2
	b.on_play(0.1)
	check_eq(int(b.sack.fetched), 1, "fetched, and the pack grew")
	check_eq(bot.failures, [], "no failures")
	_free(p)
	WorldGen.apply(WorldGen.parse(""))


func test_a_zombai_that_never_sees_us_is_called_with_a_swing() -> void:
	# CI #673's first run: a walker behind the farmstead's wall never saw the bot all run.
	WorldGen.apply(WorldGen.parse(WORLD))
	var p := _behaviour({"island-fall": true})
	var b = p[0]
	var bot: FakeBot = p[1]
	var net: FakeNet = p[2]
	b.on_login(false, {"inventory": {"ash_wood": 8, "stone": 6}})
	b.ruin = Ruins.all()[0]
	var c: Vector3 = b.ruin.pos
	bot.my_pos = Vector3(c.x + 5.0, 0.0, c.z)
	b.step = "take"
	for i in 10:
		bot.elapsed = 3.0 + i
		net.gloam_changed.emit(PackedFloat32Array([4, c.x, c.z, PI, 0, 0.0, 0])) # wandering, facing away
		b.on_play(0.1)
	var swings := bot.sent.filter(func(m): return m[0] == "c2s_attack")
	check(swings.size() >= 1, "swings at the air to draw it: %s" % str(bot.sent))
	check(swings.size() <= 3, "but not every frame: %d" % swings.size())
	_free(p)
	WorldGen.apply(WorldGen.parse(""))


func test_a_zombai_held_up_behind_a_wall_is_gone_to() -> void:
	# CI #673: a walker after us but held up (a wall between) while the bot stood waiting for it.
	WorldGen.apply(WorldGen.parse(WORLD))
	var p := _behaviour({"island-fall": true})
	var b = p[0]
	var bot: FakeBot = p[1]
	var net: FakeNet = p[2]
	b.on_login(false, {"inventory": {"ash_wood": 8, "stone": 6}})
	b.ruin = Ruins.all()[0]
	var c: Vector3 = b.ruin.pos
	var me := Vector3(c.x, 0.0, c.z + float(b.ruin.radius) + 5.0)
	bot.my_pos = me
	b.step = "take"
	for i in 12:
		bot.elapsed = 3.0 + i
		net.gloam_changed.emit(PackedFloat32Array([4, me.x, me.z - 10.0, 0.0, 2, 0.0, 0])) # hunting, 10 m off, still
		b.on_play(0.1)
		bot.my_pos = me # it can't come, and we haven't moved yet
	check(bot.move.y < -0.5, "walks to it once it has stood held up for %.0f s: %s" % [IslandSack.STALL, bot.move])
	check_eq(b.stalls, 1, "counted once")
	_free(p)
	WorldGen.apply(WorldGen.parse(""))
