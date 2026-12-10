extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, tumbled): one bot per run (the one named *_4, in long runs only),
## once, after gameplay_cowed is done with it, between two of gameplay_gather_v3's gathers and
## when nothing else has borrowed it (bot meta "wildlife_stalking"), stands and:
##   1. "/gloam sprinter": a sprinter bound to us rises and runs in;
##   2. raises the guard PARRY_LEAD before its swipe lands (the wire's windup_left), up to TRIES
##      swipes, lowering it again after each;
##   3. once s2c_block names a blow a "parry", s2c_gloam must show the sprinter on the ground
##      (state "trip") within TRIP_WITHIN: thrown off its feet, not just reeling;
##   4. "/gloam rest".
## A sprinter's swipe winds up in 0.45 s, read over a 5 Hz wire: no parry in TRIES swipes is
## counted, not failed.

const MY_SUFFIX := "_4"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const PARRY_LEAD := 0.14
const TRIES := 5
const TRIP_WITHIN := 0.8
const HUNT_LIMIT := 20.0

enum Step { WAIT, SUMMON, PARRY, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _raise_at := -1.0
var _raised := false
var _in_windup := false
var _risen_at := -1.0
var _parried_at := -1.0
var summoned := 0
var tries := 0
var parries := 0
var tumbled := 0
var reeled_only := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.block_changed.connect(_on_block)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.SUMMON
		_sent_at = -1.0
		_next_at = bot.elapsed + 2.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_cowed" and int(b._step) != int(b.Step.DONE):
			return false
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


func _lower() -> void:
	if _raised:
		bot.send_play("c2s_block", [false])
		_raised = false


func _release(next: Step) -> void:
	_lower()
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
				if not _ready_to_go():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				_face = bot.yaw
				heal_for_fight()
				_send("/gloam sprinter")
			elif _timed_out():
				fail("no answer to /gloam sprinter")
				_release(Step.DONE)
		Step.PARRY:
			if _raise_at >= 0.0 and not _raised and bot.elapsed >= _raise_at:
				_raised = true
				tries += 1
				bot.send_play("c2s_block", [true])
			if tries >= TRIES and not _raised or bot.elapsed - _risen_at > HUNT_LIMIT:
				skipped += 1 # never caught a swipe in the window: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _parried_at > TRIP_WITHIN:
				reeled_only += 1
				fail("we parried sprinter %d's swipe but the wire never showed it off its feet" % _walker)
				_rest()
		Step.REST:
			if _timed_out():
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _timed_out() -> bool:
	return _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT


func _rest() -> void:
	_lower()
	_step = Step.REST
	_send("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	match _step:
		Step.SUMMON:
			if text.begins_with("A sprinter rises"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_step = Step.PARRY
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.PARRY, Step.WATCH]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		var at := Vector2(float(w.x), float(w.z))
		var d := at - Vector2(bot.my_pos.x, bot.my_pos.z)
		if d.length() > 0.2:
			_face = atan2(d.x, d.y)
		var state := str(w.state)
		if _step == Step.WATCH:
			if state == "trip":
				tumbled += 1
				_rest()
			return
		var winding := state == "grab"
		if winding and not _in_windup and _raise_at < 0.0:
			_raise_at = bot.elapsed + maxf(float(w.windup_left) - PARRY_LEAD, 0.0)
		if not winding and _in_windup:
			# The swipe came and went without a parry: lower and wait for the next one.
			_lower()
			_raise_at = -1.0
		_in_windup = winding


func _on_block(peer: int, _raised_now: bool, _blocked: float, reason: String) -> void:
	if peer != bot.my_id or _step != Step.PARRY or reason != "parry":
		return
	parries += 1
	_parried_at = bot.elapsed
	_lower()
	_step = Step.WATCH


func on_finish() -> void:
	stat("summoned", summoned)
	stat("tries", tries)
	stat("parries", parries)
	stat("tumbled", tumbled)
	stat("reeled_only", reeled_only)
	stat("rested", rested)
	stat("skipped", skipped)
