extends TestCase
## The brute (combat plan milestone 2): big, slow and hard to put down; a long, plain overhead
## slam (30) from further off that nothing breaks; a held guard is crushed by it (only
## Gloam.CRUSH_SHARE taken, the guard beaten down for CRUSH_LOCK), but a parry still throws it
## off and a dodge makes it slam the dirt; then a long recovery to punish. Deep in the night
## (from BRUTE_ROUND, one about a player at most) and among a grim ruin's night guards; in the
## open it crumbles at dawn. On the wire as kind 2 (no protocol bump: older clients draw a walker).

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
	check(Gloam.BRUTE_NIGHT_SPEED < Gloam.NIGHT_SPEED, "slower than a walker at night")
	check(Gloam.BRUTE_DAY_SPEED < Gloam.DAY_SPEED, "and by day")
	check(Gloam.BRUTE_NIGHT_SPEED < GameConfig.WALK_SPEED * 0.6, "you can always walk away from it")
	check(Gloam.BRUTE_NIGHT_SPEED > GameConfig.WALK_SPEED * Guard.SPEED, "but not turtle away behind a guard")
	check(Gloam.windup_seconds("brute") > Gloam.windup_seconds("walker"), "the longest, plainest tell")
	check(Gloam.blow_reach("brute") > Gloam.blow_reach("walker"), "it reaches further")
	check(Gloam.blow_start("brute") + float(Dodge.KINDS.heavy.distance) > Gloam.blow_reach("brute") + 1.0, "even a heavy hop back clears the slam")
	check(Gloam.blow_recover("brute") > Weapons.swing_seconds("wooden_club", "heavy"), "a missed slam leaves time for a club haymaker")
	check(Gloam.grab_damage("brute") >= Gloam.grab_damage("walker") * 2.0, "it hits twice as hard")
	check(Gloam.grab_damage("brute") < Vitals.MAX_HP * 0.5, "but never half your health in one")
	var club := Weapons.damage("wooden_club", "heavy")
	check_eq(ceili(Gloam.max_hp("brute") / club), 5, "about five club haymakers")
	for id in Weapons.WEAPONS:
		check(Gloam.poise("brute") > Weapons.damage(str(id), "heavy"), "no %s breaks its slam" % id)
	check(Gloam.steady("brute") and not Gloam.steady("walker") and not Gloam.steady("sprinter"), "only the brute is steady")
	check(Gloam.crushes("brute") and not Gloam.crushes("walker"), "only the brute crushes a guard")
	check(Gloam.CRUSH_SHARE < Vitals.BLOCK_SHARE, "a crushed guard takes less")
	check(Gloam.BRUTE_ROUND > Gloam.SPRINTER_ROUND, "after the sprinters")
	check_eq(Gloam.KIND_ORDER.find("brute"), 2, "kind 2 on the wire, after the old ones")


func test_slam_closes_slowly_and_lands() -> void:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "brute")
	check_near(float(w.hp), Gloam.max_hp("brute"), 0.001, "its own health")
	var players := [{"id": 1, "pos": here}]
	var t := 0.0
	var windup_at := -1.0
	var slams: Array = []
	while t < 8.0 and slams.is_empty():
		t += DT
		var r := Gloam.step(g, players, [], t, DT, true)
		if windup_at < 0.0 and str(w.state) == "grab":
			windup_at = t
			check(_flat(w.pos, here) <= Gloam.blow_start("brute") + 0.05, "starts from its own range")
		slams.append_array(r.grabs)
	check_eq(slams.size(), 1, "one slam")
	check_near(float(slams[0].damage), 30.0, 0.001, "for 30")
	check_near(t - windup_at, Gloam.windup_seconds("brute"), DT * 2.0, "after its long windup")
	check_near(float(w.until) - t, Gloam.blow_recover("brute"), DT * 2.0, "then a long recovery")


func test_nothing_breaks_or_rocks_it() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "brute")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 1.0
	var r := Gloam.strike(g, int(w.id), 1, here, 0.1, 34.0, true)
	check(not bool(r.broke_grab), "even a huge heavy doesn't break the slam")
	check_eq(str(w.state), "grab", "it keeps coming")
	w.state = "hunt"
	Gloam.strike(g, int(w.id), 1, here, 2.0, Weapons.damage("wooden_club", "heavy"), true)
	check_eq(str(w.state), "hunt", "a heavy outside the slam doesn't stagger it")
	w.state = "stumble"
	w.until = 5.0
	Gloam.strike(g, int(w.id), 1, here, 3.0, Weapons.damage("wooden_club", "heavy"), true)
	check_eq(str(w.state), "trip", "but caught off balance it goes over like any walker")
	var n := 0
	var b := Gloam.summon(g, 2, here, 0.0, 0.0, "brute")
	b.state = "hunt" # it has seen you (an unaware one would take an ambush first, Gloam.AMBUSH)
	while not bool(Gloam.strike(g, int(b.id), 2, here, 10.0 + n, Weapons.damage("wooden_club", "heavy"), true).get("down", false)):
		n += 1
		if n > 10:
			break
	check_eq(n + 1, 5, "five club haymakers put it down")


