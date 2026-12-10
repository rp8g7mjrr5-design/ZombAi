extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the riposte): one bot per run (the one named *_7, in long runs only),
## once, after gameplay_overreach is done with it, between two of gameplay_gather_v3's gathers
## and when nothing else has borrowed it (bot meta "wildlife_stalking"), stands and:
##   1. "/gloam": a walker bound to us rises and comes for us;
##   2. raises the guard PARRY_LEAD before a grab closes (as gameplay_gloam does), up to TRIES
##      grabs, until s2c_block names the blow a "parry";
##   3. lowers the guard, steps in if the parry rocked it out of reach, and throws one
##      haymaker while it reels (with whatever is in hand, s2c_swing says what): s2c_gloam_hits
##      must name it;
##   4. "/gloam status": the walker must be down to about 30 - that heavy x Gloam.RIPOSTE
##      (17 bare-handed), not what a plain haymaker leaves (21);
##   5. "/gloam rest".
## No parry in TRIES grabs (a 0.25 s window over a 5 Hz wire), a whiff, or a login too short is
## counted, not failed.

const MY_SUFFIX := "_7"
const LONG_RUN := 120.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const PARRY_LEAD := 0.14
const TRIES := 4
const IN_REACH := 1.6 ## step in until the wire shows it this close (fists reach 1.4 to its edge, 0.45)
const STEP_LIMIT := 0.6

