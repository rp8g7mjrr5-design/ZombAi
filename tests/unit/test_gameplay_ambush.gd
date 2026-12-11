extends TestCase
## The ambush (Gloam.AMBUSH): the first blow on a walker that hasn't seen anyone (wandering, or
## shuffling toward a noise: Gloam.UNAWARE) lands twice as hard, so sneaking up with a club or
## opening with a quiet arrow pays. Once struck it hunts, and the next blow is plain. A walker
## down on the ground takes the finish (GROUND_HEAVY) instead, never both.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func test_the_first_blow_on_an_unaware_walker_is_an_ambush() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0)
	check_eq(str(w.state), "wander", "a fresh walker wanders")
	check(Gloam.unaware(w), "it hasn't seen anyone")
	var r := Gloam.strike(g, int(w.id), 1, _here(), 1.0, 10.0, false)
	check(bool(r.ambush), "an ambush")
	check_near(float(w.hp), Gloam.max_hp("walker") - 10.0 * Gloam.AMBUSH, 0.001, "twice as hard")
	check(str(w.state) in ["hunt", "stagger"] and int(w.prey) == 1, "now it knows (after the jab's hitch, Gloam.JAB_HITCH)")
	var r2 := Gloam.strike(g, int(w.id), 1, _here(), 1.5, 5.0, false)
	check(not bool(r2.ambush), "the second blow isn't")
	check_near(float(w.hp), Gloam.max_hp("walker") - 10.0 * Gloam.AMBUSH - 5.0, 0.001, "plain damage")


func test_drawn_counts_hunting_does_not() -> void:
	var g := Gloam.new_state()
	var drawn := Gloam.rise(g, _here(), 0.0)
	drawn.state = "drawn"
	check(bool(Gloam.strike(g, int(drawn.id), 1, _here(), 1.0, 4.0, false).ambush), "drawn by a noise: still unaware")
	for st in ["hunt", "grab", "recover", "stagger", "wary"]:
		var w := Gloam.rise(g, _here(), 0.0)
		w.state = st
		w.grab_at = 5.0
		check(not bool(Gloam.strike(g, int(w.id), 1, _here(), 1.0, 4.0, false).ambush), "%s: it knows you're there" % st)


func test_an_arrow_or_a_club_drops_an_unaware_walker() -> void:
	check(Weapons.damage("short_bow", "heavy") * Gloam.AMBUSH >= Gloam.max_hp("walker"), "one full draw")
	check(Weapons.damage("wooden_club", "heavy") * Gloam.AMBUSH >= Gloam.max_hp("walker"), "one club haymaker from behind")
	check(Weapons.damage(Weapons.FISTS, "heavy") * Gloam.AMBUSH < Gloam.max_hp("walker"), "but not a bare fist")
	check(Weapons.damage("stone_maul", "heavy") * Gloam.AMBUSH < Gloam.max_hp("brute"), "and never a brute")


func test_far_summon_is_unaware() -> void:
	var here := _here()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var reply: String = srv.gloam_command(1, "far")
	check(reply.begins_with("A Zombai rises %d m" % roundi(Gloam.SUMMON_FAR)), reply)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(int(w.bound), -1, "not bound: it hasn't seen you")
	check(Gloam.unaware(w), "wandering")
	check(Vector2(w.pos.x - here.x, w.pos.z - here.z).length() > Gloam.sight(true), "past any walker's sight")
	check(srv.gloam_command(1, "rest").contains("crumbles"), "and it can be laid to rest")
	srv.free()


func test_the_client_hears_it_deeper() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0)
	var Client := load("res://client/client.gd")
	var c: Node = Client.new()
	c.logged_in = true
	c.zombai.feed(Gloam.to_wire_near(g, _here(), GameConfig.VIEW_RANGE, 0.0), c._now())
	c._on_zombai_struck(7, "light", [int(w.id)], [])
	check_eq(int(c.ambushes_seen), 1, "a blow on one that hadn't seen anyone")
	w.state = "hunt"
	c.zombai.feed(Gloam.to_wire_near(g, _here(), GameConfig.VIEW_RANGE, 0.0), c._now() + 0.2)
	c._on_zombai_struck(7, "light", [int(w.id)], [])
	check_eq(int(c.ambushes_seen), 1, "struck, it turns on you: the next isn't")
	c.free()