func test_dodge_makes_it_slam_the_dirt() -> void:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "brute")
	var me := here
	var t := 0.0
	var r := {}
	var dodged := false
	var missed := false
	while t < 8.0 and not missed:
		t += DT
		if str(w.state) == "grab" and not dodged and float(w.grab_at) - t < 0.3:
			var away := Vector2(me.x - w.pos.x, me.z - w.pos.z).normalized() * Dodge.DISTANCE
			me += Vector3(away.x, 0, away.y)
			dodged = true
		r = Gloam.step(g, [{"id": 1, "pos": me}], [], t, DT, true)
		check(r.grabs.is_empty(), "nothing lands")
		missed = int(w.id) in r.missed
	check(dodged and missed, "the slam came down on air")
	check_eq(str(w.state), "recover", "and it's left bent over its fists")


func test_slam_crushes_a_held_guard() -> void:
	var here := _field()
	var srv := _server(here)
	srv.gloam.clumsy = false
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now, "brute")
	w.pos = here + Vector3(0, 0, 1.6)
	var hp0 := float(srv.vitals_of(1).hp)
	srv.block_request(1, true)
	srv.test_now += 1.6 # an early guard: a block, not a parry
	var t0: float = srv.test_now
	while srv.test_now < t0 + 4.0 and int(w.grabs) == 0:
		srv.test_now += DT
		srv._tick()
	check_eq(int(w.grabs), 1, "it slammed")
	var lost := hp0 - float(srv.vitals_of(1).hp)
	var expect := Gloam.grab_damage("brute") * (1.0 - Gloam.CRUSH_SHARE)
	check_near(lost, expect, 0.01, "the crushed guard let most of it through")
	check(not Guard.is_up(srv.sessions[1].get("guard", {})), "and the guard is beaten down")
	var blocks := _sent(srv, "s2c_block")
	check(blocks.any(func(a): return str(a[3]) == "crush"), "the knock is a crush")
	check(blocks.any(func(a): return not bool(a[1])), "and everyone sees the arms come down")
	var again: Dictionary = srv.block_request(1, true)
	check(not bool(again.ok) and str(again.reason) == "busy", "the arms can't come straight back up")
	srv.test_now += Gloam.CRUSH_LOCK + 0.05
	check(bool(srv.block_request(1, true).ok), "but they can a moment later")
	srv.free()


func test_a_walker_grab_on_a_guard_is_unchanged() -> void:
	var here := _field()
	var srv := _server(here)
	srv.gloam.clumsy = false
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
	w.pos = here + Vector3(0, 0, 1.2)
	srv.block_request(1, true)
	srv.test_now += 1.0
	var t0: float = srv.test_now
	while srv.test_now < t0 + 3.0 and int(w.grabs) == 0:
		srv.test_now += DT
		srv._tick()
	check_eq(int(w.grabs), 1, "it grabbed")
	check(Guard.is_up(srv.sessions[1].get("guard", {})), "a walker's grab leaves the guard up")
	check(_sent(srv, "s2c_block").all(func(a): return str(a[3]) != "crush"), "no crush")
	srv.free()


func test_the_slam_can_be_parried() -> void:
	var here := _field()
	var srv := _server(here)
	srv.gloam.clumsy = false
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now, "brute")
	w.pos = here + Vector3(0, 0, 1.6)
	var hp0 := float(srv.vitals_of(1).hp)
	var t0: float = srv.test_now
	var raised := false
	while srv.test_now < t0 + 4.0 and str(w.state) != "stagger" and int(w.grabs) == 0:
		srv.test_now += DT
		if not raised and str(w.state) == "grab" and float(w.grab_at) - srv.test_now <= 0.12:
			srv.block_request(1, true)
			raised = true
		srv._tick()
	check(raised, "we saw the slam coming")
	check_eq(str(w.state), "stagger", "a late guard parries it and it reels")
	check_near(float(srv.vitals_of(1).hp), hp0, 0.001, "nothing got through")
	check(Guard.is_up(srv.sessions[1].get("guard", {})), "and the guard holds")
	srv.free()


## Rises across many waves at `round`: [walkers, brutes, most brutes about the player at once].
func _rises(round_n: int, seed_extra: int) -> Array:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	var g := Gloam.new_state(seed_extra)
	var wave := {"round": round_n, "wave": true, "left": 150.0}
	var t := 0.0
	var others := 0
	var brutes := 0
	var most := 0
	for i in 400:
		t += 1.0
		for id in Gloam.rise_near_players(g, players, t, true, wave):
			if str(Gloam.get_by_id(g, int(id)).kind) == "brute":
				brutes += 1
			else:
				others += 1
		most = maxi(most, Gloam.kind_near(g, field, "brute"))
		if i % 20 == 19:
			g.walkers.clear()
	return [others, brutes, most]


