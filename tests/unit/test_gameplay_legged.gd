extends TestCase
## Legged (Gloam.legged): a snap shot (a light draw) that strikes a sprinter running at you
## takes its legs: it goes down, open to the finish. Not a walker, not one mid-swipe, not a full draw.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _sprinter(g: Dictionary, st: String = "hunt", kind: String = "sprinter") -> Dictionary:
	var w := Gloam.rise(g, _here() + Vector3(0, 0, 5), 0.0, 1, kind)
	w.state = st
	w.prey = 1
	return w


func test_a_running_sprinter_goes_down() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	check(Gloam.legged(g, int(w.id), 1.0), "legged")
	check_eq(str(w.state), "trip", "down it goes")
	check(Gloam.is_down(w, 1.0 + Gloam.TRIP_FALL), "open to the finish")
	check_eq(int(g.legged), 1, "counted")


func test_who_keeps_their_legs() -> void:
	var g := Gloam.new_state()
	check(not Gloam.legged(g, int(_sprinter(g, "grab").id), 1.0), "mid-swipe: the check is the answer there")
	check(not Gloam.legged(g, int(_sprinter(g, "hunt", "walker").id), 1.0), "a walker just takes the arrow")
	check(not Gloam.legged(g, int(_sprinter(g, "hunt", "brute").id), 1.0), "a brute too")
	check(not Gloam.legged(g, 999, 1.0), "nobody")


func _server() -> Node:
	var srv: Node = ServerScript.new()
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
	return srv


func test_a_snap_shot_legs_it_a_full_draw_doesnt() -> void:
	var srv := _server()
	srv.archery_command(1, "")
	var w := _sprinter(srv.gloam)
	w.hp = 100.0 # (it takes the arrows and stays up, so only the legs are in question)
	srv._land_swing(1, {"yaw": 0.0, "weapon": "short_bow", "kind": "light", "landed": true}, srv.test_now)
	check_eq(int(w.struck), 1, "the arrow struck it")
	check_eq(str(w.state), "trip", "a snap shot takes its legs")
	check_eq(int(srv.sessions[1].get("legged", 0)), 1, "counted for you")
	var v := _sprinter(srv.gloam)
	w.state = "stagger" # out of the line of fire's way: the next arrow is for v
	srv.gloam.walkers.erase(w)
	v.hp = 100.0
	srv._land_swing(1, {"yaw": 0.0, "weapon": "short_bow", "kind": "heavy", "landed": true}, srv.test_now)
	check_eq(int(v.struck), 1, "the full draw struck it")
	check(str(v.state) != "trip", "a full draw just hits harder")
	srv.free()
