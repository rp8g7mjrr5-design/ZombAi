extends TestCase
## The dodge on screen (client, protocol v16): Space answers on the press. Your own dash is
## predicted (Prediction.start_dash) and agrees with a laggy server's dash without being pulled
## back; a refused or lost one eases you back; the body plays a dodge (AvatarClips.dodge) for
## everyone in view. The sim runs the client's frames against the server's tick (server.gd:
## the dash replaces the walk) with a one-way delay, like test_client_prediction.gd.

const START := Vector3(4, 0, 6)


## A client and an authoritative server over a link with `latency` seconds each way.
class Sim:
	var pred := Prediction.new()
	var t := 0.0
	var latency := 0.08
	var seq := 0
	var send_accum := 0.0
	var server_pos := Vector3.ZERO
	var server_move := Vector2.ZERO
	var server_seq := -1
	var server_dodge := {}
	var server_next_tick := 0.013
	var refuse := false ## the server answers "winded"
	var lose := false ## the c2s_dodge never arrives
	var to_server: Array = [] ## [arrive_at, "input", seq, move] or [arrive_at, "dodge", yaw]
	var to_client: Array = [] ## [arrive_at, "snap", pos, ack] or [arrive_at, "dodge", ok]
	var drawn: Array = []
	var snaps_seen := 0

	func _init(p_latency: float) -> void:
		latency = p_latency
		server_pos = Terrain.clamp_to_world(START)
		pred.place(server_pos)

	## Space on this frame: predict, then ask (as client._dodge does).
	func press(yaw: float) -> bool:
		var ok := pred.start_dash(yaw)
		if not lose:
			to_server.append([t + latency, "dodge", yaw])
		return ok

	func run(move: Vector2, seconds: float, dt: float) -> void:
		var end := t + seconds
		while t < end - 0.000001:
			t += dt
			while server_next_tick <= t:
				var now := server_next_tick
				while not to_server.is_empty() and float(to_server[0][0]) <= now:
					var m: Array = to_server.pop_front()
					if m[1] == "input":
						if int(m[2]) > server_seq:
							server_seq = int(m[2])
							server_move = m[3]
					elif refuse or Dodge.is_busy(server_dodge, float(m[0])):
						to_client.append([float(m[0]) + latency, "dodge", false])
					else:
						server_dodge = Dodge.start(float(m[2]), float(m[0]))
						to_client.append([float(m[0]) + latency, "dodge", true])
				if Dodge.is_dashing(server_dodge, now) or (not server_dodge.is_empty() and float(server_dodge.done) < 1.0):
					server_pos = Dodge.advance(server_dodge, server_pos, now)
				else:
					server_pos = Movement.step(server_pos, server_move, GameConfig.TICK_DT)
				to_client.append([now + latency, "snap", server_pos, server_seq])
				server_next_tick += GameConfig.TICK_DT
			to_client.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
			while not to_client.is_empty() and float(to_client[0][0]) <= t:
				var s: Array = to_client.pop_front()
				if s[1] == "snap":
					var before := pred.snaps
					pred.reconcile(s[2], s[3])
					snaps_seen += pred.snaps - before
				elif s[2]:
					pred.confirm_dash()
				else:
					pred.cancel_dash()
			pred.advance(seq + 1, move, dt)
			drawn.append(pred.position)
			send_accum += dt
			if send_accum >= GameConfig.TICK_DT:
				send_accum = 0.0
				seq += 1
				to_server.append([t + latency, "input", seq, move])


## How far `p` is along the dash heading `yaw` from START.
static func along(p: Vector3, yaw: float) -> float:
	var d := Dodge.direction(yaw)
	return (p.x - START.x) * d.x + (p.z - START.z) * d.y


func test_the_press_moves_you_the_same_frame() -> void:
	var sim := Sim.new(0.1)
	sim.run(Vector2.ZERO, 0.3, 1.0 / 60.0)
	var before: Vector3 = sim.pred.position
	check(sim.press(PI), "a dodge standing still starts at once")
	sim.run(Vector2.ZERO, 1.0 / 60.0, 1.0 / 60.0)
	check(sim.pred.position.distance_to(before) > 0.1, "the first frame already moved you (%.3f m)" % sim.pred.position.distance_to(before))


