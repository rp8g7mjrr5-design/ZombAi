extends TestCase
## A blow lands on the walker you swung at (SwingTrack, owner 2026-12-17: "combat in general
## sucks right now we need to make it more precise"): a swing that settled on a walker follows
## it through the windup, within a bound both sides check, and the server checks each walker
## where you were shown it a moment ago as well as where it is now.

const ServerScript := preload("res://server/server.gd")
const LATENCY := 0.05 ## one way, seconds
const SEND := 0.2 ## seconds between s2c_gloam sends (WILDLIFE_SEND_TICKS at 20 Hz)


func _t(id: Variant, pos: Vector3, r := 0.45) -> Dictionary:
	return {"id": id, "pos": pos, "radius": r}


func test_follow_turns_within_its_bound() -> void:
	check_near(SwingTrack.follow(0.0, 1.0, 10.0, 10.0, 10.5), 0.0, 0.0001, "nothing at the press")
	check_near(SwingTrack.follow(0.0, 1.0, 10.0, 10.1, 10.5), SwingTrack.TRACK_RATE * 0.1, 0.0001, "at most TRACK_RATE")
	check_near(SwingTrack.follow(0.0, 0.05, 10.0, 10.4, 10.5), 0.05, 0.0001, "all the way when it is near")
	check_near(SwingTrack.follow(0.0, -2.0, 10.0, 12.0, 13.0), -SwingTrack.TRACK_MAX, 0.0001, "never past TRACK_MAX")
	check_near(SwingTrack.follow(0.0, 1.0, 10.0, 11.0, 10.2), SwingTrack.TRACK_RATE * 0.2, 0.0001, "the blow has landed: no more turning")
	# across the seam: from just under PI to just over -PI is a short turn, not a full circle
	var y := SwingTrack.follow(PI - 0.05, -PI + 0.05, 10.0, 10.5, 11.0)
	check_near(angle_difference(y, -PI + 0.05), 0.0, 0.0001, "the short way round")
	check_near(SwingTrack.follow(0.3, INF, 10.0, 10.5, 11.0), 0.3, 0.0001, "a broken yaw changes nothing")


func test_only_melee_tracks() -> void:
	check(SwingTrack.tracks("wooden_spear") and SwingTrack.tracks(Weapons.FISTS), "melee follows")
	check(not SwingTrack.tracks("short_bow"), "a bow never does: aiming is its game")


func test_remember_keeps_only_the_last_moment() -> void:
	var seen := {}
	SwingTrack.remember(seen, [_t("w1", Vector3(0, 0, 1)), _t(4, Vector3(5, 0, 5))], 10.0)
	SwingTrack.remember(seen, [_t("w1", Vector3(0, 0, 2))], 10.2)
	check(not seen.has(4), "a grazer gone from the list is forgotten")
	check_eq((seen["w1"] as Array).size(), 2)
	SwingTrack.remember(seen, [_t("w1", Vector3(0, 0, 3))], 10.0 + SwingTrack.SEEN_SECONDS + 0.01)
	check_eq((seen["w1"] as Array).size(), 2, "older than SEEN_SECONDS goes")


func test_a_walker_shown_in_the_line_is_struck_and_one_never_in_it_is_not() -> void:
	# A spear thrust straight down +z. Walker A stepped out of the line in the last 0.2 s;
	# walker B was always 2 m to the side.
	var seen := {}
	SwingTrack.remember(seen, [_t("wA", Vector3(0.0, 0, 2.0)), _t("wB", Vector3(2.0, 0, 2.0))], 10.0)
	var now_targets := [_t("wA", Vector3(1.4, 0, 2.0)), _t("wB", Vector3(2.0, 0, 2.0))]
	check(Weapons.targets_hit(Vector3.ZERO, 0.0, "wooden_spear", "light", now_targets).is_empty(), "where they are now, the thrust misses both")
	var as_seen := SwingTrack.as_seen(Vector3.ZERO, 0.0, "wooden_spear", "light", now_targets, seen, 10.2)
	check_eq(Weapons.targets_hit(Vector3.ZERO, 0.0, "wooden_spear", "light", as_seen), ["wA"], "where you saw A, it is struck; B never was in the line")
	# Too long ago: not where you are shown it now.
	var late := SwingTrack.as_seen(Vector3.ZERO, 0.0, "wooden_spear", "light", now_targets, seen, 10.0 + SwingTrack.SEEN_SECONDS + 0.05)
	check(Weapons.targets_hit(Vector3.ZERO, 0.0, "wooden_spear", "light", late).is_empty(), "older than SEEN_SECONDS does not count")


func test_a_jump_is_not_a_path() -> void:
	# A walker that rose somewhere else (a reset) never walked through your thrust.
	var seen := {}
	SwingTrack.remember(seen, [_t("w1", Vector3(-6.0, 0, 2.0))], 10.0)
	var now_targets := [_t("w1", Vector3(6.0, 0, 2.0))]
	var as_seen := SwingTrack.as_seen(Vector3.ZERO, 0.0, "wooden_spear", "light", now_targets, seen, 10.1)
	check(Weapons.targets_hit(Vector3.ZERO, 0.0, "wooden_spear", "light", as_seen).is_empty(), "no line drawn across a jump")


