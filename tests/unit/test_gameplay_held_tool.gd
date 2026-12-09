extends TestCase
## The held tool and the gathering (gameplay follow-up from #324, decided 2026-12-09): the best
## tool in the pack does the work, whatever is in your hand, and the client puts that tool in
## your hand for the gather (HandKit) and gives the hand back after. Holding the right tool is
## never a chore before a tree.

const ServerScript := preload("res://server/server.gd")


func _first(kind: String) -> Dictionary:
	for n in ResourceNodes.all():
		if n.kind == kind:
			return n
	return {}


func _server(at: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "P1"})
	ch.hands = HandBar.to_save(HandBar.from_save("", ch.inventory))
	ch.x = at.x
	ch.y = at.y
	ch.z = at.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func test_the_best_tool_in_the_pack_chops_whatever_you_hold() -> void:
	var n := _first("pine")
	var srv := _server(n.pos + Vector3(1.0, 0, 0))
	srv.give_item(1, "wooden_axe", 1)
	srv.give_item(1, "stone_axe", 1)
	srv.give_item(1, "wooden_club", 1)
	var bar: Dictionary = srv.hands_of(1)
	for slot in HandBar.SLOTS:
		if str(bar.slots[slot]) == "wooden_club":
			srv.hand_request(1, slot)
	check_eq(srv.held_of(1), "wooden_club", "the club is in hand")
	var r: Dictionary = srv.gather_start(1, n.id)
	check(r.ok, "started: %s" % r.reason)
	var inv: Dictionary = srv.sessions[1].character.inventory
	check_eq(r.seconds, GatherChannel.seconds_at(n.id, {"stone_axe": 1}), "the stone axe's pace, not bare hands' or the club's")
	check_eq(Gathering.tool_for("pine", inv), "stone_axe", "the same tool the client shows in hand (HandKit.own_tool)")
	check_eq(srv.held_of(1), "wooden_club", "and the hand bar is left as you set it")
	srv.free()
