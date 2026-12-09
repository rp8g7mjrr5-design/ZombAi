extends TestCase
## Combat 5: the sprinter. Fast and fragile, only late at night (from Gloam.SPRINTER_ROUND, in a
## wave), alone or in pairs; a quick swipe (8) with a short windup that goes through the same
## guard and parry rule as the walker's grab; any haymaker breaks the swipe; gone at dawn. On
## the wire every walker carries its kind (protocol v21), so the client can tell them apart.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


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


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append(m[2])
	return out


func test_numbers_hold_together() -> void:
	# The walker's numbers are the old constants, untouched.
	check_eq(Gloam.windup_seconds("walker"), Gloam.GRAB_WINDUP, "walker windup")
	check_eq(Gloam.blow_start("walker"), Gloam.GRAB_START, "walker start")
	check_eq(Gloam.blow_reach("walker"), Gloam.GRAB_REACH, "walker reach")
	check_eq(Gloam.blow_recover("walker"), Gloam.GRAB_RECOVER, "walker recover")
	check_eq(Gloam.poise("walker"), Gloam.BREAK_POISE, "walker poise")
	check_eq(Gloam.grab_damage("sprinter"), 8.0, "the swipe is 8 (combat plan)")
	check(Gloam.SPRINTER_SPEED > Gloam.NIGHT_SPEED, "faster than a walker at night")
	check(Gloam.SPRINTER_SPEED > GameConfig.WALK_SPEED * Movement.BACK_SPEED, "you can't back away from it")
	check(Gloam.SPRINTER_SPEED > GameConfig.WALK_SPEED * Guard.SPEED, "nor walk away behind a guard")
	check(Gloam.SPRINTER_SPEED < GameConfig.WALK_SPEED, "but a run forward still gets away")
	check(Gloam.windup_seconds("sprinter") < Gloam.windup_seconds("walker"), "a quicker tell than the grab")
	check(Gloam.windup_seconds("sprinter") > Guard.PARRY_WINDOW + 0.1, "still long enough to see and parry")
	check(Gloam.max_hp("sprinter") < Gloam.max_hp("walker") * 0.5, "fragile")
	check(Weapons.damage("wooden_club", "heavy") >= Gloam.max_hp("sprinter"), "one club haymaker puts it down")
	check(Weapons.damage(Weapons.FISTS, "heavy") * 2.0 >= Gloam.max_hp("sprinter"), "two bare-handed haymakers")
	check(Weapons.data(Weapons.FISTS).reach + Gloam.radius("sprinter") >= Gloam.blow_start("sprinter"), "bare hands reach one that stops to swipe")
	check(Gloam.SPRINTER_SIGHT > Gloam.SIGHT_NIGHT, "it notices you from further off")
	check(Gloam.SPRINTER_ROUND >= 2, "never in a night's first round")


func test_it_closes_fast_and_swipes() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	check_eq(str(w.kind), "sprinter", "summoned as a sprinter")
	check_near(float(w.hp), Gloam.max_hp("sprinter"), 0.001, "with its own health")
	var start := _flat(w.pos, here)
	var t := 0.0
	var players := [{"id": 1, "pos": here}]
	var windup_at := -1.0
	var swipes: Array = []
	while t < 4.0 and swipes.is_empty():
		t += DT
		var r := Gloam.step(g, players, [], t, DT, true)
		if windup_at < 0.0 and str(w.state) == "grab":
			windup_at = t
		swipes.append_array(r.grabs)
	check(windup_at > 0.0, "it raised its swipe")
	var closing := (start - Gloam.blow_start("sprinter")) / windup_at
	check(closing > Gloam.NIGHT_SPEED, "it closed at %.1f m/s, faster than a walker" % closing)
	check_eq(swipes.size(), 1, "one swipe")
	check_near(float(swipes[0].damage), 8.0, 0.001, "for 8")
	check_near(t - windup_at, Gloam.windup_seconds("sprinter"), DT * 2.0, "after its short windup")
	check_eq(str(w.state), "recover", "and it recovers")
	check_near(float(w.until) - t, Gloam.blow_recover("sprinter"), DT * 2.0, "briefly")


