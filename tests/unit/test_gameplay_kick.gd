extends TestCase
## Kicked (Gloam.CRAWLER_KICK): a light blow on a crawler at your feet knocks it back and holds it
## reeling for CRAWLER_KICK_SECONDS; once its claw is winding up the claw still comes. A walker
## isn't kicked by a jab.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _crawler(g: Dictionary) -> Dictionary:
	var c := Gloam.rise(g, _here(), 0.0, 1, "walker")
	c.kind = "crawler"
	c.state = "hunt"
	c.prey = 1
	return c


func test_a_jab_kicks_a_crawler_back() -> void:
	var g := Gloam.new_state()
	var c := _crawler(g)
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -1.2)}
	var r := Gloam.strike(g, int(c.id), 1, me.pos, 1.0, Weapons.damage(Weapons.FISTS, "light"), false)
	check(bool(r.kicked), "kicked")
	check_eq(str(c.state), "stagger", "it reels")
	check_eq(int(g.get("kicks", 0)), 1, "counted")
	var t := 1.0
	var bites := 0
	var farthest := 0.0
	while t < 1.0 + Gloam.CRAWLER_KICK_SECONDS:
		t += DT
		bites += (Gloam.step(g, [me], [], t, DT, true).grabs as Array).size()
		farthest = maxf(farthest, Vector2(c.pos.x - me.pos.x, c.pos.z - me.pos.z).length())
	check_eq(bites, 0, "no claw while it reels")
	check(farthest >= 1.2 + Gloam.CRAWLER_KICK * 0.7, "knocked back: %.2f m" % farthest)
	check(farthest > Gloam.blow_start("crawler"), "out of its lunge's reach")


func test_its_raised_claw_still_comes() -> void:
	var g := Gloam.new_state()
	var c := _crawler(g)
	c.state = "grab"
	c.grab_at = 1.5
	var r := Gloam.strike(g, int(c.id), 1, _here() + Vector3(0, 0, -1.2), 1.0, 4.0, false)
	check(not bool(r.kicked), "too late to kick")
	check_eq(str(c.state), "grab", "the claw still comes")


func test_a_walker_is_not_kicked() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1, "walker")
	w.state = "hunt"
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.2), 1.0, 4.0, false)
	check(not bool(r.kicked), "a walker isn't kicked")
	check_near(float(w.get("shove_m", 0.0)), Gloam.JAB_SHOVE, 0.001, "only the jab's short hitch (Gloam.JAB_HITCH), not the crawler's kick")


func test_a_heavy_still_finishes() -> void:
	var g := Gloam.new_state()
	var c := _crawler(g)
	var r := Gloam.strike(g, int(c.id), 1, _here(), 1.0, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(not bool(r.kicked), "a haymaker is the finish, not a kick")
	check_near(float(c.hp), Gloam.max_hp("crawler") - Weapons.damage(Weapons.FISTS, "heavy") * Gloam.GROUND_HEAVY, 0.01, "on the ground: double")


func test_dev_command_rigs_a_crawler_at_your_feet() -> void:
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
	var line: String = srv.gloam_command(1, "kick")
	check(line.begins_with("A crawler rises"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "crawler", "a crawler")
	var d := Vector2(w.pos.x - here.x, w.pos.z - here.z).length()
	check(d - Gloam.radius("crawler") <= Weapons.reach(Weapons.FISTS, "light"), "in a jab's reach: %.2f m" % d)
	check(d > Gloam.blow_start("crawler"), "not yet lunging")
	srv.free()


func _wire(id: int, kind: String, state: String) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), 0.0, Gloam.KIND_ORDER.find(kind)])


func test_the_client_shows_the_kick_on_the_frame() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(3, "crawler", "hunt"), 1.0)
	v.struck("light", [3], [], 1.05)
	check_eq(v.state(3), "stagger", "it reels at once")
	check(v.since_stagger(3, 1.1) < 0.2, "from the frame the jab landed")
	check_eq(v.kicks, 1, "counted")
	v.feed(_wire(4, "crawler", "grab"), 1.0)
	v.struck("light", [4], [], 1.05)
	check_eq(v.state(4), "grab", "a raised claw still comes")
	v.feed(_wire(5, "walker", "hunt"), 1.0)
	v.struck("light", [5], [], 1.05)
	check_eq(v.kicks, 1, "a walker isn't kicked (it only hitches, Gloam.JAB_HITCH)")