func test_a_laggy_dash_lands_where_the_server_has_you_without_pulling_back() -> void:
	for c in [[0.02, 60.0], [0.08, 60.0], [0.15, 60.0], [0.08, 30.0], [0.05, 144.0]]:
		var latency: float = c[0]
		var dt: float = 1.0 / float(c[1])
		for yaw in [PI, PI * 0.5, -PI * 0.5, 0.0]:
			var sim := Sim.new(latency)
			sim.run(Vector2.ZERO, 0.4, dt)
			var from: int = sim.drawn.size()
			sim.press(yaw)
			sim.run(Vector2.ZERO, 1.5, dt)
			var worst := 0.0
			var best := -INF
			for i in range(from, sim.drawn.size()):
				var a := along(sim.drawn[i], yaw)
				worst = maxf(worst, best - a)
				best = maxf(best, a)
			var tag := "latency %.2f, %d fps, yaw %.2f" % [latency, int(c[1]), yaw]
			check(worst < 0.12, "%s: never pulled back along the dash (%.3f m)" % [tag, worst])
			check(sim.snaps_seen == 0, "%s: no snap" % tag)
			check_near(along(sim.pred.position, yaw), Dodge.DISTANCE, 0.05, "%s: the whole dash" % tag)
			check(sim.pred.position.distance_to(sim.server_pos) < 0.02, "%s: settled on the server" % tag)


func test_a_dash_while_running_agrees_with_the_server() -> void:
	var sim := Sim.new(0.08)
	sim.run(Vector2(0, 1), 0.6, 1.0 / 60.0)
	sim.press(PI * 0.5)
	sim.run(Vector2(0, 1), 0.5, 1.0 / 60.0)
	sim.run(Vector2.ZERO, 1.0, 1.0 / 60.0)
	check(sim.snaps_seen == 0, "no snap while running")
	check(sim.pred.position.distance_to(sim.server_pos) < 0.05, "settled on the server (%.3f m)" % sim.pred.position.distance_to(sim.server_pos))


func test_a_refused_dodge_eases_back() -> void:
	var sim := Sim.new(0.08)
	sim.refuse = true
	sim.run(Vector2.ZERO, 0.3, 1.0 / 60.0)
	sim.press(PI)
	sim.run(Vector2.ZERO, 1.2, 1.0 / 60.0)
	check(sim.pred.dash.is_empty(), "the refusal forgot the dash")
	check(sim.snaps_seen == 0, "eased back, not snapped")
	check(sim.pred.position.distance_to(sim.server_pos) < 0.02, "back where the server has you")


func test_a_lost_press_is_dropped() -> void:
	var sim := Sim.new(0.08)
	sim.lose = true
	sim.run(Vector2.ZERO, 0.3, 1.0 / 60.0)
	sim.press(PI)
	sim.run(Vector2.ZERO, Prediction.DASH_ANSWER_SECONDS + 1.0, 1.0 / 60.0)
	check(sim.pred.dash.is_empty(), "no answer: the dash is dropped")
	check(sim.pred.position.distance_to(sim.server_pos) < 0.02, "back where the server has you")


func test_no_second_dash_until_the_recovery_is_over() -> void:
	var p := Prediction.new()
	check(not p.start_dash(PI), "no dash before the first snapshot")
	p.place(START)
	check(p.start_dash(PI), "the first dash")
	p.advance(1, Vector2.ZERO, Dodge.DASH_SECONDS + 0.1)
	check(not p.start_dash(0.0), "busy in the recovery, as the server")
	p.advance(1, Vector2.ZERO, Dodge.RECOVER_SECONDS)
	check(p.start_dash(0.0), "allowed again after it")
	check(not p.start_dash(NAN), "a heading that is not a number never dashes")
	check(p.dashes == 2, "two dashes counted")


func test_only_a_dodge_the_server_will_allow_is_shown_early() -> void:
	var Client := load("res://client/client.gd")
	check(Client.dodge_predictable(true, 50, 30, 10.0, -INF), "healthy, with stamina")
	check(not Client.dodge_predictable(false, 50, 30, 10.0, -INF), "before the bars are known")
	check(not Client.dodge_predictable(true, 0, 30, 10.0, -INF), "knocked down")
	check(not Client.dodge_predictable(true, 50, 0, 10.0, -INF), "no stamina left")
	check(not Client.dodge_predictable(true, 50, 5, 10.0, 10.5), "still winded")
	check(Client.dodge_predictable(true, 50, 5, 10.6, 10.5), "the wind is back")


