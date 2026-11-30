extends TestCase
## Basics 2: a safe first minute ashore. For Gloam.ASHORE_GRACE seconds after a player washes
## up (a login, or coming to after a knock-down), while they stay within Gloam.ASHORE_RADIUS of
## where they came ashore, no walker rises near them and none takes notice of them. Striking a
## walker ends it; a bound /gloam walker ignores it.

const ServerScript := preload("res://server/server.gd")
const DT := 0.05


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A spot on dry ground well outside the meadow (like test_gameplay_gloam's).
func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _server(pos: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = pos.x
	ch.y = pos.y
	ch.z = pos.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func test_grace_lasts_a_minute_and_only_about_the_landing() -> void:
	var land := Vector3(10, 0, 10)
	check(Gloam.ASHORE_GRACE >= 45.0 and Gloam.ASHORE_GRACE <= 90.0, "about a minute")
	check(Gloam.in_grace(land, 100.0, land, 100.0), "just washed up")
	check(Gloam.in_grace(land, 100.0, land + Vector3(30, 5, 0), 100.0 + Gloam.ASHORE_GRACE - 1.0), "looking round the beach")
	check(not Gloam.in_grace(land, 100.0, land, 100.0 + Gloam.ASHORE_GRACE), "a minute on: over")
	check(not Gloam.in_grace(land, 100.0, land + Vector3(Gloam.ASHORE_RADIUS + 1.0, 0, 0), 110.0), "walked off: over")
	check(not Gloam.in_grace(land, -INF, land, 100.0), "never came ashore (or it was ended)")
	check_eq(roundi(Gloam.grace_left(land, 100.0, land, 130.0)), roundi(Gloam.ASHORE_GRACE - 30.0))


func test_a_walker_in_sight_leaves_someone_just_ashore_be() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.rise(g, here + Vector3(4, 0, 0), 100.0)
	var fresh := [{"id": 1, "pos": here, "ashore": here}]
	var t := 100.0
	var grabs := 0
	for i in 200: # ten seconds side by side
		t += DT
		grabs += Gloam.step(g, fresh, [], t, DT, true).grabs.size()
	check_eq(grabs, 0, "no grab in the first minute")
	check(str(w.state) != "hunt" and str(w.state) != "grab", "it never took notice: %s" % w.state)
	# The minute is over (the server stops passing `ashore`): it sees them now.
	var later := [{"id": 1, "pos": here}]
	for i in 200:
		t += DT
		grabs += Gloam.step(g, later, [], t, DT, true).grabs.size()
	check(grabs > 0, "the same walker grabs once the grace is over")


func test_a_hunt_is_lost_when_its_prey_comes_to_ashore() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.rise(g, here + Vector3(5, 0, 0), 100.0)
	Gloam.step(g, [{"id": 1, "pos": here}], [], 100.05, DT, true)
	check_eq(str(w.state), "hunt")
	Gloam.step(g, [{"id": 1, "pos": here, "ashore": here}], [], 100.1, DT, true)
	check(str(w.state) != "hunt", "lost them: %s" % w.state)
	check_eq(int(w.prey), -1)


func test_a_bound_walker_ignores_the_grace() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 100.0)
	var fresh := [{"id": 1, "pos": here, "ashore": here}]
	var t := 100.0
	var grabs := 0
	for i in 300:
		t += DT
		grabs += Gloam.step(g, fresh, [], t, DT, false).grabs.size()
	check(grabs > 0, "the /gloam test walker still comes for you (state %s)" % w.state)


func test_nothing_rises_near_a_landing() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var fresh := [{"id": 1, "pos": here, "ashore": here}]
	var t := 100.0
	for i in 40: # well past several night rise beats
		Gloam.rise_near_players(g, fresh, t, true)
		t += Gloam.RISE_EVERY_NIGHT
	for w in g.walkers:
		check(_flat(w.pos, here) >= Gloam.ASHORE_RADIUS, "nothing rises about the landing: %.1f m" % _flat(w.pos, here))
	check_eq(Gloam.count(g), 0, "nothing rose for the player in their first minute")
	# Someone else nearby, out of grace, still gets walkers, but never inside the landing's ring.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var both := fresh + [{"id": 2, "pos": here + Vector3(30, 0, 0)}]
	for i in 60:
		var spot := Gloam.rise_spot(both[1].pos, both, rng)
		if spot != Vector3.INF:
			check(_flat(spot, here) >= Gloam.ASHORE_RADIUS, "kept off the landing: %.1f m" % _flat(spot, here))


func test_server_starts_the_grace_on_washing_up_and_ends_it() -> void:
	var here := _field()
	var srv := _server(here)
	srv.came_ashore(1)
	check(srv.in_ashore_grace(1), "washed up: quiet")
	check(srv.gloam_players()[0].has("ashore"), "walkers are told")
	check(srv.gloam_command(1, "status").contains("Ashore"), "the dev status says so: %s" % srv.gloam_command(1, "status"))
	# Walking off the beach ends it, and walking back doesn't bring it back.
	srv.sessions[1].character.x = here.x + Gloam.ASHORE_RADIUS + 5.0
	check(not srv.gloam_players()[0].has("ashore"), "walked off")
	srv.sessions[1].character.x = here.x
	check(not srv.in_ashore_grace(1), "gone for good")
	# Time runs out.
	srv.came_ashore(1)
	srv.test_now += Gloam.ASHORE_GRACE + 0.1
	check(not srv.gloam_players()[0].has("ashore"), "a minute on")
	srv.free()


func test_striking_a_walker_ends_the_grace_and_noise_waits() -> void:
	var here := _field()
	var srv := _server(here)
	srv.came_ashore(1)
	# A gather's noise in the first minute draws nobody.
	var w := Gloam.rise(srv.gloam, here + Vector3(15, 0, 0), srv.test_now)
	var sw := {"yaw": PI / 2.0, "weapon": Weapons.FISTS, "kind": "light", "landed": true}
	srv._land_swing(1, sw, srv.test_now) # a swing at the air
	check_eq(str(w.state), "wander", "a swing at the air in your first minute draws nobody")
	check(srv.in_ashore_grace(1), "still quiet")
	# Now strike it: the grace is over and it comes for you.
	w.pos = here + Vector3(1.0, 0, 0)
	srv._land_swing(1, sw, srv.test_now)
	check_eq(int(w.struck), 1, "the blow landed")
	check(not srv.in_ashore_grace(1), "you picked the fight")
	check_eq(int(w.prey), 1)
	srv.free()


func test_login_and_knock_down_wash_you_up() -> void:
	var here := _field()
	var srv := _server(here)
	srv.knock_down(1)
	check(srv.in_ashore_grace(1), "coming to after a knock-down is a quiet first minute")
	srv.free()
