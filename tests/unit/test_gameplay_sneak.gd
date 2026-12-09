extends TestCase
## The sneak (Gloam.FRONT_HALF, Gloam.SIGHT_BEHIND): by day a walker that hasn't seen anyone
## looks ahead, so you can creep up behind it and swing first for the ambush (Gloam.AMBUSH).
## Ahead of it, its sight is as ever; at night, and for sprinters and hounds, it senses all
## round.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _p(id: int, pos: Vector3) -> Dictionary:
	return {"id": id, "pos": pos}


func _run(g: Dictionary, players: Array, seconds: float, night: bool) -> void:
	var t := 0.0
	while t < seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, night)


## A walker at _here() facing +z (yaw 0), lingering where it rose.
func _walker(g: Dictionary, kind: String = "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, -1, kind)
	w.yaw = 0.0
	w.until = 1000.0 # lingers: no new wander target during the test
	return w


func test_behind_is_more_than_front_half_off_its_facing() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	check(not Gloam.behind(w, _here() + Vector3(0, 0, 5)), "straight ahead")
	check(not Gloam.behind(w, _here() + Vector3(1, 0, 5)), "a little to the side")
	check(Gloam.behind(w, _here() + Vector3(5, 0, 0)), "square to its side is out of view")
	check(Gloam.behind(w, _here() + Vector3(0, 0, -5)), "straight behind")


func test_by_day_it_sees_ahead_but_not_behind() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	check(Gloam.sees(w, _here() + Vector3(0, 0, Gloam.SIGHT_DAY - 1.0), false), "ahead within its sight")
	check(not Gloam.sees(w, _here() + Vector3(0, 0, -3.0), false), "3 m behind: unseen")
	check(not Gloam.sees(w, _here() + Vector3(0, 0, -(Gloam.SIGHT_BEHIND + 0.2)), false), "just past SIGHT_BEHIND: unseen")
	check(Gloam.sees(w, _here() + Vector3(0, 0, -(Gloam.SIGHT_BEHIND - 0.2)), false), "breathing down its neck: seen")


func test_every_melee_weapon_reaches_past_sight_behind() -> void:
	for weapon in Weapons.WEAPONS:
		if Weapons.ranged(weapon):
			continue
		check(Weapons.reach(weapon, "heavy") > Gloam.SIGHT_BEHIND, "%s swings from out of its notice" % weapon)


func test_creep_up_behind_and_it_keeps_wandering() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	var me := _here() + Vector3(0, 0, -1.6)
	_run(g, [_p(1, me)], 1.0, false)
	check(Gloam.unaware(w), "1.6 m behind it by day: still unaware (%s)" % w.state)
	var r := Gloam.strike(g, int(w.id), 1, me, 1.0, Weapons.damage("wooden_club", "heavy"), false)
	check(bool(r.ambush) and bool(r.down), "the club from behind is an ambush and drops it")


func test_step_in_front_and_it_hunts() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	_run(g, [_p(1, _here() + Vector3(0, 0, 4.0))], 0.2, false)
	check_eq(str(w.state), "hunt", "4 m ahead by day: seen")


func test_at_night_it_senses_all_round() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	_run(g, [_p(1, _here() + Vector3(0, 0, -4.0))], 0.2, true)
	check_eq(str(w.state), "hunt", "4 m behind at night: seen")


func test_sprinters_and_hounds_sense_all_round() -> void:
	for kind in ["sprinter", "hound"]:
		var g := Gloam.new_state()
		var w := _walker(g, kind)
		check(Gloam.sees(w, _here() + Vector3(0, 0, -4.0), false), "%s: 4 m behind by day: seen" % kind)
	for kind in ["brute", "crawler"]:
		var g := Gloam.new_state()
		var w := _walker(g, kind)
		check(not Gloam.sees(w, _here() + Vector3(0, 0, -4.0), false), "%s: 4 m behind by day: unseen" % kind)


func test_a_bound_test_walker_still_sees_you_anywhere() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1)
	w.yaw = 0.0
	_run(g, [_p(1, _here() + Vector3(0, 0, -4.0))], 0.2, false)
	check_eq(str(w.state), "hunt", "bound to you: it always knows")


const ServerScript := preload("res://server/server.gd")


## A server with one player at _here() facing +z, its clock at world second `at`.
func _server(at: float) -> Node:
	var here := _here()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	srv.clock_offset = at - WorldClock.now_seconds(0.0)
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func test_gloam_behind_by_day_rises_with_its_back_to_you() -> void:
	var srv := _server(WorldClock.DAY_SECONDS * 0.25) # noon
	check(not WorldClock.is_night(srv.world_seconds()), "noon is day")
	var reply: String = srv.gloam_command(1, "behind")
	check(reply.begins_with("A Zombai rises %d m in front of you, its back to you" % roundi(Gloam.SUMMON_BEHIND)), reply)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(int(w.bound), -1, "not bound to you")
	check(Gloam.behind(w, _here()), "you are behind it")
	var g: Dictionary = srv.gloam
	_run(g, [_p(1, _here())], 1.0, false)
	check(Gloam.unaware(w), "a second later it still hasn't seen you (%s)" % w.state)
	check(Gloam.behind(w, _here()), "and still faces away")
	srv.free()


func test_gloam_behind_by_night_is_far() -> void:
	var srv := _server(WorldClock.DAY_SECONDS * 0.65) # deep in the night
	check(WorldClock.is_night(srv.world_seconds()), "night")
	var reply: String = srv.gloam_command(1, "behind")
	check(reply.begins_with("A Zombai rises %d m in front of you (" % roundi(Gloam.SUMMON_FAR)), reply)
	srv.free()
