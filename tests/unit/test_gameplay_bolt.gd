extends TestCase
## The broken pack (Gloam.HOUND_BOLT_DOWNS): drop two of a pack and the last one standing bolts
## from where its packmate fell, sees no one while it runs, and is gone HOUND_BOLT_SECONDS later.
## One down is only cowed; a pack of two that loses one doesn't bolt.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _pack(g: Dictionary) -> Array:
	var ids := Gloam.rise_pack(g, _here(), 0.0, [], 1)
	for hid in ids:
		var h := Gloam.get_by_id(g, int(hid))
		h.state = "hunt"
		h.prey = 1
	return ids


func test_one_down_is_only_cowed() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	Gloam.strike(g, int(ids[0]), 1, _here(), 1.0, 100.0, false)
	check_eq(int(g.get("bolts", 0)), 0, "no bolt yet")
	for hid in ids.slice(1):
		check_eq(str(Gloam.get_by_id(g, int(hid)).state), "hunt", "the rest still hunt")


func test_two_down_and_the_last_bolts() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	check_eq(ids.size(), 3, "a pack of three")
	Gloam.strike(g, int(ids[0]), 1, _here(), 1.0, 100.0, false)
	Gloam.strike(g, int(ids[1]), 1, _here(), 2.0, 100.0, false)
	check_eq(int(g.get("bolts", 0)), 1, "the last one bolts")
	var last := Gloam.get_by_id(g, int(ids[2]))
	check_eq(int(last.prey), -1, "it lets go of us")
	check(not g.get("pack_downs", {}).has(int(last.pack)), "the pack's tally is dropped")
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -3.0)}
	var t := 2.0
	var farthest := 0.0
	var gone_at := -1.0
	while t < 2.0 + Gloam.HOUND_BOLT_SECONDS + 1.0:
		t += DT
		var r := Gloam.step(g, [me], [], t, DT, true)
		check((r.grabs as Array).is_empty(), "no bite on the way out")
		var h := Gloam.get_by_id(g, int(ids[2]))
		if h.is_empty():
			if gone_at < 0.0:
				gone_at = t
			continue
		check(str(h.state) != "hunt", "it doesn't turn back on us")
		farthest = maxf(farthest, Vector2(h.pos.x - me.pos.x, h.pos.z - me.pos.z).length())
	check(farthest > 20.0, "it ran well off: %.1f m" % farthest)
	check(gone_at > 0.0 and gone_at <= 2.0 + Gloam.HOUND_BOLT_SECONDS + DT * 2.0, "then it's gone into the dark")


func test_a_blow_doesnt_turn_a_bolter_back() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	Gloam.strike(g, int(ids[0]), 1, _here(), 1.0, 100.0, false)
	Gloam.strike(g, int(ids[1]), 1, _here(), 2.0, 100.0, false)
	var last := Gloam.get_by_id(g, int(ids[2]))
	Gloam.strike(g, int(ids[2]), 1, _here(), 2.5, 1.0, false)
	check_eq(str(last.state), "drawn", "still running")
	check_eq(int(last.prey), 1, "(it knows who hit it)")


func test_a_pair_that_loses_one_doesnt_bolt() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	g.walkers.erase(Gloam.get_by_id(g, int(ids[2]))) # a pack that rose two strong
	Gloam.strike(g, int(ids[0]), 1, _here(), 1.0, 100.0, false)
	check_eq(int(g.get("bolts", 0)), 0, "one down of two is a cowing, not a rout")


func test_dev_fell_says_the_last_bolts() -> void:
	var srv: Node = load("res://server/server.gd").new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	var here := _here()
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	check(srv.gloam_command(1, "pack").begins_with("A pack of 3"), "a pack rises")
	check(not srv.gloam_command(1, "fell").contains("bolts"), "one down: cowed")
	check(srv.gloam_command(1, "fell").ends_with("The last one bolts."), "two down: the last bolts")
	srv.free()


func _wire(id: int, kind: String, state: String) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), 0.0, Gloam.KIND_ORDER.find(kind)])


func test_the_client_hears_it_turn_tail() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(5, "hound", "hunt"), 1.0)
	var events := v.feed(_wire(5, "hound", "drawn"), 1.2)
	check(events.any(func(e): return str(e.event) == "bolt"), "a hunting hound off to a run: it bolts")
	check_eq(v.bolts, 1, "counted")
	var w := ZombaiView.new()
	w.feed(_wire(6, "walker", "hunt"), 1.0)
	var quiet := w.feed(_wire(6, "walker", "drawn"), 1.2)
	check(not quiet.any(func(e): return str(e.event) == "bolt"), "a walker losing you doesn't")
	var x := ZombaiView.new()
	x.feed(_wire(7, "hound", "wander"), 1.0)
	check(not x.feed(_wire(7, "hound", "drawn"), 1.2).any(func(e): return str(e.event) == "bolt"), "a wandering hound drawn by a noise doesn't")


func test_a_noise_doesnt_call_a_bolter_back() -> void:
	# CI flake (2026-12-10): another player's swing near us drew the bolter back in on us.
	var g := Gloam.new_state()
	var ids := _pack(g)
	Gloam.strike(g, int(ids[0]), 1, _here(), 1.0, 100.0, false)
	Gloam.strike(g, int(ids[1]), 1, _here(), 2.0, 100.0, false)
	var last := Gloam.get_by_id(g, int(ids[2]))
	var away: Vector3 = last.target
	var drawn := Gloam.noise(g, _here(), 2.5)
	check(not drawn.has(int(last.id)), "a bolter hears no noise")
	check(Vector3(last.target).is_equal_approx(away), "it keeps running the same way")


func test_a_pack_another_player_broke_first_is_counted_not_failed() -> void:
	# CI flake on main (2026-12-15, run 49439079756): "one hound down of 3 and the rest bolted:
	# Hound 9 falls; 1 of its pack back off. The last one bolts." Another player's blow had put
	# one of the pack down first, so our first fell was the pack's second down and the bolt was
	# right. The bot reads the backed-off count from the reply and counts it, not fails.
	var Bolt: GDScript = load("res://tests/bot_test/behaviours/gameplay_bolt.gd")
	var srv: Node = load("res://server/server.gd").new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	var here := _here()
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	check(srv.gloam_command(1, "pack").begins_with("A pack of 3"), "a pack rises")
	var ids: Array = srv.sessions[1].gloam_pack
	# Someone else (player 2) puts the farthest one down first.
	Gloam.strike(srv.gloam, int(ids[2]), 2, here, 100.0, Gloam.max_hp("hound") * 10.0, false)
	var reply: String = srv.gloam_command(1, "fell")
	check_eq(Bolt.backed_off(reply), 1, "the reply says only one was left standing to back off: %s" % reply)
	check(reply.ends_with("The last one bolts."), "and our fell was the pack's second down: the last bolts")
	check(Bolt.backed_off(reply) < ids.size() - 1, "so the bot sees a packmate was lost before its fell")
	check_eq(Bolt.backed_off("Hound 4 falls; 2 of its pack back off."), 2, "a whole pack's first fell reads 2")
	check_eq(Bolt.backed_off("Hound 4 falls; 0 of its pack back off."), 0, "none left reads 0")
	check_eq(Bolt.backed_off("No hound of your pack is standing."), -1, "anything else reads -1")
	srv.free()
