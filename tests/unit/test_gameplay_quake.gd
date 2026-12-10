extends TestCase
## The quake (Gloam.QUAKE_AT): a brute's slam that meets only earth (dodged late) throws down the
## other dead on their feet round where its fists landed.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


## A brute at the spot facing +z, its slam just closed on air (recover).
func _brute(g: Dictionary) -> Dictionary:
	var b := Gloam.rise(g, _here(), 0.0, -1, "brute")
	b.state = "recover"
	b.until = 3.0
	b.yaw = 0.0
	b.prey = 1
	return b


func _other(g: Dictionary, off: Vector3, st: String = "hunt", kind: String = "walker") -> Dictionary:
	var o := Gloam.rise(g, _here() + off, 0.0, -1, kind)
	o.state = st
	o.prey = 1
	return o


func test_the_slam_throws_them_down() -> void:
	var g := Gloam.new_state()
	var b := _brute(g)
	var a := _other(g, Vector3(0.4, 0, Gloam.QUAKE_AT))
	var c := _other(g, Vector3(-0.8, 0, Gloam.QUAKE_AT + 0.6), "grab")
	check(Gloam.overreach(g, int(b.id), 1.0), "its fists are buried")
	check_eq(str(a.state), "trip", "the one where it landed goes down")
	check_eq(str(c.state), "trip", "and the one beside it, its grab gone")
	check(Gloam.is_down(a, 1.0 + Gloam.TRIP_FALL), "down: open to the finish")
	check_eq(int(g.quakes), 2, "counted")


func test_who_keeps_their_feet() -> void:
	var g := Gloam.new_state()
	var b := _brute(g)
	var far := _other(g, Vector3(0, 0, Gloam.QUAKE_AT + Gloam.QUAKE_RADIUS + 0.5))
	var behind := _other(g, Vector3(0, 0, -1.5))
	var brute := _other(g, Vector3(0, 0, Gloam.QUAKE_AT), "hunt", "brute")
	var hound := _other(g, Vector3(0.5, 0, Gloam.QUAKE_AT), "hunt", "hound")
	Gloam.overreach(g, int(b.id), 1.0)
	for o in [far, behind, brute, hound]:
		check_eq(str(o.state), "hunt", "%s %d keeps its feet" % [str(o.kind), int(o.id)])
	check_eq(int(g.get("quakes", 0)), 0, "none")


func test_a_walker_overreach_is_no_quake() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, -1, "walker")
	w.state = "recover"
	w.yaw = 0.0
	var a := _other(g, Vector3(1.5, 0, Gloam.QUAKE_AT))
	Gloam.overreach(g, int(w.id), 1.0)
	check(str(a.state) != "trip", "only a brute's slam shakes the ground")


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
	var line: String = srv.gloam_command(1, "quake")
	check(line.begins_with("A brute rises"), line)
	var b: Dictionary = srv.gloam.walkers[0]
	var u: Dictionary = srv.gloam.walkers[1]
	check_eq(str(b.kind), "brute", "a brute")
	b.state = "recover"
	check(Gloam.overreach(srv.gloam, int(b.id), srv.test_now), "a late dodge")
	check_eq(str(u.state), "trip", "the one behind you goes down")
	srv.free()
