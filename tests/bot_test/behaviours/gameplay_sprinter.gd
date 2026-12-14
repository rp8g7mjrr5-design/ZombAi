extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, Combat 5): the sprinter. One bot per run (the one named *_8, in
## long runs only), once, after the reconnect, when the other checks on this bot are finished
## with this login and between two of gameplay_gather_v3's gathers, borrows itself (bot meta
## "wildlife_stalking"), stands still and:
##   1. "/gloam sprinter": a sprinter bound to us rises 7 m in front ("A sprinter rises ...");
##   2. sees it on the wire as a sprinter (s2c_gloam's kind, protocol v21) and watches it
##      close: from its first sighting to its swipe going up it covers the ground faster than
##      a walker ever walks (Gloam.NIGHT_SPEED);
##   3. its swipe's windup shows (state "grab" with no more than its own short windup left),
##      then s2c_vitals drops by one swipe (Gloam.grab_damage("sprinter"), 8) within
##      SWIPE_WITHIN seconds of it rising;
##   4. puts it down with bare-handed haymakers, asking "/gloam status" after each, until the
##      answer is "Your walker N is down." within MAX_SWINGS (it is fragile: two should do).
##      Each haymaker is aimed where the wire last showed it, the way a player turns to meet
##      it: it rises in front of us, but the crowd (other bots' walkers shouldering it aside)
##      can bring it in off that line, outside the bare hands' 70 degree arc.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 10.0
const QUIET_BEFORE := 30.0 ## no fight this close to the end of the run
const ANSWER_TIMEOUT := 4.0
const SWIPE_WITHIN := 6.0 ## 7 m at 5 m/s, plus its short windup, plus slack
const MAX_SWINGS := 6
const SWING_TIMEOUT := 3.0

const TURN_SETTLE := 0.4 ## s after turning to open ground before the summon (an input or two)
const OPEN_AHEAD := 9.0 ## metres of open ground wanted in front: it rises 7 m out
const PEAK_WINDOW := 0.6 ## s of wire (three 5 Hz sends) a peak_speed sample spans at least

enum Step { WAIT, SUMMON, SWIPE, FIGHT, STATUS, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _turned_at := -1.0
var _seen_at := Vector2.INF ## where the wire last showed our sprinter (x, z)
var _hp := -1
var _summoned_at := 0.0
var _first_seen_at := -1.0
var _first_dist := -1.0
var _windup_at := -1.0
var _swinging := false
var _swing_sent_at := 0.0
var summoned := 0
var swipes := 0
var swings := 0
var downs := 0
var skipped := 0
var kind_seen := "" ## the kind s2c_gloam gave our walker
var windup_seen := false
var closing_speed := 0.0 ## m/s from first sighting to the swipe going up
## The fastest it covered ground while hunting, over any PEAK_WINDOW or more of the wire (m/s).
## The average above counts every moment it was held up on the way in: a stumble into another
## bot's walker (Gloam's tangle), a step round a solid, the weave. CI 2026-12-14 (PR 639's run)
## failed "closed at 2.0 m/s" on a sprinter that had been held; at full stride it is 5 m/s.
var peak_speed := 0.0
var _hunt_track: Array = [] ## [bot.elapsed, Vector2] on the wire while it hunts, unbroken
var widest_turn := 0.0 ## degrees: the furthest one haymaker turned from the last one (the first from the summoning facing)


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
	net.gloam_changed.connect(_on_gloam)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1 # logged out mid-fight: the sprinter crumbled with us
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.SUMMON
		_sent_at = -1.0
		_next_at = bot.elapsed + LOGIN_SETTLE


func _behaviour(behaviour_name: String) -> Object:
	for b in bot.behaviours:
		if b.name == behaviour_name:
			return b
	return null


## The other checks on this bot are done with this login, so a swipe can't upset them.
func _others_done() -> bool:
	var v = _behaviour("gameplay_vitals")
	if v != null and int(v._step) != int(v.Step.DONE):
		return false
	var f = _behaviour("gameplay_first_swing")
	if f != null and int(f._step) != int(f.Step.LANDED) and int(f._step) != int(f.Step.WAIT):
		return false
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


func _release(next: Step) -> void:
	_step = next
	_turned_at = -1.0
	_sent_at = -1.0
	_swinging = false
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.SUMMON or _sent_at >= 0.0:
		bot.move = Vector2.ZERO
		bot.yaw = _face
	match _step:
		Step.SUMMON:
			if bot.elapsed < _next_at:
				return
			if _sent_at < 0.0:
				if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
					skipped += 1
					_release(Step.DONE)
					return
				if _turned_at < 0.0 and (bot.get_meta("wildlife_stalking", false) or not _others_done() or _hp < 0 or not clear_of_fires()):
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				if _turned_at < 0.0:
					# Face open ground first: gather_v3 leaves us looking at the node we worked,
					# and its trunk or rock (MoveSolids.node_solids) would stand between us and a
					# sprinter rising in front, slowing its rush round it.
					_face = clear_heading(bot.yaw)
					bot.yaw = _face
					_turned_at = bot.elapsed
					return
				if bot.elapsed - _turned_at < TURN_SETTLE:
					return
				_turned_at = -1.0
				heal_for_fight() # start the fight whole, whatever the run did before
				_send("/gloam sprinter")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam sprinter")
				_release(Step.DONE)
		Step.SWIPE:
			if bot.elapsed - _summoned_at > SWIPE_WITHIN:
				fail("sprinter %d never swiped us in %.0f s (nearest lit fire %.1f m)" % [_walker, SWIPE_WITHIN, bot.nearest_fire_m()])
				_step = Step.FIGHT
				_next_at = bot.elapsed
		Step.FIGHT:
			if _swinging:
				if bot.elapsed - _swing_sent_at > SWING_TIMEOUT:
					fail("a haymaker at sprinter %d never landed" % _walker)
					_lay_to_rest()
				return
			if bot.elapsed < _next_at:
				return
			_swinging = true
			_swing_sent_at = bot.elapsed
			var turned := aim(_face, bot.my_pos, _seen_at)
			widest_turn = maxf(widest_turn, rad_to_deg(absf(angle_difference(_face, turned))))
			_face = turned
			bot.yaw = _face
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.STATUS:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam status")
				_lay_to_rest()


## A fight that failed with our sprinter still up: "/gloam rest" lays it down, so it doesn't
## hunt us for the rest of the run (a knock-down that reads as a teleport) or answer every
## later "/gloam ..." on this bot with its status (five "no answer" failures in CI, 2026-12-10).
func _lay_to_rest() -> void:
	_release(Step.DONE)
	bot.send_command("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0 # until it actually goes out of the queue
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.SUMMON:
		if not text.begins_with("A sprinter rises"):
			return
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_summoned_at = bot.elapsed
		_sent_at = -1.0
		_step = Step.SWIPE
	elif _step == Step.STATUS:
		if text == "Your walker %d is down." % _walker:
			downs += 1
			_release(Step.DONE)
		elif text.begins_with("Sprinter %d:" % _walker):
			_sent_at = -1.0
			if swings >= MAX_SWINGS:
				fail("sprinter %d still standing after %d haymakers: %s (nearest lit fire %.1f m)" % [_walker, swings, text, bot.nearest_fire_m()])
				_lay_to_rest()
				return
			_step = Step.FIGHT
			_next_at = maxf(_next_at, bot.elapsed + 0.1)
		elif text.begins_with("No walker") or text.begins_with("Zombai"):
			fail("sprinter %d: unexpected status %s" % [_walker, text])
			_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.SWIPE and _hp >= 0 and hp < _hp:
		var drop := _hp - hp
		if absf(float(drop) - Gloam.grab_damage("sprinter")) > 1.0:
			fail("a swipe took %d health, not %d" % [drop, roundi(Gloam.grab_damage("sprinter"))])
		swipes += 1
		_step = Step.FIGHT
		_next_at = bot.elapsed + 0.1
	elif (_step == Step.FIGHT or _step == Step.STATUS) and _hp >= 0 and hp < _hp:
		swipes += 1
	_hp = hp


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or not _swinging or kind != "heavy":
		return
	_swinging = false
	swings += 1
	_step = Step.STATUS
	# Ask once the swing has recovered, so the next press isn't refused "busy".
	_next_at = _swing_sent_at + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.1
	_send("/gloam status")


func _on_refused(kind: String, reason: String) -> void:
	if not _swinging:
		return
	_swinging = false
	if reason in ["busy", "tired", "winded", "gathering"]:
		_next_at = bot.elapsed + 0.5
	else:
		fail("%s swing at sprinter %d refused %s" % [kind, _walker, reason])
		_lay_to_rest()


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or (_step == Step.DONE and downs > 0):
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		kind_seen = str(w.kind)
		_seen_at = Vector2(float(w.x), float(w.z))
		var d := Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z).length()
		if _first_seen_at < 0.0:
			_first_seen_at = bot.elapsed
			_first_dist = d
		_track_hunt(str(w.state))
		if str(w.state) == "grab" and float(w.windup_left) > 0.0 and _windup_at < 0.0:
			windup_seen = true
			_windup_at = bot.elapsed
			if float(w.windup_left) > Gloam.windup_seconds("sprinter") + 0.05:
				fail("sprinter %d's swipe showed %.2f s to go, longer than its windup" % [_walker, float(w.windup_left)])
			var took := _windup_at - _first_seen_at
			if took > 0.2:
				closing_speed = (_first_dist - Gloam.blow_start("sprinter")) / took


## The yaw to swing at a sprinter last seen at `at` (x, z) from `from`, or `face` if it hasn't
## been seen (or stands on top of us, where any yaw hits). Yaw 0 faces +z, as in Weapons.in_swing.
static func aim(face: float, from: Vector3, at: Vector2) -> float:
	if not at.is_finite():
		return face
	var d := at - Vector2(from.x, from.z)
	if d.length() < 0.3:
		return face
	return atan2(d.x, d.y)


## `yaw`, or the nearest heading to it (in 45 degree steps) with OPEN_AHEAD metres clear of
## every solid and crest (ArrowPath.stop, the walkers' and arrows' own test).
func clear_heading(yaw: float) -> float:
	for i in 8:
		var turn := (i + 1) / 2 * (PI / 4.0) * (1.0 if i % 2 == 1 else -1.0)
		if ArrowPath.stop(bot.my_pos, yaw + turn, OPEN_AHEAD) >= OPEN_AHEAD - 0.01:
			return yaw + turn
	return yaw


func _track_hunt(state: String) -> void:
	if state not in ["hunt", "drawn"] or _windup_at >= 0.0:
		_hunt_track.clear()
		return
	_hunt_track.append([bot.elapsed, _seen_at])
	peak_speed = maxf(peak_speed, peak_over(_hunt_track, PEAK_WINDOW))
	while _hunt_track.size() > 12:
		_hunt_track.pop_front()


## The fastest flat speed between the last sample of `track` ([t, Vector2] each, oldest first)
## and any earlier one at least `window` seconds before it (0 with none that far back).
static func peak_over(track: Array, window: float) -> float:
	if track.size() < 2:
		return 0.0
	var last: Array = track[track.size() - 1]
	var best := 0.0
	for i in range(track.size() - 2, -1, -1):
		var dt: float = float(last[0]) - float(track[i][0])
		if dt < window:
			continue
		best = maxf(best, (last[1] as Vector2).distance_to(track[i][1] as Vector2) / dt)
		break
	return best


func on_finish() -> void:
	stat("summoned", summoned)
	stat("kind_seen", kind_seen)
	stat("windup_seen", windup_seen)
	stat("closing_speed", snappedf(closing_speed, 0.01))
	stat("peak_speed", snappedf(peak_speed, 0.01))
	stat("swipes", swipes)
	stat("swings", swings)
	stat("widest_turn", snappedf(widest_turn, 0.1))
	stat("downs", downs)
	stat("skipped", skipped)
	if summoned == 0 or skipped > 0:
		return
	if kind_seen != "sprinter":
		fail("our sprinter came over the wire as %s" % (kind_seen if kind_seen != "" else "nothing"))
	if swipes > 0 and not windup_seen:
		fail("sprinter %d swiped without its windup ever showing" % _walker)
	if windup_seen and closing_speed > 0.0 and closing_speed <= Gloam.NIGHT_SPEED and peak_speed <= Gloam.NIGHT_SPEED:
		fail("sprinter %d closed at %.1f m/s (%.1f at its fastest), no faster than a walker" % [_walker, closing_speed, peak_speed])
	if downs == 0:
		fail("summoned a sprinter and never put it down")
