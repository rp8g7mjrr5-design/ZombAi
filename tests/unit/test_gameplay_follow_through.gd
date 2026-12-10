extends TestCase
## Followed through (Gloam.FOLLOW_UP): a second heavy blow on a walker still reeling from the
## first (within FOLLOW_UP) puts it over, down for the finish. Not a brute, a hound or a crawler;
## a heavy after the window only staggers again.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _walker(g: Dictionary, kind: String = "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, kind)
	w.state = "hunt"
	w.prey = 1
	return w


func _heavy(g: Dictionary, w: Dictionary, at: float) -> Dictionary:
	return Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.2), at, Weapons.damage(Weapons.FISTS, "heavy"), true)


func test_two_haymakers_in_rhythm_put_it_over() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	check(not bool(_heavy(g, w, 1.0).felled), "the first only staggers")
	check_eq(str(w.state), "stagger", "reeling")
	var r := _heavy(g, w, 1.0 + Weapons.swing_seconds(Weapons.FISTS, "heavy"))
	check(bool(r.felled), "the second, in rhythm, follows through")
	check_eq(str(w.state), "trip", "down it goes")
	check(Gloam.is_down(w, 1.0 + Weapons.swing_seconds(Weapons.FISTS, "heavy") + Gloam.TRIP_FALL), "on the ground for the finish")
	check_eq(int(g.get("follow_throughs", 0)), 1, "counted")


func test_bare_hands_drop_a_walker_in_three() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	var t := 1.0
	var gap := Weapons.swing_seconds(Weapons.FISTS, "heavy")
	_heavy(g, w, t)
	_heavy(g, w, t + gap)
	var r := _heavy(g, w, t + gap * 2.0 + Gloam.TRIP_FALL)
	check(bool(r.down), "the third lands on the ground, twice as hard: 9 + 9 + 18 >= 30")


func test_too_slow_only_staggers_again() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	_heavy(g, w, 1.0)
	w.state = "hunt" # it recovered
	var r := _heavy(g, w, 1.0 + Gloam.FOLLOW_UP + 0.1)
	check(not bool(r.felled), "out of rhythm")
	check_eq(str(w.state), "stagger", "it only reels again")


func test_not_a_brute_or_a_hound() -> void:
	var g := Gloam.new_state()
	var b := _walker(g, "brute")
	_heavy(g, b, 1.0)
	check(not bool(_heavy(g, b, 1.9).felled), "a brute keeps its feet")
	var h := _walker(g, "hound")
	_heavy(g, h, 1.0)
	h.hp = 100.0
	check(not bool(_heavy(g, h, 1.9).felled), "a hound is sure-footed")


func test_dev_command_rigs_a_reeling_walker() -> void:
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
	var line: String = srv.gloam_command(1, "reel")
	check(line.begins_with("A Zombai rises"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.state), "stagger", "reeling")
	var r := Gloam.strike(srv.gloam, int(w.id), 1, here, 100.5, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(bool(r.felled), "a haymaker now follows through")
	srv.free()


func _wire(id: int, kind: String, state: String) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), 0.0, Gloam.KIND_ORDER.find(kind)])


func test_the_client_shows_it_go_over_on_the_frame() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(3, "walker", "hunt"), 1.0)
	v.struck("heavy", [3], [], 1.05)
	check_eq(v.state(3), "stagger", "the first haymaker rocks it")
	var events := v.struck("heavy", [3], [], 1.8)
	check_eq(v.state(3), "trip", "the second puts it over at once")
	check(events.any(func(e): return str(e.event) == "trip"), "with its grunt")
	check(v.since_trip(3, 1.9) < 0.2, "from the frame the blow landed")
	check_eq(v.follow_throughs, 1, "counted")
	v.feed(_wire(3, "walker", "stagger"), 1.9)
	check_eq(v.state(3), "trip", "a late update from before the blow doesn't stand it back up")
	v.feed(_wire(3, "walker", "trip"), 2.0)
	check_eq(v.state(3), "trip", "the server agrees")
	check(v.since_trip(3, 2.0) < 0.3, "and the fall isn't restarted")


func test_the_client_waits_on_a_slow_one_a_brute_and_a_hound() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(4, "walker", "hunt"), 1.0)
	v.struck("heavy", [4], [], 1.05)
	v.struck("heavy", [4], [], 1.05 + Gloam.FOLLOW_UP + 0.3)
	check_eq(v.state(4), "stagger", "too slow: it only reels again")
	v.feed(_wire(5, "brute", "hunt"), 1.0)
	v.struck("heavy", [5], [], 1.05)
	v.struck("heavy", [5], [], 1.5)
	check(v.state(5) != "trip", "a brute stays up")
	v.feed(_wire(6, "hound", "hunt"), 1.0)
	v.struck("heavy", [6], [], 1.05)
	v.struck("heavy", [6], [], 1.5)
	check(v.state(6) != "trip", "a hound isn't put over")
	check_eq(v.follow_throughs, 0, "none counted")


func test_one_that_comes_into_view_reeling_can_be_put_over() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(7, "walker", "stagger"), 1.0)
	v.struck("heavy", [7], [], 1.4)
	check_eq(v.state(7), "trip", "the rig's walker, reeling as it rises")


func test_your_follow_through_catches_a_beat_longer() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(8, "walker", "hunt"), 1.0)
	check(not v.follows_through(8, 1.05), "the first haymaker is a plain one")
	v.struck("heavy", [8], [], 1.05)
	check(v.follows_through(8, 1.6), "the second, in rhythm, puts it over")
	check(not v.follows_through(8, 1.05 + Gloam.FOLLOW_UP + 0.2), "not once the moment's gone")
	check(not v.follows_through(99, 1.6), "not one we can't see")
	check(HitFeel.stop_seconds("over") > HitFeel.stop_seconds("heavy"), "the hit-stop holds longer")
	check(HitFeel.kick_amount("over") > HitFeel.kick_amount("heavy"), "the camera dips deeper")
	check(HitFeel.stop_seconds("over") <= 0.1, "but still a catch, not a freeze")


func test_every_weapon_can_follow_through_with_itself() -> void:
	# Two heavies swung straight back to back land one whole swing apart: the window must hold
	# the slowest, or the club and maul could never put one over.
	for id in [Weapons.FISTS] + Weapons.ORDER + Weapons.TOOLS:
		var gap := Weapons.swing_seconds(id, "heavy")
		check(gap + 0.2 <= Gloam.FOLLOW_UP, "%s's haymakers land %.2f s apart" % [id, gap])


func test_a_club_puts_one_over_in_two() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	w.hp = 200.0 # so the club doesn't put it down first
	var club := Weapons.damage("wooden_club", "heavy")
	Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1), 1.0, club, true)
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1), 1.0 + Weapons.swing_seconds("wooden_club", "heavy"), club, true)
	check(bool(r.felled), "the club's second haymaker puts it over")
