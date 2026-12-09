extends TestCase
## The hound pack (combat plan milestone 2): from Gloam.HOUND_ROUND, in a wave, a rise may be a
## pack of three hounds. They run in faster than you run, circle you at HOUND_RING, and one at
## a time darts in for a quick bite (7); fragile, any heavy breaks a bite, gone at dawn.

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


func test_numbers_hold_together() -> void:
	check(Gloam.HOUND_SPEED > GameConfig.WALK_SPEED, "you can't outrun a pack")
	check(Gloam.HOUND_CIRCLE_SPEED < Gloam.HOUND_SPEED, "they circle slower than they dart")
	check(Gloam.HOUND_RING > Gloam.blow_reach("hound") + 2.0, "the ring is well out of reach")
	check(Gloam.windup_seconds("hound") > Guard.PARRY_WINDOW + 0.1, "a bite you can see and parry")
	check(Gloam.grab_damage("hound") < Gloam.grab_damage("walker"), "a bite hurts less than a grab")
	check(Weapons.damage("wooden_club", "heavy") >= Gloam.max_hp("hound"), "one club haymaker")
	check(Weapons.damage(Weapons.FISTS, "heavy") * 2.0 >= Gloam.max_hp("hound"), "two bare-handed")
	check_eq(Gloam.poise("hound"), 0.0, "any heavy breaks a bite")
	check_eq(Gloam.KIND_ORDER.find("hound"), 4, "kind 4 on the wire")
	check(Gloam.HOUND_ROUND >= 2, "never in a night's first round")


## A pack of three about `here` hunting player 1 standing still. Returns the pack.
func _pack(g: Dictionary, here: Vector3) -> Array:
	var spot := here + Vector3(14, 0, 0)
	var ids := Gloam.rise_pack(g, spot, 0.0, [], 1)
	var out: Array = []
	for id in ids:
		out.append(Gloam.get_by_id(g, int(id)))
	return out


func test_they_circle_and_bite_one_at_a_time() -> void:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var pack := _pack(g, here)
	check_eq(pack.size(), Gloam.HOUND_PACK, "three rise")
	check(pack.all(func(w): return int(w.pack) == int(pack[0].pack)), "one pack")
	var me := [{"id": 1, "pos": here}]
	var t := 0.0
	var bites := 0
	var most_at_once := 0
	var ringed := 0.0
	var on_ring := 0
	while t < 25.0:
		t += DT
		var r := Gloam.step(g, me, [], t, DT, true)
		bites += r.grabs.size()
		var at_once := 0
		for w in pack:
			if str(w.state) == "grab" or bool(w.get("darting", false)):
				at_once += 1
			if Gloam.circling(w):
				ringed += DT
				var d := _flat(w.pos, here)
				if d > Gloam.HOUND_RING - 1.0 and d < Gloam.HOUND_RING + 1.5:
					on_ring += 1
		most_at_once = maxi(most_at_once, at_once)
	check(bites >= 3, "they kept biting: %d in 25 s" % bites)
	check(bites <= 12, "but not all the time: %d in 25 s" % bites)
	check_eq(most_at_once, 1, "only one comes in at a time")
	check(ringed > 10.0, "they spent time circling: %.1f hound-seconds" % ringed)
	check(float(on_ring) * DT > ringed * 0.7, "out on the ring")


func test_a_heavy_breaks_the_bite() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "hound")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.3
	var r := Gloam.strike(g, int(w.id), 1, here, 0.1, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(bool(r.broke_grab), "a bare haymaker breaks the bite")
	check(bool(Gloam.strike(g, int(w.id), 1, here, 0.5, Weapons.damage(Weapons.FISTS, "heavy"), true).down), "the second puts it down")


func test_hounds_never_trip_and_go_at_dawn() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.rise(g, here, 0.0, -1, "hound")
	w.state = "hunt"
	check(not Gloam.stumble(g, w, 0.0, true), "sure-footed")
	var r := Gloam.step(g, [{"id": 1, "pos": here}], [], 0.1, DT, false)
	check(int(w.id) in r.crumbled, "gone at dawn")


func test_packs_rise_from_their_round() -> void:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	for n in range(1, Gloam.HOUND_ROUND):
		var g := Gloam.new_state(n)
		var t := 0.0
		for i in 300:
			t += 1.0
			Gloam.rise_near_players(g, players, t, true, {"round": n, "wave": true, "left": 150.0})
			check(Gloam.kind_near(g, field, "hound") == 0, "no hounds in round %d" % n)
			if i % 20 == 19:
				g.walkers.clear()
	var g2 := Gloam.new_state(5)
	var packs := 0
	var t2 := 0.0
	for i in 600:
		t2 += 1.0
		var before := Gloam.kind_near(g2, field, "hound")
		Gloam.rise_near_players(g2, players, t2, true, {"round": Gloam.HOUND_ROUND, "wave": true, "left": 150.0})
		var after := Gloam.kind_near(g2, field, "hound")
		if after > before:
			packs += 1
			check(after >= 2, "a pack, not a lone dog: %d" % after)
		check(after <= Gloam.HOUND_PACK, "never two packs about you")
		if i % 20 == 19:
			g2.walkers.clear()
	check(packs > 0, "packs rise in round %d: %d" % [Gloam.HOUND_ROUND, packs])


func test_figure() -> void:
	check(HoundBody.triangles() < 1000, "cheap: %d triangles" % HoundBody.triangles())
	var a := HoundBody.pose("hunt", 0.0, 6.0, 0.0)
	var b := HoundBody.pose("hunt", 0.25, 6.0, 0.0)
	check(absf(float(a.legs[0]) - float(b.legs[0])) > 0.3, "the legs gallop")
	var tell := HoundBody.pose("grab", 0.0, 0.0, 0.0, 0.6)
	var spring := HoundBody.pose("grab", 0.0, 0.0, 0.0, 1.0)
	check(float(tell.lift) < 0.0, "it crouches back for the spring")
	check(float(spring.head_reach) > 0.15, "and thrusts its head in to bite")
	var down := HoundBody.pose("down", 0.0, 0.0, 0.0, 0.0, INF, 1.0)
	check(float(down.roll) > 1.2, "put down, it lies on its side")
	var n := HoundBody.build()
	HoundBody.apply(n, spring)
	check(n.get_node("Body/Head") != null and n.get_node("Body/Leg3") != null, "its nodes")
	n.free()
	for c in [HoundBody.COAT, HoundBody.DARK, HoundBody.BONE]:
		check(c.s < 0.45, "muted colour (art bible)")


func test_dev_command() -> void:
	var here := _field()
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
	check(str(srv.gloam_command(1, "hound")).begins_with("A hound rises"), "/gloam hound")
	srv.free()
