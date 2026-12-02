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
	check(sim.pred.position.distance_to(before) > 0.15, "the first frame already moved you (%.3f m)" % sim.pred.position.distance_to(before))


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


func test_the_dodge_clip_drops_leans_and_stands_again() -> void:
	var back := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.7, PI)
	for k in back:
		var v = back[k]
		if v is Vector3:
			check((v as Vector3).is_finite(), "finite %s" % k)
	check(float(back.root_pos.y) < -0.05, "the hips drop into the dash")
	var left := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.7, PI * 0.5)
	var right := AvatarClips.dodge(Dodge.DASH_SECONDS * 0.7, -PI * 0.5)
	check(float(left.Spine.z) < -0.05 and float(right.Spine.z) > 0.05, "the spine tilts over the side it dashes to")
	check(float(left.LeftUpperLeg.z) > 0.1 and float(right.RightUpperLeg.z) < -0.1, "the leading leg reaches out to the side")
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