func test_the_dodge_clip_drops_rolls_and_stands_again() -> void:
	# The everyday (medium) dodge is a roll now (2026-12-16), not a skimming dash.
	var back := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.5, PI)
	for k in back:
		var v = back[k]
		if v is Vector3:
			check((v as Vector3).is_finite(), "finite %s" % k)
	check(float(back.root_pos.y) < -0.05, "the body drops into the roll")
	check(float(back.Hips.x) < -2.0, "going back it rolls over backwards")
	var left := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.5, PI * 0.5)
	var right := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.5, -PI * 0.5)
	check(float(left.Hips.x) > 2.0 and float(right.Hips.x) > 2.0, "to a side it is a forward roll ...")
	check_near(float(left.Hips.y), PI * 0.5, 0.05, "... the body turned left into it")
	check_near(float(right.Hips.y), -PI * 0.5, 0.05, "... or right")
	var end := AvatarClips.dodge(AvatarClips.DODGE, PI)
	check(absf(float(end.root_pos.y)) < 0.01, "standing again at the end")
	check(is_equal_approx(AvatarClips.DODGE, Dodge.DASH_SECONDS + Dodge.RECOVER_SECONDS), "as long as the dash and its recovery")


func test_the_animator_plays_the_dodge_and_cuts_the_swing() -> void:
	var anim := AvatarAnimator.new()
	anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
	anim.swing("heavy", 0.4, 0.1, 0.3)
	anim.dodge(PI)
	check(anim.body == "dodge" and anim.action == "", "the dodge takes the body and cuts the swing")
	var t := 0.0
	while t < AvatarClips.DODGE + 0.05:
		anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
		t += 0.016
	check(anim.body == "move", "back to moving after it")
	anim.knock_down()
	anim.dodge(0.0)
	check(anim.body == "down", "no dodge while knocked down")


func test_each_load_has_its_own_body() -> void:
	for kind in Dodge.KINDS:
		var length := AvatarClips.dodge_length(kind)
		check_near(length, float(Dodge.KINDS[kind].dash) + float(Dodge.KINDS[kind].recover), 0.0001, "%s as long as its dash and recovery" % kind)
		for rel in [0.0, PI, PI * 0.5, -PI * 0.5, 2.3]:
			var t := 0.0
			while t <= length:
				var p := AvatarClips.dodge(t, rel, kind)
				for k in p:
					if p[k] is Vector3:
						check((p[k] as Vector3).is_finite(), "%s finite %s at %.2f" % [kind, k, t])
				t += 0.02
			var end := AvatarClips.dodge(length, rel, kind)
			check(absf(float(end.root_pos.y)) < 0.01, "%s stands again at the end" % kind)
			check(absf(float(end.get("Hips", Vector3.ZERO).x)) < 0.05 and absf(float(end.get("Hips", Vector3.ZERO).z)) < 0.05, "%s ends upright" % kind)
	check(AvatarClips.dodge_length("light") < AvatarClips.dodge_length("heavy"), "a roll is over before a hop")


func test_the_roll_goes_over_once_and_stays_on_the_turf() -> void:
	for kind in ["light", "medium"]:
		_roll_stays_on_the_turf(kind)


func _roll_stays_on_the_turf(kind: String) -> void:
	var dash := float(Dodge.KINDS[kind].dash)
	var mid := AvatarClips.dodge(dash * 0.5, 0.0, kind)
	check(float(mid.Hips.x) > 2.0 and float(mid.Hips.x) < 4.5, "about upside down half way: %.2f" % float(mid.Hips.x))
	var back := AvatarClips.dodge(dash * 0.5, PI, kind)
	check(float(back.Hips.x) < -2.0, "going back it rolls over backwards")
	var side := AvatarClips.dodge(dash * 0.5, PI * 0.5, kind)
	check(float(side.Hips.x) > 2.0 and absf(float(side.Hips.y) - PI * 0.5) < 0.05, "to a side it turns into a forward roll")
	var t := 0.1
	while t < dash - 0.02:
		for rel in [0.0, PI, PI * 0.5]:
			var low := AvatarClips.lowest_point(AvatarClips.dodge(t, rel, kind))
			check(absf(low) < 0.04, "the ball touches the turf, no deeper, no higher, at %.2f: %.3f" % [t, low])
		t += 0.03


