extends TestCase
## The crawler (the clumsy dead, owner 2026-12-07): a walker cut down to Gloam.CRAWL_HP that
## trips hard may never get up, and drags itself after you on its arms: slow, a low lunge for
## your ankles (10) that any heavy breaks, never trips again, and the others go over it.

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


func test_numbers_hold_together() -> void:
	check(Gloam.CRAWLER_SPEED < Gloam.DAY_SPEED, "slower than a walker by day")
	check(Gloam.CRAWLER_SPEED < GameConfig.WALK_SPEED * Movement.BACK_SPEED, "you can back away from it")
	check(Gloam.windup_seconds("crawler") < Gloam.windup_seconds("walker"), "a quicker lunge than a grab")
	check(Gloam.windup_seconds("crawler") > Guard.PARRY_WINDOW + 0.2, "still one you can see")
	check(Gloam.blow_reach("crawler") < Gloam.blow_reach("walker"), "it reaches less far")
	check(Gloam.grab_damage("crawler") < Gloam.grab_damage("walker"), "and hurts less")
	check_eq(Gloam.poise("crawler"), 0.0, "any heavy breaks its lunge")
	check_eq(Gloam.KIND_ORDER.find("crawler"), 3, "kind 3 on the wire")
	check(Gloam.CRAWL_HP < 1.0 and Gloam.CRAWL_CHANCE < 1.0, "only some hurt walkers")


## Trips a walker at `hp` many times (fresh each time): how many came up crawling.
func _crawls(hp: float, n: int) -> int:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var out := 0
	for i in n:
		var w := Gloam.rise(g, here, 0.0)
		w.hp = hp
		w.state = "hunt"
		check(Gloam.stumble(g, w, 1.0, true), "it went over")
		var t := 1.0
		while t < 1.0 + Gloam.TRIP_SECONDS + 0.2:
			t += DT
			Gloam.step(g, [], [], t, DT, true)
		if str(w.kind) == "crawler":
			out += 1
		g.walkers.clear()
	return out


func test_only_hurt_walkers_come_up_crawling() -> void:
	check_eq(_crawls(Gloam.max_hp("walker"), 30), 0, "a walker at full health always gets up")
	var hurt := _crawls(Gloam.max_hp("walker") * Gloam.CRAWL_HP, 60)
	check(hurt > 10 and hurt < 50, "about half the hurt ones stay down: %d of 60" % hurt)


func test_it_drags_itself_and_lunges() -> void:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var w := Gloam.summon(g, 1, here, 0.0, 0.0)
	w.hp = 10.0
	check(Gloam.cripple(g, int(w.id), 0.0), "/gloam crawl puts it over")
	var t := 0.0
	var me := [{"id": 1, "pos": here}]
	var crawl_at := -1.0
	var from := Vector3.ZERO
	var claws: Array = []
	var windup_at := -1.0
	while t < 20.0 and claws.is_empty():
		t += DT
		var r := Gloam.step(g, me, [], t, DT, false)
		if crawl_at < 0.0 and str(w.kind) == "crawler":
			crawl_at = t
			from = w.pos
			check_near(t, Gloam.TRIP_FALL + Gloam.TRIP_LIE, DT * 2.0, "it lies its beat and then crawls, no get-up")
			check_near(float(w.hp), 10.0, 0.001, "its health carries over")
		if windup_at < 0.0 and str(w.state) == "grab":
			windup_at = t
			var speed := (_flat(from, w.pos)) / (t - crawl_at)
			check(speed <= Gloam.CRAWLER_SPEED + 0.05, "it dragged itself in at %.2f m/s" % speed)
		claws.append_array(r.grabs)
	check_eq(claws.size(), 1, "it lunged for us")
	check_near(float(claws[0].damage), Gloam.grab_damage("crawler"), 0.001, "for 10")
	check_near(t - windup_at, Gloam.windup_seconds("crawler"), DT * 2.0, "after its short windup")
	check(not Gloam.stumble(g, w, t + 5.0, true), "a crawler never trips again")
	check(Gloam.is_down(w, t), "the others go over it like a body")


func test_any_heavy_breaks_the_lunge() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "crawler")
	w.state = "grab"
	w.grab_at = 0.6
	var r := Gloam.strike(g, int(w.id), 1, here, 0.1, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(bool(r.broke_grab), "a bare-handed haymaker breaks it")


func test_a_knock_over_can_cripple() -> void:
	var here := _field()
	var crawlers := 0
	for i in 40:
		var g := Gloam.new_state(i)
		g.clumsy = false
		var w := Gloam.rise(g, here, 0.0)
		w.state = "stumble"
		w.until = 5.0
		Gloam.strike(g, int(w.id), 1, here, 1.0, Weapons.damage("wooden_club", "light") * 2.0, true)
		check_eq(str(w.state), "trip", "a heavy on a stumbling walker puts it over")
		if bool(w.get("crawl", false)):
			crawlers += 1
	check(crawlers > 0 and crawlers < 40, "and sometimes it won't get up: %d of 40" % crawlers)


func test_bound_walkers_stay_exact() -> void:
	var here := _field()
	var g := Gloam.new_state()
	for i in 20:
		var w := Gloam.summon(g, 1, here, 0.0, 0.0)
		w.hp = 5.0
		Gloam.trip(g, int(w.id), 0.0)
		check(not bool(w.get("crawl", false)), "/gloam trip always gets up again")
		g.walkers.clear()


func test_wire_view_and_figure() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0)
	var v := ZombaiView.new()
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.0)
	check_eq(v.kind(int(w.id)), "walker", "a walker first")
	w.kind = "crawler"
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.2)
	check_eq(v.kind(int(w.id)), "crawler", "the view follows it into a crawler")
	var p := ZombaiFigures.pose_for("hunt", 0.25, 1.0, 0.0, 0.0, INF, INF, INF, 1.0, "crawler")
	check(float((p.root_pos as Vector3).y) < -0.6, "the crawler is drawn on the ground")
	var a := ZombaiBody.crawl(0.25, 1.0, 0.0, 1.0)
	var b := ZombaiBody.crawl(0.75, 1.0, 0.0, 1.0)
	check(absf(float(a["LeftUpperArm"].x) - float(b["LeftUpperArm"].x)) > 0.3, "arm over arm as it hauls")
	var lunge := ZombaiBody.ankle_grab(1.0, 1.0)
	check(lunge.has("LeftUpperArm"), "the lunge poses")


func test_dev_command() -> void:
	var here := _field()
	var srv := _server(here)
	srv.gloam_command(1, "")
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(srv.gloam_command(1, "crawl"), "Zombai %d goes down and won't get up." % int(w.id), "/gloam crawl")
	check(bool(w.get("crawl", false)), "it will crawl")
	srv.free()