func test_any_haymaker_breaks_the_swipe() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.4
	var r := Gloam.strike(g, int(w.id), 1, here, 0.1, Weapons.damage(Weapons.FISTS, "light") * 0.5, true)
	check(bool(r.broke_grab), "a weak heavy blow still breaks a sprinter's swipe (poise 0)")
	var walker := Gloam.summon(g, 1, here, 0.0, 0.0)
	walker.state = "grab"
	walker.prey = 1
	walker.grab_at = 0.8
	r = Gloam.strike(g, int(walker.id), 1, here, 0.1, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(not bool(r.broke_grab), "but a walker still shrugs off bare hands")


func test_two_bare_haymakers_put_it_down() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	w.state = "hunt" # it has seen you (an unaware one takes an ambush first, Gloam.AMBUSH)
	var heavy := Weapons.damage(Weapons.FISTS, "heavy")
	check(not bool(Gloam.strike(g, int(w.id), 1, here, 1.0, heavy, true).down), "one isn't enough")
	check(bool(Gloam.strike(g, int(w.id), 1, here, 2.0, heavy, true).down), "two is")
	var c := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	check(bool(Gloam.strike(g, int(c.id), 1, here, 1.0, Weapons.damage("wooden_club", "heavy"), true).down), "one club haymaker")


func test_gone_at_dawn() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var wild := Gloam.rise(g, here + Vector3(10, 0, 0), 0.0, -1, "sprinter")
	var walker := Gloam.rise(g, here + Vector3(-10, 0, 0), 0.0)
	var bound := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	var players := [{"id": 1, "pos": here}]
	var r := Gloam.step(g, players, [], 0.1, DT, true)
	check(not int(wild.id) in r.crumbled, "a sprinter stands at night")
	r = Gloam.step(g, players, [], 0.2, DT, false)
	check(int(wild.id) in r.crumbled, "and crumbles at dawn")
	check(not int(walker.id) in r.crumbled, "a walker stays")
	check(not int(bound.id) in r.crumbled, "a bound test sprinter stays")


## Rises across many waves at `round`: [walkers, sprinters, pairs (two sprinters within
## SPRINTER_PAIR_GAP + 0.5 m), most sprinters about the player at once].
func _rises(round_n: int, seed_extra: int) -> Array:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	var g := Gloam.new_state(seed_extra)
	var wave := {"round": round_n, "wave": true, "left": 150.0}
	var t := 0.0
	var walkers := 0
	var sprinters := 0
	var pairs := 0
	var most := 0
	for i in 400:
		t += 1.0
		var risen := Gloam.rise_near_players(g, players, t, true, wave)
		var fresh: Array = []
		for id in risen:
			var w := Gloam.get_by_id(g, int(id))
			if str(w.kind) == "sprinter":
				sprinters += 1
				fresh.append(w)
			else:
				walkers += 1
		if fresh.size() == 2 and _flat(fresh[0].pos, fresh[1].pos) <= Gloam.SPRINTER_PAIR_GAP + 0.5:
			pairs += 1
		most = maxi(most, Gloam.sprinters_near(g, field))
		check(Gloam.count_near(g, field) <= Gloam.cap_near(players[0], players, true) + Gloam.round_bonus(round_n),
			"never over the round's cap")
		# Clear the field now and then so rising goes on (as players would put them down).
		if i % 20 == 19:
			g.walkers.clear()
	return [walkers, sprinters, pairs, most]


func test_only_late_in_the_night() -> void:
	for n in range(1, Gloam.SPRINTER_ROUND):
		var r := _rises(n, n)
		check_eq(int(r[1]), 0, "no sprinter in round %d" % n)
		check(int(r[0]) > 0, "walkers rise in round %d" % n)
	var plain := Gloam.new_state()
	var field := _field()
	var t := 0.0
	for i in 200:
		t += 1.0
		Gloam.rise_near_players(plain, [{"id": 1, "pos": field}], t, true, {})
		if i % 20 == 19:
			plain.walkers.clear()
	check(plain.walkers.all(func(w): return str(w.kind) == "walker"), "none on a night without rounds (tests, /gloam worlds)")


func test_late_waves_bring_them_alone_or_in_pairs() -> void:
	var r := _rises(Gloam.SPRINTER_ROUND, 7)
	check(int(r[1]) > 0, "sprinters rise in round %d: %d" % [Gloam.SPRINTER_ROUND, int(r[1])])
	check(int(r[0]) > int(r[1]), "walkers are still most of it: %d walkers, %d sprinters" % [int(r[0]), int(r[1])])
	check(int(r[2]) > 0, "some come in pairs")
	check(int(r[3]) <= Gloam.SPRINTER_NEAR, "never more than %d about you: %d" % [Gloam.SPRINTER_NEAR, int(r[3])])


func test_the_kind_is_on_the_wire() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0)
	var s := Gloam.summon(g, 1, here + Vector3(3, 0, 0), 0.0, 0.0, "sprinter")
	s.state = "grab"
	s.grab_at = 0.3
	var wire := Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.1)
	check_eq(wire.size(), 2 * Gloam.WIRE_STRIDE, "two in view")
	var back := Gloam.from_wire(wire)
	check_eq(str(back[0].kind), "walker", "a walker says so")
	check_eq(str(back[1].kind), "sprinter", "a sprinter says so")
	check_eq(int(back[1].id), int(s.id), "in id order")
	check_near(float(back[1].windup_left), 0.2, 0.001, "its swipe's windup")
	var odd := PackedFloat32Array([1, 0, 0, 0, 0, 0, 99])
	check_eq(str(Gloam.from_wire(odd)[0].kind), "walker", "an unknown kind reads as a walker")
	check_eq(int(w.id), int(back[0].id), "the walker first")
	check(GameConfig.PROTOCOL_VERSION >= 21, "the kind came with protocol v21")