func test_the_roll_turns_with_the_ground_and_opens_onto_the_feet() -> void:
	# owner, 2026-12-17: the roll "still needs polish". The turn follows the dash's ground and
	# is done as the dash ends; the ball opens over the last part of the turn so you come out
	# of it on your feet, not head-down in a tuck that pops up afterwards.
	for kind in ["light", "medium"]:
		var dash := float(Dodge.KINDS[kind].dash)
		check_near(AvatarClips.roll_turn(0.0, dash), 0.0, 0.0001, "%s: no turn on the press" % kind)
		check_near(AvatarClips.roll_turn(dash, dash), 1.0, 0.0001, "%s: one whole turn as the dash ends" % kind)
		var last := 0.0
		var t := 0.0
		while t <= dash:
			var share := AvatarClips.roll_turn(t, dash)
			check(share >= last - 0.00001, "%s: the turn never unwinds (%.2f)" % [kind, t])
			last = share
			t += 0.01
		check(AvatarClips.roll_open(AvatarClips.roll_turn(dash * 0.5, dash)) < 0.01, "%s: shut in a ball half way" % kind)
		for rel in [0.0, PI, PI * 0.5]:
			var late := AvatarClips.dodge(dash - 0.01, rel, kind)
			check(float(late.Spine.x) < 0.45, "%s %.2f: opened from the tuck as the dash ends (spine %.2f)" % [kind, rel, float(late.Spine.x)])
			var landed := AvatarClips.dodge(dash + 0.001, rel, kind)
			check((landed.root_pos as Vector3).distance_to(late.root_pos as Vector3) < 0.08, "%s %.2f: no pop into the crouch" % [kind, rel])


func test_the_body_turns_into_the_roll_and_back() -> void:
	# owner, 2026-12-17: "as close to ARC Raiders as possible". Any way but straight back is a
	# forward roll with the body turned onto the line; straight back stays a back roll.
	for kind in ["light", "medium"]:
		var dash := float(Dodge.KINDS[kind].dash)
		for rel in [0.0, 0.6, PI * 0.5, -PI * 0.5, 2.2, -2.2]:
			var mid := AvatarClips.dodge(dash * 0.5, rel, kind)
			check(float(mid.Hips.x) > 2.0, "%s %.1f: a forward roll" % [kind, rel])
			check_near(float(mid.Hips.y), rel, 0.05, "%s %.1f: turned onto the line" % [kind, rel])
		for rel in [PI, 2.6, -2.6]:
			var mid := AvatarClips.dodge(dash * 0.5, rel, kind)
			check(float(mid.Hips.x) < -2.0, "%s %.1f: straight back is a back roll" % [kind, rel])
			check(absf(float(mid.Hips.y)) < 0.6, "%s %.1f: still facing what it backed from" % [kind, rel])
		var up := AvatarClips.dodge(dash + float(Dodge.KINDS[kind].recover) * 0.6 + 0.01, PI * 0.5, kind)
		check(absf(float(up.Hips.y)) < 0.01, "%s: facing the aim again before it stands" % kind)


func test_moving_off_breaks_the_roll_into_the_run() -> void:
	for moving in [false, true]:
		var anim := AvatarAnimator.new()
		var pos := Vector3.ZERO
		anim.step(0.016, {"pos": pos, "yaw": 0.0})
		anim.dodge(PI, "medium")
		var d := Dodge.start(PI, 0.0, "medium")
		var t := 0.0
		var left_at := INF
		while t < AvatarClips.dodge_length("medium") + 0.05:
			t += 0.016
			if Dodge.is_dashing(d, t) or float(d.done) < 1.0:
				pos = Dodge.advance(d, pos, t)
			elif moving:
				pos += Vector3(0.0, 0.0, 6.0 * 0.016) # running off the moment it lands
			anim.step(0.016, {"pos": pos, "yaw": 0.0})
			if anim.body != "dodge" and left_at == INF:
				left_at = t
		if moving:
			check(left_at < AvatarClips.dodge_length("medium") - 0.08, "running off cuts the get-up short (%.2f s)" % left_at)
			check(left_at >= Dodge.DASH_SECONDS, "but never mid-dash")
		else:
			check(left_at >= AvatarClips.dodge_length("medium") - 0.02, "standing still, the roll plays out (%.2f s)" % left_at)