## The whole case end to end, as the client draws it (ZombaiView): a night walker steps sideways
## across your spear 2 m out. You thrust at it where you see it. Before, the server checked the
## real walker a windup and a lag later and the thrust passed beside it; now the blow follows it
## and lands.
func test_a_sidestepping_night_walker_takes_the_thrust_you_aimed_at_it() -> void:
	for kind in Weapons.ATTACKS:
		var view := ZombaiView.new()
		var speed := Gloam.NIGHT_SPEED
		var p0 := Vector3(-0.6, 0.0, 2.0)
		var v := Vector3(speed, 0.0, 0.0)
		var walker := func(t: float) -> Vector3: return p0 + v * t
		var seen := {}
		var press := 1.0
		var windup := Weapons.hit_at("wooden_spear", kind)
		var lands := press + LATENCY + windup
		# Sends every SEND, arriving LATENCY later; the client draws what it has been told.
		var drawn_at := func(t: float) -> Vector3: return view.position(1, t)
		var send := 0.0
		var clock := 0.0
		var yaw0 := 0.0
		var yaw_c := 0.0
		var yaw_s := 0.0
		while clock <= lands + 0.001:
			while send <= clock - LATENCY + 0.0001:
				var at: Vector3 = walker.call(send)
				view.feed(PackedFloat32Array([1.0, at.x, at.z, 0.0, float(Gloam.STATES.find("chase")), 0.0, 0.0]), send + LATENCY)
				if send <= lands:
					SwingTrack.remember(seen, [_t("w1", at)], send)
				send += SEND
			if absf(clock - press) < 0.005:
				yaw0 = SwingTrack.yaw_to(Vector3.ZERO, drawn_at.call(clock), 0.0)
				yaw_c = yaw0
				yaw_s = yaw0
			elif clock > press and clock <= press + windup:
				# the client turns after the walker it sees; the server takes that yaw a latency later
				yaw_c = SwingTrack.follow(yaw0, SwingTrack.yaw_to(Vector3.ZERO, drawn_at.call(clock), yaw_c), press, clock, press + windup)
				if clock + LATENCY <= lands:
					yaw_s = SwingTrack.follow(yaw0, yaw_c, press + LATENCY, clock + LATENCY, lands)
			clock += 1.0 / 60.0
		var real := [_t("w1", walker.call(lands))]
		check(Weapons.targets_hit(Vector3.ZERO, yaw0, "wooden_spear", kind, real).is_empty(), "%s: before, the thrust passed beside it" % kind)
		var struck := Weapons.targets_hit(Vector3.ZERO, yaw_s, "wooden_spear", kind, SwingTrack.as_seen(Vector3.ZERO, yaw_s, "wooden_spear", kind, real, seen, lands))
		check_eq(struck, ["w1"], "%s: now it lands" % kind)


func _server(at: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = at.x
	ch.y = at.y
	ch.z = at.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func test_the_server_lets_a_blow_follow_only_so_far() -> void:
	var srv := _server(Vector3.ZERO)
	check(bool(srv.attack_request(1, "heavy", 0.0).ok), "a heavy swing")
	srv.test_now += 0.1
	srv._on_input(1, 1, Vector2.ZERO, 1.5)
	check_near(float(srv.sessions[1].swing.yaw), SwingTrack.TRACK_RATE * 0.1, 0.0001, "turned after it, at TRACK_RATE")
	check_near(float(srv.sessions[1].yaw), float(srv.sessions[1].swing.yaw), 0.0001, "the body faces the blow")
	srv.test_now += 1.0
	srv._on_input(1, 2, Vector2.ZERO, 1.5)
	check(float(srv.sessions[1].swing.yaw) <= SwingTrack.TRACK_MAX + 0.0001, "never past TRACK_MAX, however long you hold it")
	srv.free()


func test_the_server_strikes_a_walker_where_you_were_shown_it() -> void:
	var srv := _server(Vector3.ZERO)
	var w := Gloam.rise(srv.gloam, Vector3(0.0, 0.0, 1.2), 100.0, -1, "walker")
	w.pos = Vector3(0.0, 0.0, 1.2)
	srv.seen_targets.clear()
	SwingTrack.remember(srv.seen_targets, Gloam.targets(srv.gloam), srv.test_now)
	check(bool(srv.attack_request(1, "light", 0.0).ok), "a fist straight at it")
	# It stepped aside on the server before the blow landed (you still saw it in front of you).
	w.pos = Vector3(1.5, 0.0, 0.6)
	check(Weapons.targets_hit(Vector3.ZERO, 0.0, Weapons.FISTS, "light", Gloam.targets(srv.gloam)).is_empty(), "where it is now, the fist misses")
	var hp := float(w.hp)
	srv.test_now += Weapons.hit_at(Weapons.FISTS, "light") + 0.01
	srv._tick_swings(srv.test_now)
	check(float(w.hp) < hp, "struck where you saw it")
	srv.free()
