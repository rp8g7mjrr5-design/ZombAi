extends TestCase
## They falter (Gloam.FALTER_SECONDS): put one down with a heavy blow and the others coming for
## you close by flinch for a moment. A jab's kill doesn't; brutes, hounds, far ones and ones
## after someone else don't.

const ServerScript := preload("res://server/server.gd")
const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _walker(g: Dictionary, north: float, kind: String = "walker", prey: int = 1) -> Dictionary:
	var w := Gloam.rise(g, _here() + Vector3(0, 0, -north), 0.0, -1, kind)
	w.state = "hunt"
	w.prey = prey
	return w


func test_the_others_falter() -> void:
	var g := Gloam.new_state()
	var first := _walker(g, 1.2)
	first.hp = 1.0
	var near := _walker(g, 3.5)
	var r := Gloam.strike(g, int(first.id), 1, _here(), 1.0, 20.0, true)
	check(bool(r.down), "down")
	check_eq(r.faltered, [int(near.id)], "the one behind it flinched")
	check_eq(str(near.state), "stagger", "it reels")
	check_eq(int(g.falters), 1, "counted")
	var me := {"id": 1, "pos": _here()}
	var t := 1.0
	while t < 1.0 + Gloam.FALTER_SECONDS + DT * 2.0:
		t += DT
		check((Gloam.step(g, [me], [], t, DT, true).grabs as Array).is_empty(), "no grab while it falters")
	check_eq(str(near.state), "hunt", "then it comes on")


func test_a_jab_kill_doesnt() -> void:
	var g := Gloam.new_state()
	var first := _walker(g, 1.2)
	first.hp = 1.0
	var near := _walker(g, 3.5)
	var r := Gloam.strike(g, int(first.id), 1, _here(), 1.0, 5.0, false)
	check(bool(r.down), "down")
	check((r.get("faltered", []) as Array).is_empty(), "a jab's kill doesn't shake them")
	check_eq(str(near.state), "hunt", "it keeps coming")


func test_who_doesnt_falter() -> void:
	var g := Gloam.new_state()
	var first := _walker(g, 1.2)
	first.hp = 1.0
	var brute := _walker(g, 2.5, "brute")
	var hound := _walker(g, 2.5, "hound")
	var far := _walker(g, 1.2 + Gloam.FALTER_RADIUS + 1.0)
	var other := _walker(g, 3.0, "walker", 2)
	var grabbing := _walker(g, 2.0)
	grabbing.state = "grab"
	var r := Gloam.strike(g, int(first.id), 1, _here(), 1.0, 20.0, true)
	check((r.faltered as Array).is_empty(), "none of them: %s" % [r.faltered])
	check_eq(str(brute.state), "hunt", "a brute doesn't flinch")
	check_eq(str(hound.state), "hunt", "a hound is cowed, not this")
	check_eq(str(far.state), "hunt", "too far to see it fall")
	check_eq(str(other.state), "hunt", "after someone else")
	check_eq(str(grabbing.state), "grab", "one mid-blow keeps its blow")


func test_the_rig() -> void:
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
	var line: String = srv.gloam_command(1, "falter")
	check(line.begins_with("A Zombai rises"), line)
	check_eq(srv.gloam.walkers.size(), 2, "two rise")
	var sw := {"yaw": 0.0, "weapon": Weapons.FISTS, "kind": "heavy", "landed": true}
	srv._land_swing(1, sw, srv.test_now)
	check_eq(srv.gloam.walkers.size(), 1, "the first is down")
	check_eq(str(srv.gloam.walkers[0].state), "stagger", "the second falters")
	check_eq(int(srv.sessions[1].get("falters", 0)), 1, "counted for you")
	srv.free()
