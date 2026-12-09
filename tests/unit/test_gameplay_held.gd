extends TestCase
## Others see what you hold (s2c_held, protocol v23): everyone else online is told what each
## traveller holds at rest when it changes and at login, and hears the snap when theirs breaks.

const ServerScript := preload("res://server/server.gd")


func _session(ch_name: String) -> Dictionary:
	var ch := CharacterData.normalize({"name": ch_name})
	ch.hands = HandBar.to_save(HandBar.from_save("", ch.inventory))
	return {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}


func _server() -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.sessions[1] = _session("p1")
	srv.sessions[2] = _session("p2")
	return srv


func _held(srv: Node, to: int) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if int(m[0]) == to and str(m[1]) == "s2c_held":
			out.append(m[2])
	return out


func test_others_are_told_when_your_hand_changes() -> void:
	var srv := _server()
	srv.give_item(1, "wooden_club", 1) # goes on the bar and in hand
	check_eq(_held(srv, 2).back(), [1, "wooden_club", ""], "p2 sees p1 holding the club")
	check_eq(_held(srv, 1), [], "never told about yourself")
	srv.test_outbox.clear()
	srv.hand_request(1, 0) # put it away
	check_eq(_held(srv, 2), [[1, "", ""]], "bare hands")
	srv.test_outbox.clear()
	srv.hand_request(1, 0) # the club again
	srv.give_item(1, "ash_wood", 4)
	check_eq(_held(srv, 2), [[1, "wooden_club", ""]], "once per change, nothing for wood")
	srv.test_outbox.clear()
	srv.pack_drop(1, "wooden_club", 0)
	check_eq(_held(srv, 2).back(), [1, "", ""], "dropped: the hand is empty")
	srv.free()


func test_a_break_snaps_for_everyone() -> void:
	var srv := _server()
	srv.give_item(1, "wooden_club", 1)
	srv._set_wear(1, {"wooden_club": Wear.life("wooden_club") - 1})
	srv.test_outbox.clear()
	check_eq(srv.wear_use(1, "wooden_club"), "broke")
	check_eq(_held(srv, 2).back(), [1, "", "broke"], "p2 hears it snap, and p1's hand is empty")
	srv.free()


func test_a_login_is_told_what_everyone_holds() -> void:
	var srv := _server()
	srv.give_item(1, "wooden_spear", 1)
	srv.test_outbox.clear()
	srv._send_world_state(2)
	check(_held(srv, 2).has([1, "wooden_spear", ""]), "the newcomer sees the spear: %s" % [_held(srv, 2)])
	srv.free()


func test_the_client_hand_follows_and_draws() -> void:
	var kit := HandKit.new()
	check_eq(kit.want(7, 0.0), "", "nothing known")
	check(kit.held(7, "wooden_spear"), "a change")
	check_eq(kit.want(7, 0.0), "wooden_spear", "held at rest")
	check(not kit.held(7, "wooden_spear"), "the same again is no change (no second draw)")
	kit.swung(7, "fists", 1.0, 0.5)
	check_eq(kit.want(7, 1.2), "", "a swing shows what was swung")
	check_eq(kit.want(7, 5.0), "wooden_spear", "then back to what they hold")
	check(kit.held(7, ""), "put away")
	check_eq(kit.want(7, 5.0), "")