enum Step { WAIT, SUMMON, PARRY, PUNISH, STATUS, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _seen := Vector2.INF
var _raise_at := -1.0
var _raised := false
var _in_windup := false
var _punish_from := -1.0
var _swing_at := -1.0
var summoned := 0
var tries := 0
var parries := 0
var swings := 0
var landed := 0
var whiffs := 0
var hp_after := -1
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1 ## the slot we put away for the fight, to take back after
var weapon := "" ## what our riposte was swung with (s2c_swing): the bar may hold a tool
var ripostes := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.block_changed.connect(_on_block)
	net.swing_landed.connect(_on_landed)
	net.gloam_struck.connect(_on_struck)
	net.attack_refused.connect(_on_refused)
	net.swing_begun.connect(_on_swing)
	net.hands_changed.connect(func(_slots: PackedStringArray, held: int): _held = held)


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
		if b.name in ["gameplay_rescue", "gameplay_overreach"] and int(b._step) != int(b.Step.DONE):
			return false
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


func _release(next: Step) -> void:
	if _put_away >= 0:
		bot.send_play("c2s_hand", [_put_away])
		_put_away = -1
	if _raised:
		bot.send_play("c2s_block", [false])
		_raised = false
	_step = next
	_sent_at = -1.0
	bot.move = Vector2.ZERO
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.SUMMON or _sent_at >= 0.0:
		bot.yaw = _face
		if _step != Step.PUNISH:
			bot.move = Vector2.ZERO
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
				if _held >= 0: # the fight is bare-handed: put the tool away, take it back after
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.PARRY:
			if _raise_at >= 0.0 and not _raised and bot.elapsed >= _raise_at:
				_raised = true
				tries += 1
				bot.send_play("c2s_block", [true])
		Step.PUNISH:
			if _swing_at >= 0.0:
				if bot.elapsed - _swing_at > 2.0:
					whiffs += 1 # no answer we could read: counted
					_rest()
				return
			var me := Vector2(bot.my_pos.x, bot.my_pos.z)
			if _seen.is_finite() and _seen.distance_to(me) > IN_REACH and bot.elapsed - _punish_from < STEP_LIMIT:
				bot.move = (_seen - me).normalized()
				return
			bot.move = Vector2.ZERO
			if _seen.is_finite():
				var d := _seen - me
				_face = atan2(d.x, d.y)
			bot.yaw = _face
			_swing_at = bot.elapsed
			swings += 1
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.STATUS, Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer in step %s" % Step.keys()[_step])
				_release(Step.DONE)


func _rest() -> void:
	if _raised:
		bot.send_play("c2s_block", [false])
		_raised = false
	bot.move = Vector2.ZERO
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
			if text.begins_with("A Zombai rises"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_sent_at = -1.0
				_step = Step.PARRY
		Step.STATUS:
			if text.begins_with("Zombai %d:" % _walker):
				var cut := text.substr(text.find(":") + 2)
				hp_after = int(cut.substr(0, cut.find("/")))
				var hit := Weapons.damage(weapon if weapon != "" else Weapons.FISTS, "heavy")
				var plain := roundi(maxf(Gloam.max_hp("walker") - hit, 0.0))
				var want := roundi(maxf(Gloam.max_hp("walker") - hit * Gloam.RIPOSTE, 0.0))
				if hp_after > want + 1:
					fail("a %s haymaker on walker %d reeling from our parry left it %d/30: no riposte (want %d, a plain one leaves %d)" % [weapon, _walker, hp_after, want, plain])
				else:
					ripostes += 1
				_rest()
			elif text.begins_with("Your walker"):
				ripostes += 1 # down in one: the plain blow would have left it standing (checked below)
				hp_after = 0
				if Weapons.damage(weapon if weapon != "" else Weapons.FISTS, "heavy") >= Gloam.max_hp("walker"):
					ripostes -= 1 # that weapon fells it in one anyway: proves nothing
				_rest()
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.PARRY, Step.PUNISH]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		_seen = Vector2(float(w.x), float(w.z))
		if _step != Step.PARRY:
			continue
		var d := _seen - Vector2(bot.my_pos.x, bot.my_pos.z)
		if d.length() > 0.2:
			_face = atan2(d.x, d.y)
		var grabbing := str(w.state) == "grab"
		if grabbing and not _in_windup and float(w.windup_left) > PARRY_LEAD + 0.05:
			_raise_at = bot.elapsed + float(w.windup_left) - PARRY_LEAD
		if not grabbing and _in_windup and _raised:
			# The grab closed and it wasn't a parry (s2c_block would have said): lower, try again.
			bot.send_play("c2s_block", [false])
			_raised = false
			_raise_at = -1.0
			if tries >= TRIES:
				skipped += 1
				_rest()
		_in_windup = grabbing


func _on_block(peer: int, _raised_now: bool, _blocked: float, reason: String) -> void:
	if peer != bot.my_id or _step != Step.PARRY or reason != "parry":
		return
	parries += 1
	bot.send_play("c2s_block", [false])
	_raised = false
	_step = Step.PUNISH
	_punish_from = bot.elapsed
	_swing_at = -1.0


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.PUNISH or _swing_at < 0.0 or kind != "heavy":
		return
	# A whiff answers with s2c_swing_hits alone; a hit is followed by s2c_gloam_hits.
	get_tree_timer(0.4, func():
		if _step == Step.PUNISH and _swing_at >= 0.0:
			whiffs += 1
			_rest())


func get_tree_timer(seconds: float, then: Callable) -> void:
	bot.get_tree().create_timer(seconds).timeout.connect(then)


func _on_struck(peer: int, kind: String, walker_ids: Array, _downed: Array) -> void:
	if peer != bot.my_id or _step != Step.PUNISH or kind != "heavy":
		return
	for i in walker_ids:
		if int(i) == _walker:
			landed += 1
			_swing_at = -1.0
			_step = Step.STATUS
			_send("/gloam status")
			return


func _on_swing(peer: int, w: String, kind: String, _seconds: float) -> void:
	if peer == bot.my_id and _step == Step.PUNISH and kind == "heavy":
		weapon = w


func _on_refused(_kind: String, reason: String) -> void:
	if _step != Step.PUNISH or _swing_at < 0.0:
		return
	_swing_at = -1.0
	if not reason in ["busy", "tired", "winded"]:
		fail("our riposte was refused: %s" % reason)
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("tries", tries)
	stat("parries", parries)
	stat("swings", swings)
	stat("landed", landed)
	stat("whiffs", whiffs)
	stat("hp_after", hp_after)
	stat("weapon", weapon)
	stat("ripostes", ripostes)
	stat("rested", rested)
	stat("skipped", skipped)
