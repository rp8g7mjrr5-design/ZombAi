extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, combat plan milestone 2): the brute. One bot per run (the one named
## *_8, in long runs only), once, after the reconnect, when gameplay_sprinter is done with this
## bot and between two of gameplay_gather_v3's gathers, borrows itself (bot meta
## "wildlife_stalking"), stands still and:
##   1. "/gloam brute": a brute bound to us rises 7 m in front ("A brute rises ...");
##   2. sees it on the wire as a brute (s2c_gloam's kind 2) lumbering in, and when its slam's
##      long windup shows (state "grab") dodges straight back (c2s_dodge): the slam closes on
##      air, no health lost, and the wire shows it bent over in "recover";
##   3. raises its guard early (c2s_block(true)) and waits for the next slam: the guard is
##      crushed: s2c_block names a "crush" on us, health drops by the slam less
##      Gloam.CRUSH_SHARE (about 20 of 30, far more than a block lets through), and the server
##      beats our guard down (s2c_block raised false) without us lowering it;
##   4. "/gloam rest": the brute crumbles ("Brute N crumbles."), so the run goes on.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 6.0
const QUIET_BEFORE := 35.0
const ANSWER_TIMEOUT := 4.0
const SLAM_WITHIN := 14.0 ## 7 m at 1.4 m/s by day, plus a trip, plus its windup, plus slack
const DODGE_SETTLE := 0.4

enum Step { WAIT, SUMMON, DODGE, CRUSH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _step_from := 0.0
var _dodge_sent_at := -1.0
var _dodge_clear_at := -1.0
var _pending_windup := 0.0
var _hp_at_dodge := -1
var _guard_sent := false
var summoned := 0
var kind_seen := ""
var dodged_slams := 0
var recover_seen := false
var crushes := 0
var crush_taken := 0
var beaten_down := false
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.gloam_changed.connect(_on_gloam)
	net.dodged.connect(_on_dodged)
	net.block_changed.connect(_on_block)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1 # logged out mid-fight: the brute crumbled with us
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
	# gameplay_vitals' "/hurt 30" (10 s into a login it didn't finish in) once landed in our
	# dodge window and read as the slam (main, 2026-12-09): wait for it to be done.
	if not vitals_done():
		return false
	var sp = _behaviour("gameplay_sprinter")
	if sp != null and int(sp._step) != int(sp.Step.DONE):
		return false
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	if _guard_sent:
		bot.send_play("c2s_block", [false])
		_guard_sent = false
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
				_send("/gloam brute")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam brute")
				_release(Step.DONE)
		Step.DODGE:
			if _dodge_clear_at >= 0.0 and bot.elapsed >= _dodge_clear_at:
				# Hunger's or thirst's slow wear can tick in the window: only a slam-sized drop is the slam.
				if _hp_at_dodge - _hp >= Gloam.grab_damage("brute") * 0.5:
					fail("brute %d's slam landed through our dodge" % _walker)
				else:
					dodged_slams += 1
				_step = Step.CRUSH
				_step_from = bot.elapsed
			elif bot.elapsed - _step_from > SLAM_WITHIN:
				fail("brute %d never raised a slam to dodge" % _walker)
				_rest()
		Step.CRUSH:
			if beaten_down:
				if bot.elapsed >= _next_at:
					_rest()
				return
			if not _guard_sent and _hp >= 0:
				_guard_sent = true
				bot.send_play("c2s_block", [true])
			if bot.elapsed - _step_from > SLAM_WITHIN:
				fail("brute %d never slammed our guard" % _walker)
				_rest()
		Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _rest() -> void:
	if _guard_sent:
		bot.send_play("c2s_block", [false])
		_guard_sent = false
	_step = Step.REST
	_send("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0 # until it actually goes out of the queue
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT and _step in [Step.DODGE, Step.CRUSH]:
		# Something else in the run had already worn us down, and the slam put us on the ground
		# and home: the test can't go on from spawn. Counted, not failed.
		skipped += 1
		_rest()
		return
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.SUMMON and text.begins_with("A brute rises"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_step = Step.DODGE
		_step_from = bot.elapsed
	elif _step == Step.REST:
		if text == "Brute %d crumbles." % _walker:
			rested += 1
			_release(Step.DONE)
		elif text.begins_with("Your walker"):
			_release(Step.DONE) # already gone (it crumbled or went down)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.CRUSH and _hp >= 0 and hp < _hp and crushes == 0:
		crush_taken = _hp - hp
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step == Step.DONE or _step == Step.SUMMON:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		kind_seen = str(w.kind)
		if str(w.state) == "recover" and _step == Step.DODGE and _dodge_sent_at >= 0.0:
			recover_seen = true
		if str(w.state) == "grab" and float(w.windup_left) > 0.3 and _step == Step.DODGE and _dodge_sent_at < 0.0:
			if float(w.windup_left) > Gloam.windup_seconds("brute") + 0.05:
				fail("brute %d's slam showed %.2f s to go, longer than its windup" % [_walker, float(w.windup_left)])
			_dodge_sent_at = bot.elapsed
			_pending_windup = float(w.windup_left)
			_hp_at_dodge = _hp
			bot.send_play("c2s_dodge", [Dodge.heading(Vector2.ZERO, _face)])


func _on_dodged(peer: int, _yaw: float, _seconds: float, reason: String) -> void:
	if peer != bot.my_id or _step != Step.DODGE or _dodge_sent_at < 0.0 or _dodge_clear_at >= 0.0:
		return
	if reason != "":
		fail("our dodge from brute %d was refused: %s" % [_walker, reason])
		_rest()
		return
	_dodge_clear_at = _dodge_sent_at + _pending_windup + DODGE_SETTLE


func _on_block(peer: int, raised: bool, blocked: float, reason: String) -> void:
	if peer != bot.my_id or _step != Step.CRUSH:
		return
	if reason == "crush":
		crushes += 1
		var want := Gloam.grab_damage("brute") * Gloam.CRUSH_SHARE
		if absf(blocked - want) > 0.01:
			fail("s2c_block said the crushed guard took %.2f, not %.2f" % [blocked, want])
	elif reason == "parry":
		fail("an early guard parried brute %d's slam" % _walker)
	elif reason != "" and reason != "busy":
		fail("our guard against brute %d was refused: %s" % [_walker, reason])
	elif not raised and blocked <= 0.0 and crushes > 0:
		beaten_down = true
		_guard_sent = false
		bot.send_play("c2s_block", [false]) # let go of the button
		_next_at = bot.elapsed + 0.5 # the health drop comes with the same tick's vitals; then rest


func on_finish() -> void:
	stat("summoned", summoned)
	stat("kind_seen", kind_seen)
	stat("dodged_slams", dodged_slams)
	stat("recover_seen", recover_seen)
	stat("crushes", crushes)
	stat("crush_taken", crush_taken)
	stat("beaten_down", beaten_down)
	stat("rested", rested)
	stat("skipped", skipped)
	if summoned == 0 or skipped > 0:
		return
	if kind_seen != "brute":
		fail("our brute came over the wire as %s" % (kind_seen if kind_seen != "" else "nothing"))
	if dodged_slams == 0:
		fail("never dodged a brute's slam")
	if crushes == 0:
		fail("the brute never crushed our guard")
	elif not beaten_down:
		fail("the crushed guard was never beaten down")
	var want := roundi(Gloam.grab_damage("brute") * (1.0 - Gloam.CRUSH_SHARE))
	if crushes > 0 and absi(crush_taken - want) > 1:
		fail("the crushed guard let %d through, not about %d" % [crush_taken, want])
