extends TestCase
## Basics 2: the dodge (protocol v16). c2s_dodge(yaw) is a short dash through
## Vitals.spend("dodge") that cancels your swing in its windup and any gather; no invincibility,
## it just takes you out of a walker's reach while its arms are up, so the grab closes on air.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A spot on dry ground well outside the meadow (like test_gameplay_ashore_grace's).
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


func _run(srv: Node, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		srv.test_now += DT
		srv._tick()


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append(m[2])
	return out


func test_the_dash_covers_its_distance_in_any_ticks() -> void:
	check(Dodge.DISTANCE > Gloam.GRAB_REACH - Gloam.GRAB_START + 0.5, "far enough to leave a raised grab's reach")
	check(Dodge.DASH_SECONDS <= 0.6, "a burst, not a stroll")
	for step in [0.05, 0.033, 0.11]:
		var d := Dodge.start(0.0, 10.0)
		var p := Vector3(5, 0, 5)
		var t := 10.0
		while t < 11.0:
			t += step
			p = Dodge.advance(d, p, t)
		check_near(p.z - 5.0, Dodge.DISTANCE, 0.01, "along +z (yaw 0), ticks of %.3f s" % step)
		check_near(p.x, 5.0, 0.01)
		check_eq(Dodge.advance(d, p, t + 1.0), p, "over: it moves nothing more")


func test_a_press_just_before_the_last_dodge_is_over_is_held() -> void:
	# owner, 2026-12-17: the roll "still needs polish"; an early press used to be dropped.
	var d := Dodge.start(PI, 10.0, "medium")
	var over := 10.0 + Dodge.DASH_SECONDS + Dodge.RECOVER_SECONDS
	check(not Dodge.buffers(d, 10.1), "mashing mid-dash holds nothing")
	check(Dodge.buffers(d, over - Dodge.BUFFER + 0.01), "a press just before the end is held")
	check(not Dodge.buffers(d, over + 0.01), "nothing to hold once it is over")
	check(not Dodge.buffers({}, 10.0), "nothing to hold with no dodge")
	check_near(Dodge.busy_left(d, over - 0.1), 0.1, 0.0001, "busy_left counts down")
	check(not Dodge.buffer_ready(d, over), "a held press waits past the end ...")
	check(Dodge.buffer_ready(d, over + Dodge.BUFFER_MARGIN + 0.001), "... by a tick, then goes")
	check(not Dodge.is_busy(d, over + Dodge.BUFFER_MARGIN), "and the server would take it then")
	check(Dodge.buffer_ready({}, 10.0), "no dodge: ready at once")


func test_a_roll_carries_the_run_its_way() -> void:
	# owner, 2026-12-17: "as close to ARC Raiders as possible": out of a run a roll goes further.
	check_near(Dodge.carry(Vector2(0, 1), 0.0), 1.0, 0.0001, "running ahead, rolling ahead: all of it")
	check_near(Dodge.carry(Vector2(0, 1), PI * 0.5), 0.0, 0.0001, "rolling across the run: none")
	check_near(Dodge.carry(Vector2(0, 1), PI), 0.0, 0.0001, "rolling back against it: none, never less")
	check_near(Dodge.carry(Vector2(0, 0.5), 0.0), 0.5, 0.0001, "a walk carries half")
	check_near(Dodge.carry(Vector2(0, 3), 0.0), 1.0, 0.0001, "a too-long move is capped")
	check(Dodge.carry(Vector2(NAN, 1), 0.0) == 0.0, "not a number carries nothing")
	for kind in Dodge.KINDS:
		var standing := Dodge.start(0.0, 0.0, kind)
		var running := Dodge.start(0.0, 0.0, kind, 1.0)
		check_near(Dodge.distance_of(standing), float(Dodge.KINDS[kind].distance), 0.0001, "%s: standing is unchanged" % kind)
		check_near(Dodge.distance_of(running), float(Dodge.KINDS[kind].distance) * (1.0 + Dodge.RUN_CARRY), 0.0001, "%s: running goes further" % kind)
		check_near(Dodge.dash_of(running), Dodge.dash_of(standing), 0.0001, "%s: in the same time (watchers still read its kind)" % kind)
	check_near(Dodge.distance_of(Dodge.start(0.0, 0.0, "medium", 7.0)), Dodge.DISTANCE * (1.0 + Dodge.RUN_CARRY), 0.0001, "carry is capped at 1")


func test_the_server_rolls_further_out_of_a_run() -> void:
	var srv := _server(_field())
	srv.sessions[1].character.inventory = {"stone": 40} # a medium load
	srv.sessions[1].move = Vector2(1, 0) # running along +x
	var r: Dictionary = srv.dodge_request(1, PI / 2.0) # and rolling that way
	check(bool(r.ok), "dodged: %s" % r)
	check_near(Dodge.distance_of(srv.sessions[1].dodge), Dodge.DISTANCE * (1.0 + Dodge.RUN_CARRY), 0.001, "it carries the run")
	srv.sessions[1].dodge = {}
	srv.test_now += 5.0
	srv.sessions[1].move = Vector2(0, 1) # running along +z, rolling across it along +x
	r = srv.dodge_request(1, PI / 2.0)
	check(bool(r.ok), "dodged again: %s" % r)
	check_near(Dodge.distance_of(srv.sessions[1].dodge), Dodge.DISTANCE, 0.001, "across the run it carries none")
	srv.free()


func test_heading_follows_the_keys_else_steps_back() -> void:
	check_near(Dodge.heading(Vector2(1, 0), 0.0), PI / 2.0, 0.001, "held right: dash right")
	check_near(absf(Dodge.heading(Vector2.ZERO, 0.0)), PI, 0.001, "nothing held: straight back")
	check_near(Dodge.heading(Vector2.ZERO, PI / 2.0), -PI / 2.0, 0.001)
	check_near(Dodge.heading(Vector2(NAN, 0), 0.3), wrapf(0.3 + PI, -PI, PI), 0.001, "junk keys: back")


func test_check_reasons() -> void:
	var v := Vitals.full()
	check_eq(Dodge.check({}, v, 0.0, 10.0), "")
	check_eq(Dodge.check({}, v, NAN, 10.0), "unknown")
	var d := Dodge.start(0.0, 10.0)
	check_eq(Dodge.check(d, v, 0.0, 10.1), "busy", "mid-dash")
	check_eq(Dodge.check(d, v, 0.0, 10.0 + Dodge.DASH_SECONDS + 0.05), "busy", "recovering")
	check_eq(Dodge.check(d, v, 0.0, 10.0 + Dodge.DASH_SECONDS + Dodge.RECOVER_SECONDS + 0.01), "")
	v.stamina = 0.0
	v.winded_until = 11.0
	check_eq(Dodge.check({}, v, 0.0, 10.5), "winded")
	v.stamina = 3.0
	check_eq(Dodge.check({}, v, 0.0, 12.0), "", "any stamina left buys a last-gasp dodge")


func test_a_dodge_moves_you_spends_stamina_and_tells_everyone() -> void:
	var here := _field()
	var srv := _server(here)
	srv.sessions[1].character.inventory = {"stone": 40} # 32 kg: a medium load, the dash
	var r: Dictionary = srv.dodge_request(1, PI / 2.0) # dash along +x
	check(bool(r.ok), "dodged: %s" % r)
	check_near(float(srv.vitals_of(1).stamina), Vitals.MAX_STAMINA - Vitals.COSTS.dodge, 0.01, "paid in stamina")
	var told := _sent(srv, "s2c_dodge")
	check_eq(told.size(), 1)
	check_eq(int(told[0][0]), 1)
	check_near(float(told[0][2]), Dodge.DASH_SECONDS, 0.001)
	check_eq(str(told[0][3]), "")
	_run(srv, 0.6)
	var p := CharacterData.position(srv.sessions[1].character)
	check_near(p.x - here.x, Dodge.DISTANCE, 0.05, "dashed its distance")
	check_near(p.z, here.z, 0.05)
	check_near(p.y, Terrain.height(p.x, p.z), 0.01, "on the ground")
	# Straight away again: refused as busy, and only the dodger hears why.
	srv.test_outbox.clear()
	srv.sessions[1].dodge = Dodge.start(0.0, srv.test_now)
	var again: Dictionary = srv.dodge_request(1, 0.0)
	check_eq(str(again.reason), "busy")
	told = _sent(srv, "s2c_dodge")
	check_eq(told.size(), 1)
	check_near(float(told[0][2]), 0.0, 0.001, "a refusal dashes nowhere")
	check_eq(str(told[0][3]), "busy")
	srv.free()


func test_a_dodge_cuts_your_swing_in_its_windup() -> void:
	var here := _field()
	var srv := _server(here)
	check(bool(srv.attack_request(1, "heavy", 0.0).ok), "swinging")
	srv.test_now += 0.05
	check(bool(srv.dodge_request(1, PI).ok), "dodge out of the windup")
	check(srv.sessions[1].swing.is_empty(), "the swing is gone, its blow never lands")
	_run(srv, 1.5)
	check_eq(_sent(srv, "s2c_swing_hits").size(), 0, "nothing landed")
	srv.free()


func test_dodging_a_raised_grab_makes_it_close_on_air() -> void:
	for dodge in [false, true]:
		var here := _field()
		var srv := _server(here)
		var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
		w.pos = here + Vector3(0, 0, 1.2) # in reach, in front of us (yaw 0 faces +z)
		var hp_before := float(srv.vitals_of(1).hp)
		var dodged := false
		var t0: float = srv.test_now
		while srv.test_now < t0 + 3.0:
			srv.test_now += DT
			srv._tick()
			if dodge and not dodged and Gloam.windup_left(w, srv.test_now) > 0.0:
				dodged = bool(srv.dodge_request(1, Dodge.heading(Vector2.ZERO, 0.0)).ok)
				check(dodged, "dodge went")
			if int(w.grabs) > 0 or str(w.state) == "recover":
				break
		var hp := float(srv.vitals_of(1).hp)
		if dodge:
			check(dodged, "saw the arms come up and dodged")
			check_eq(hp, hp_before, "the grab closed on air")
			check_eq(int(w.grabs), 0)
		else:
			check(hp < hp_before, "standing still, the grab lands")
		srv.free()


func test_a_dodge_stops_a_gather() -> void:
	var here := _field()
	var srv := _server(here)
	srv.sessions[1].channel = GatherChannel.start(7, here, srv.test_now, 3.0)
	check(bool(srv.dodge_request(1, 0.0).ok), "dodged")
	check(not GatherChannel.is_active(srv.sessions[1].channel), "hands off the node")
	srv.free()


## Weight-based dodging (owner, 2026-12-07): the pack's weight picks the dodge.
func test_your_load_picks_the_dodge() -> void:
	check_eq(Burden.class_of({}), "light", "empty hands roll")
	check_eq(Burden.class_of({"wooden_axe": 1, "wooden_spear": 1, "stone": 5}), "light", "a starter kit still rolls")
	check_eq(Burden.class_of({"stone": 40}), "medium")
	check_eq(Burden.class_of({"stone": 40, "pine_wood": 40}), "heavy", "a haul of stone and logs hops")
	check_eq(Burden.class_of({"workbench": 1, "stone_maul": 1, "stone": 40}), "heavy")
	check_near(Burden.kg({"stone": 10, "ash_wood": 0, "bandage": -3}), 8.0, 0.001, "none and junk counts weigh nothing")
	check_near(Burden.kg({"mystery": 2}), 2.0 * Burden.DEFAULT_KG, 0.001, "an unknown item has a weight")
	check_eq(Burden.class_of_kg(NAN), "light")
	for item in Inventory.ITEMS:
		check(Burden.KG.has(item), "%s has a weight" % item)
	var here := _field()
	for load in [[{}, "light"], [{"stone": 40}, "medium"], [{"stone": 80}, "heavy"]]:
		var srv := _server(here)
		srv.sessions[1].character.inventory = load[0]
		var kind: String = load[1]
		check(bool(srv.dodge_request(1, PI / 2.0).ok), "%s dodged" % kind)
		check_eq(str(srv.sessions[1].dodge.kind), kind)
		check_near(float(srv.vitals_of(1).stamina), Vitals.MAX_STAMINA - Dodge.cost(kind), 0.01, "%s paid its own cost" % kind)
		var told := _sent(srv, "s2c_dodge")
		check_eq(Dodge.kind_of_seconds(float(told[0][2])), kind, "a watcher reads %s from the dash's seconds" % kind)
		_run(srv, 0.8)
		var p := CharacterData.position(srv.sessions[1].character)
		check_near(p.x - here.x, float(Dodge.KINDS[kind].distance), 0.05, "%s went its distance" % kind)
		srv.free()


func test_lighter_is_further_cheaper_and_quicker_to_recover() -> void:
	var l: Dictionary = Dodge.KINDS.light
	var m: Dictionary = Dodge.KINDS.medium
	var h: Dictionary = Dodge.KINDS.heavy
	check(float(l.distance) > float(m.distance) and float(m.distance) > float(h.distance), "distance falls with weight")
	check(Dodge.cost("light") < Dodge.cost("medium") and Dodge.cost("medium") < Dodge.cost("heavy"), "cost rises with weight")
	check(float(l.recover) < float(m.recover) and float(m.recover) < float(h.recover), "recovery grows with weight")
	var seen := {}
	for k in Dodge.KINDS:
		var d: Dictionary = Dodge.KINDS[k]
		# Every kind leaves a raised grab: from where its windup starts to past its reach.
		check(float(d.distance) > Gloam.GRAB_REACH - Gloam.GRAB_START + 0.5, "%s clears a raised grab" % k)
		check(2.0 * float(d.distance) / float(d.dash) > GameConfig.WALK_SPEED, "%s's push is still a burst" % k)
		check(not seen.has(float(d.dash)), "%s's dash seconds are its own" % k)
		seen[float(d.dash)] = true
		check_eq(Dodge.kind_of_seconds(float(d.dash)), k)
	check_eq(Dodge.kind_of_seconds(0.0), "medium", "a refusal reads as nothing in particular")
	var old := {"yaw": 0.0, "started": 10.0, "done": 0.0} # a dodge from before kinds
	check_near(Dodge.dash_of(old), Dodge.DASH_SECONDS, 0.0001)
	check_near(Dodge.advance(old, Vector3(5, 0, 5), 11.0).z - 5.0, Dodge.DISTANCE, 0.01, "an old dodge dict is medium")


func test_a_heavy_hop_still_leaves_a_raised_grab() -> void:
	var here := _field()
	var srv := _server(here)
	srv.sessions[1].character.inventory = {"stone": 80}
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
	w.pos = here + Vector3(0, 0, 1.2)
	var hp_before := float(srv.vitals_of(1).hp)
	var dodged := false
	var t0: float = srv.test_now
	while srv.test_now < t0 + 3.0:
		srv.test_now += DT
		srv._tick()
		# as late as a player would: the last fifth of a second of the windup
		if not dodged and Gloam.windup_left(w, srv.test_now) > 0.0 and Gloam.windup_left(w, srv.test_now) < 0.2:
			dodged = bool(srv.dodge_request(1, Dodge.heading(Vector2.ZERO, 0.0)).ok)
		if int(w.grabs) > 0 or str(w.state) == "recover":
			break
	check(dodged, "hopped late")
	check_eq(float(srv.vitals_of(1).hp), hp_before, "the grab closed on air")
	srv.free()


## The close call: a dodge pressed in the last Dodge.CLOSE_CALL of a grab gives stamina back
## once the grab closes on air; an early one doesn't.
func test_a_close_call_gives_stamina_back() -> void:
	for late in [true, false]:
		var here := _field()
		var srv := _server(here)
		srv.sessions[1].character.inventory = {"stone": 40} # medium
		var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
		w.pos = here + Vector3(0, 0, 1.2)
		var dodged := false
		var after := 0.0
		var t0: float = srv.test_now
		while srv.test_now < t0 + 3.0:
			srv.test_now += DT
			srv._tick()
			var left := Gloam.windup_left(w, srv.test_now)
			var want := (left > 0.0 and left < Dodge.CLOSE_CALL - 0.05) if late else (left > Dodge.CLOSE_CALL + 0.2)
			if not dodged and want:
				dodged = bool(srv.dodge_request(1, Dodge.heading(Vector2.ZERO, 0.0)).ok)
				after = float(srv.vitals_of(1).stamina)
			if str(w.state) == "recover":
				break
		check(dodged, "dodged (%s)" % ("late" if late else "early"))
		check_eq(int(w.grabs), 0, "the grab missed")
		var back := float(srv.vitals_of(1).stamina) - after
		if late:
			check_eq(int(srv.sessions[1].get("close_calls", 0)), 1, "a close call")
			check(back >= Dodge.cost("medium") * Dodge.CLOSE_CALL_REFUND - 0.01, "stamina back: %.1f" % back)
		else:
			check_eq(int(srv.sessions[1].get("close_calls", 0)), 0, "an early roll is no close call")
		srv.free()


func test_slower_and_shorter_than_before() -> void:
	# Owner, 2026-12-16: the dodge looked too quick and went too far. Each kind now goes less
	# far than it did (light 4.2, medium 3.2, heavy 2.3 m) and takes longer (0.30, 0.25, 0.34 s).
	var before := {"light": [4.2, 0.30], "medium": [3.2, 0.25], "heavy": [2.3, 0.34]}
	for k in Dodge.KINDS:
		var d: Dictionary = Dodge.KINDS[k]
		check(float(d.distance) < float(before[k][0]), "%s goes less far" % k)
		check(float(d.dash) > float(before[k][1]) * 1.3, "%s takes clearly longer" % k)
	# The light roll is one turn of the curled body over the ground, not a skate.
	check_near(float(Dodge.KINDS.light.distance), TAU * AvatarClips.ROLL_RADIUS, 0.05, "the roll's length is one turn")


func test_the_dash_eases_into_its_landing() -> void:
	check_near(Dodge.eased(0.0), 0.0, 0.0001)
	check_near(Dodge.eased(1.0), 1.0, 0.0001)
	check(Dodge.eased(0.5) >= 0.6, "more of the ground goes in the push")
	check(Dodge.eased(0.5, 0.0) > 0.7, "and the hop's (exit 0) more still")
	check_near(Dodge.eased(2.0), 1.0, 0.0001, "clamped")
	var d := Dodge.start(0.0, 10.0, "medium")
	var p := Vector3.ZERO
	var last := INF
	var t := 10.0
	while t < 10.0 + Dodge.DASH_SECONDS:
		t += 0.05
		var q := Dodge.advance(d, p, t)
		var step := q.z - p.z
		check(step <= last + 0.0001, "it never speeds up (%.2f s in)" % (t - 10.0))
		last = step
		p = q
	check_near(p.z, Dodge.DISTANCE, 0.01, "and still lands its whole distance")


func test_the_roll_keeps_its_speed_into_the_run() -> void:
	# Owner, 2026-12-17: the roll "still feels off", match ARC Raiders. The dash no longer brakes
	# to a dead stop: it ends at EXIT_SPEED of its average and hands that to the walk.
	check(Dodge.EXIT_SPEED > 0.3 and Dodge.EXIT_SPEED < 1.0, "quickest at the push, still moving at the end")
	var dt := 0.001
	check_eq(Dodge.exit_of(Dodge.start(0.0, 0.0, "heavy")), 0.0, "the heavy hop lands and stops, braced")
	check_eq(Dodge.exit_of({}), Dodge.EXIT_SPEED, "an older dict is a roll")
	var end_speed := (Dodge.eased(1.0) - Dodge.eased(1.0 - dt)) / dt
	var start_speed := (Dodge.eased(dt) - Dodge.eased(0.0)) / dt
	check_near(end_speed, Dodge.EXIT_SPEED, 0.01, "ends at EXIT_SPEED of the average")
	check_near(start_speed, 2.0 - Dodge.EXIT_SPEED, 0.01, "starts as far above it")
	var run := Dodge.start(0.0, 0.0, "medium", 1.0)
	var exit_ms := Dodge.EXIT_SPEED * Dodge.distance_of(run) / Dodge.dash_of(run)
	check(exit_ms > 0.6 * GameConfig.WALK_SPEED, "out of a run it is still most of a run as it lands (%.1f m/s)" % exit_ms)
	# Every kind still clears a raised grab in time: half way through the dash it is out of reach.
	for k in Dodge.KINDS:
		var d := Dodge.start(0.0, 0.0, k)
		var p := Dodge.advance(d, Vector3.ZERO, Dodge.dash_of(d) * 0.5)
		check(p.z > Gloam.GRAB_REACH - Gloam.GRAB_START, "%s: past a closing grab half way through (%.2f m)" % [k, p.z])