func test_only_deep_in_the_night() -> void:
	for n in range(1, Gloam.BRUTE_ROUND):
		check_eq(int(_rises(n, n)[1]), 0, "no brute in round %d" % n)
	var r := _rises(Gloam.BRUTE_ROUND, 11)
	check(int(r[1]) > 0, "brutes rise in round %d: %d" % [Gloam.BRUTE_ROUND, int(r[1])])
	check(int(r[0]) > int(r[1]) * 2, "still mostly the others: %d to %d" % [int(r[0]), int(r[1])])
	check(int(r[2]) <= Gloam.BRUTE_NEAR, "never more than %d about you" % Gloam.BRUTE_NEAR)


func test_gone_at_dawn_unless_it_guards() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var wild := Gloam.rise(g, here + Vector3(10, 0, 0), 0.0, -1, "brute")
	var guard := Gloam.rise(g, here + Vector3(-10, 0, 0), 0.0, -1, "brute")
	guard.ruin = 3
	guard.ruin_pos = guard.pos
	guard.wake = 60.0
	var players := [{"id": 1, "pos": here}]
	var r := Gloam.step(g, players, [], 0.1, DT, true)
	check(r.crumbled.is_empty(), "both stand at night")
	r = Gloam.step(g, players, [], 0.2, DT, false)
	check(int(wild.id) in r.crumbled, "the one in the open crumbles at dawn")
	check(not int(guard.id) in r.crumbled, "a ruin's brute stays with its ruin")


func test_grim_ruins_keep_one_at_night() -> void:
	var here := _field()
	var players := [{"id": 1, "pos": here}]
	var ruin := {"id": 9, "pos": here + Vector3(40, 0, 0), "radius": 12.0, "grade": Gloam.BRUTE_GRADE}
	var quiet := {"id": 10, "pos": here + Vector3(-40, 0, 0), "radius": 12.0, "grade": 1}
	var g := Gloam.new_state()
	Gloam.rise_at_ruins(g, players, 0.0, true, [ruin, quiet])
	var at_grim: Array = g.walkers.filter(func(w): return int(w.ruin) == 9)
	var at_quiet: Array = g.walkers.filter(func(w): return int(w.ruin) == 10)
	check(at_grim.size() > 1, "the grim ruin's guards rose")
	check_eq(at_grim.filter(func(w): return str(w.kind) == "brute").size(), 1, "one of them a brute")
	check(at_quiet.all(func(w): return str(w.kind) == "walker"), "a quiet ruin has none")
	var day := Gloam.new_state()
	Gloam.rise_at_ruins(day, players, 0.0, false, [ruin])
	check(day.walkers.all(func(w): return str(w.kind) == "walker"), "none by day")


func test_wire_and_client_view() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var b := Gloam.summon(g, 1, here, 0.0, 0.0, "brute")
	b.state = "grab"
	b.grab_at = 0.65
	var back := Gloam.from_wire(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0))
	check_eq(str(back[0].kind), "brute", "a brute says so")
	var v := ZombaiView.new()
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.0)
	check_eq(v.kind(int(b.id)), "brute", "the view knows it")
	check_near(v.windup(int(b.id), 1.0), 0.5, 0.01, "half way through its long slam")
	b.state = "hunt"
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.2)
	v.struck("heavy", [int(b.id)], [], 1.3)
	check(v.state(int(b.id)) != "stagger", "the client doesn't rock a brute back either")


func test_its_figure_poses() -> void:
	var up := ZombaiBody.slam(ZombaiBody.SLAM_RAISE, 1.0)
	var down := ZombaiBody.slam(1.0, 1.0)
	check(float(up["LeftUpperArm"].x) < -2.4, "arms high overhead at the top of the tell")
	check(float(down["LeftUpperArm"].x) > -1.0, "and driven down at the end")
	check(float(down["Spine"].x) > float(up["Spine"].x) + 0.4, "bent forward over the slam")
	var p := ZombaiFigures.pose_for("grab", 0.0, 0.0, 0.0, 0.5, INF, INF, INF, 1.0, "brute")
	check(p.has("LeftUpperArm"), "the figure poses the slam")
	check(ZombaiFigures.hear_range("brute") > ZombaiFigures.hear_range("walker"), "its groan carries further")
	check(ZombaiFigures.voice_pitch("brute") < 1.0, "and lower")


func test_dev_command_raises_and_rests_one() -> void:
	var here := _field()
	var srv := _server(here)
	var line: String = srv.gloam_command(1, "brute")
	check(line.begins_with("A brute rises"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "brute", "a brute rose")
	check(srv.gloam_command(1, "").begins_with("Brute %d:" % int(w.id)), "status names it")
	check_eq(srv.gloam_command(1, "rest"), "Brute %d crumbles." % int(w.id), "/gloam rest lays it to rest")
	check(Gloam.get_by_id(srv.gloam, int(w.id)).is_empty(), "gone")
	check_eq(srv.gloam_command(1, "rest"), "Your walker %d is down." % int(w.id), "a second rest raises nothing")
	srv.free()
