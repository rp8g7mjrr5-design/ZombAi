extends TestCase
## "/vitals heal" (dev and bot servers): full health and stamina, not winded, so a bot's
## scripted fight (gameplay_brute and the rest) starts the same whatever the run did before.

const ServerScript := preload("res://server/server.gd")


func test_heal_fills_the_bars() -> void:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var v: Dictionary = srv.vitals_of(1)
	v.hp = 12.0
	v.stamina = 0.0
	v.winded_until = 200.0
	srv.vitals_command(1, "/vitals heal")
	check_eq(float(v.hp), Vitals.MAX_HP, "full health")
	check_eq(float(v.stamina), Vitals.MAX_STAMINA, "full stamina")
	check(float(v.winded_until) < srv.test_now, "not winded")
	srv.free()