func test_a_roll_out_of_a_run_goes_further_and_agrees_with_the_server() -> void:
	var p := Prediction.new()
	p.place(START)
	var run := Vector2(0, 1)
	check(p.start_dash(0.0, "medium", Dodge.carry(run, 0.0)), "a roll out of a run")
	p.advance(1, Vector2.ZERO, Dodge.DASH_SECONDS + 0.05)
	check_near(along(p.position, 0.0), Dodge.DISTANCE * (1.0 + Dodge.RUN_CARRY), 0.05, "it carries the run")


func test_the_hop_lands_heavy() -> void:
	var dash := float(Dodge.KINDS.heavy.dash)
	var land := AvatarClips.dodge(dash + 0.02, PI * 0.5, "heavy")
	check(float(land.root_pos.y) < -0.2, "the hop lands sinking deep")
	check(float(land.LeftUpperArm.z) > 0.6 and float(land.RightUpperArm.z) < -0.6, "arms out for balance")


func test_the_animator_plays_each_load() -> void:
	for kind in ["light", "heavy"]:
		var anim := AvatarAnimator.new()
		anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
		anim.dodge(PI, kind)
		check_eq(anim.dodge_kind, kind)
		var t := 0.0
		while t < AvatarClips.dodge_length(kind) - 0.05:
			anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
			t += 0.016
		check_eq(anim.body, "dodge", "%s still playing" % kind)
		for i in 10:
			anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
		check_eq(anim.body, "move", "%s over" % kind)


func test_prediction_dashes_your_loads_distance() -> void:
	for kind in Dodge.KINDS:
		var p := Prediction.new()
		p.place(START)
		var from := p.position
		check(p.start_dash(0.0, kind), "dashing %s" % kind)
		for i in 60:
			p.advance(i + 1, Vector2.ZERO, 1.0 / 60.0)
		check_near(Vector2(p.position.x - from.x, p.position.z - from.z).length(), float(Dodge.KINDS[kind].distance), 0.05, kind)


func test_the_bar_takes_your_loads_cost() -> void:
	check_eq(VitalsBar.dodge_points(100, "light"), int(ceilf(Dodge.cost("light"))))
	check_eq(VitalsBar.dodge_points(100, "heavy"), int(ceilf(Dodge.cost("heavy"))))
	check_eq(VitalsBar.dodge_points(5, "heavy"), 5, "never more than is left")


func test_close_calls_are_read_on_the_press() -> void:
	var Client := load("res://client/client.gd")
	var ws := Gloam.windup_seconds("walker")
	var near := 1.4
	check(Client.close_call_left("grab", 1.0 - 0.2 / ws, "walker", near) > 0.15, "0.2 s left: a close call")
	check_near(Client.close_call_left("grab", 1.0 - 0.2 / ws, "walker", near), 0.2, 0.001)
	check(Client.close_call_left("grab", 0.2, "walker", near) < 0.0, "early in the windup: not yet")
	check(Client.close_call_left("hunt", 0.95, "walker", near) < 0.0, "arms not up")
	check(Client.close_call_left("grab", 0.95, "walker", 6.0) < 0.0, "a grab on someone far off")
	var feel := HitFeel.new()
	feel.close_call(10.0)
	check_eq(feel.close_calls, 1)
	check(feel.camera_tilt(10.05).x > 0.0, "the camera eases back")
	check_eq(feel.camera_tilt(10.0 + HitFeel.CLOSE_LEN + 0.01), Vector3.ZERO, "and settles")
	var snd := Sfx.close_call()
	check(snd.data.size() > 1000, "a sound")
	var loud := 0
	for i in range(0, snd.data.size() - 1, 2):
		var v := snd.data[i] | (snd.data[i + 1] << 8)
		if v >= 32768:
			v -= 65536
		loud = maxi(loud, absi(v))
	check(loud > 3000 and loud < 32767, "heard, not clipped: %d" % loud)