func test_client_view_times_the_swipe() -> void:
	var v := ZombaiView.new()
	var left := Gloam.windup_seconds("sprinter") * 0.5
	var wire := PackedFloat32Array([4, 0, 0, 0, Gloam.STATES.find("grab"), left, Gloam.KIND_ORDER.find("sprinter")])
	v.feed(wire, 1.0)
	check_eq(v.kind(4), "sprinter", "the view knows it's a sprinter")
	check_near(v.windup(4, 1.0), 0.5, 0.01, "half way through its short swipe")
	check_near(v.windup(4, 1.0 + left), 1.0, 0.01, "closing when the server's does")
	check_eq(v.kind(99), "walker", "an unknown id reads as a walker")


func test_the_swipe_goes_through_the_guard() -> void:
	var here := _field()
	var srv := _server(here)
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now, "sprinter")
	w.pos = here + Vector3(0, 0, 1.2)
	var hp0 := float(srv.vitals_of(1).hp)
	srv.block_request(1, true)
	srv.test_now += 1.0 # an early guard: a block, not a parry
	var t0: float = srv.test_now
	while srv.test_now < t0 + 3.0 and int(w.grabs) == 0:
		srv.test_now += DT
		srv._tick()
	check_eq(int(w.grabs), 1, "it swiped")
	var lost := hp0 - float(srv.vitals_of(1).hp)
	check(lost < 8.0 and lost > 0.0, "the guard took most of it: lost %.2f" % lost)
	srv.free()


func test_the_swipe_can_be_parried() -> void:
	var here := _field()
	var srv := _server(here)
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now, "sprinter")
	w.pos = here + Vector3(0, 0, 1.2)
	var hp0 := float(srv.vitals_of(1).hp)
	var t0: float = srv.test_now
	var raised := false
	while srv.test_now < t0 + 3.0 and not str(w.state) in ["stagger", "trip"] and int(w.grabs) == 0:
		srv.test_now += DT
		if not raised and str(w.state) == "grab" and float(w.grab_at) - srv.test_now <= 0.12:
			srv.block_request(1, true)
			raised = true
			srv.test_outbox.clear()
		srv._tick()
	check(raised, "we saw the swipe coming")
	check_eq(str(w.state), "trip", "a late guard parries the swipe and throws it off its feet (tumbled)")
	check_near(float(srv.vitals_of(1).hp), hp0, 0.001, "nothing got through")
	var blocks := _sent(srv, "s2c_block")
	check(blocks.any(func(a): return str(a[3]) == "parry" and absf(float(a[2]) - 8.0) < 0.01), "the crack names the whole swipe")
	srv.free()


func test_dev_command_raises_one() -> void:
	var here := _field()
	var srv := _server(here)
	var line: String = srv.gloam_command(1, "sprinter")
	check(line.begins_with("A sprinter rises"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "sprinter", "a sprinter rose")
	check(srv.gloam_command(1, "").begins_with("Sprinter %d:" % int(w.id)), "status names it")
	var srv2 := _server(here)
	check(srv2.gloam_command(1, "").begins_with("A Zombai rises"), "plain /gloam is still a walker")
	srv.free()
	srv2.free()
