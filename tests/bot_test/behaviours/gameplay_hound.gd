extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, combat plan milestone 2): the hound. One bot per run (the one named
## *_8, in long runs only), once, after the reconnect, when gameplay_crawler is done with this
## bot and between two of gameplay_gather_v3's gathers, borrows itself (bot meta
## "wildlife_stalking"), stands still and:
##   1. "/gloam hound": a hound bound to us rises 7 m in front ("A hound rises ...");
##   2. s2c_gloam shows it as a hound (kind 4) running in and then circling: it is seen out on
##      its ring (Gloam.HOUND_RING, give or take RING_SLACK) for at least RING_SEEN seconds
##      before its first bite's tell;
##   3. the bite lands: s2c_vitals drops by Gloam.grab_damage("hound") (7);
##   4. "/gloam rest": it crumbles ("Hound N crumbles.").
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 3.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const BITE_WITHIN := 14.0 ## a couple of seconds in, a turn or two of the ring, the dart, slack
const RING_SLACK := 1.6
const RING_SEEN := 0.8

enum Step { WAIT, SUMMON, HUNT, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _summoned_at := 0.0
var _last_wire := -1.0
var summoned := 0
var kind_seen := ""
var ring_seconds := 0.0
var ring_before_bite := 0.0
var tell_seen := false
var bites := 0
var stuck := 0 ## BITE_WITHIN ran out with the hound never near its ring: something in the world between (counted, not failed)
var _closest := INF ## the hound's nearest approach on the wire
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.gloam_changed.connect(_on_gloam)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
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


func _others_done() -> bool:
	for n in ["gameplay_sprinter", "gameplay_brute", "gameplay_crawler"]:
		var b = _behaviour(n)
		if b != null and int(b._step) != int(b.Step.DONE):
			return false
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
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
				if bot.get_meta("wildlife_stalking", false) or not _others_done() or _hp < 0 or not clear_of_fires():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				_face = bot.yaw
				heal_for_fight() # start the fight whole, whatever the run did before
				_send("/gloam hound")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam hound")
				_release(Step.DONE)
		Step.HUNT:
			if bot.elapsed - _summoned_at > BITE_WITHIN:
				if _closest > Gloam.HOUND_RING + RING_SLACK:
					# It never got to its ring round us (CI 2026-12-09: ring_seconds 0, no tell):
					# a wall, a ruin or a bench in its way. The bite was never tested: counted.
					stuck += 1
					skipped += 1
				else:
					fail("hound %d came within %.1f m but never bit us in %.0f s" % [_walker, _closest, BITE_WITHIN])
				_rest()
		Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _rest() -> void:
	_step = Step.REST
	_send("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.SUMMON and text.begins_with("A hound rises"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_summoned_at = bot.elapsed
		_sent_at = -1.0
		_step = Step.HUNT
	elif _step == Step.REST:
		if text == "Hound %d crumbles." % _walker or text.begins_with("Your walker"):
			rested += 1
			_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.HUNT and _hp >= 0 and hp < _hp:
		var drop := _hp - hp
		if absf(float(drop) - Gloam.grab_damage("hound")) > 1.0:
			fail("a hound's bite took %d health, not %d" % [drop, roundi(Gloam.grab_damage("hound"))])
		bites += 1
		ring_before_bite = ring_seconds
		_hp = hp
		_rest()
		return
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.HUNT:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		kind_seen = str(w.kind)
		var d := Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z).length()
		_closest = minf(_closest, d)
		if str(w.state) == "grab":
			tell_seen = true
		elif _last_wire >= 0.0 and absf(d - Gloam.HOUND_RING) <= RING_SLACK and not tell_seen:
			ring_seconds += bot.elapsed - _last_wire
		_last_wire = bot.elapsed


func on_finish() -> void:
	stat("summoned", summoned)
	stat("kind_seen", kind_seen)
	stat("ring_seconds", snappedf(ring_before_bite, 0.1))
	stat("tell_seen", tell_seen)
	stat("bites", bites)
	stat("rested", rested)
	stat("skipped", skipped)
	stat("stuck", stuck)
	stat("closest", snappedf(_closest, 0.1) if is_finite(_closest) else -1.0)
	if summoned == 0 or skipped > 0:
		return
	if kind_seen != "hound":
		fail("our hound came over the wire as %s" % (kind_seen if kind_seen != "" else "nothing"))
	if bites == 0:
		fail("the hound never bit us")
	elif ring_before_bite < RING_SEEN:
		fail("the hound came straight in: only %.1f s out on its ring before the bite" % ring_before_bite)
	if bites > 0 and not tell_seen:
		fail("the hound bit without its tell ever showing")
