extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the rescue): one bot per run (the one named *_7, in long runs only),
## once, after the reconnect, between two of gameplay_gather_v3's gathers and when nothing else
## has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam rescue": a walker bound to us rises in reach with its arms already up for
##      someone else ("A Zombai rises 1 m in front of you, reaching for someone else (walker N).");
##   2. once s2c_gloam shows it winding up (state "grab"), throws a haymaker at it with whatever
##      is in hand (s2c_swing says what: bare hands' 9 is under a walker's poise, so on a grab
##      aimed at us it would only jolt; a tool over the poise breaks any grab and is counted as
##      `armed`, the rescue untested);
##   3. s2c_gloam must show it reel (state "stagger") within REEL_WITHIN of the blow landing:
##      pulled off the friend;
##   4. "/gloam rest" lays it to rest.
## A login too short, or a haymaker refused for stamina, is counted, not failed. So is a walker
## someone else struck first, or that we struck with anything but our haymaker, before our
## haymaker landed (s2c_gloam_hits names it): a blow from us turns it on us (Gloam.strike), so
## its grab is no longer on someone else and poise rightly holds. That is `meddled`, not a failure.
## Every check waits for a wire that shows the arms up with time left for the haymaker to land.

const MY_SUFFIX := "_7"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 6.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const REEL_WITHIN := 1.0 ## from s2c_gloam_hits naming it to the wire showing the stagger
const SWING_TIMEOUT := 2.5
const SWING_MARGIN := 0.35 ## seconds over our haymaker's windup the walker's must still have

enum Step { WAIT, SUMMON, SWING, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _seen := Vector2.INF
var _seen_state := ""
var _swing_at := -1.0
var _landed_at := -1.0
var _whiff_at := -1.0 ## our haymaker's s2c_swing_hits came; s2c_gloam_hits naming our walker should follow
var whiffs := 0
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1 ## the slot we put away for the fight, to take back after
var weapon := "" ## what our haymaker was swung with (s2c_swing): the bar may hold a tool
var armed := 0 ## swung with something over a walker's poise: it breaks any grab, so no rescue was tested
var summoned := 0
var windup_seen := false
var swings := 0
var landed := 0
var rescued := 0
var skipped := 0
var rested := 0
var meddled := 0
var late := 0
var _meddled := false ## a blow other than our haymaker struck our walker before it landed
var _windup_left := -1.0 ## the last wire's windup_left for our walker
var _windup_seen_at := -1.0 ## when that wire came
var _before_state := "" ## the last wire's state before our haymaker landed
var _before_windup := -1.0
var _wire_after := 0 ## wires showing our walker after our haymaker landed


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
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
		_next_at = bot.elapsed + LOGIN_SETTLE


func _gather_ok() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3":
			return b.ready_to_lend()
	return true


func _release(next: Step) -> void:
	if _put_away >= 0:
		bot.send_play("c2s_hand", [_put_away])
		_put_away = -1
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
				if bot.get_meta("wildlife_stalking", false) or not _gather_ok() or not vitals_done() or not clear_of_fires():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				_face = bot.yaw
				heal_for_fight()
				if _held >= 0: # the fight is bare-handed: put the tool away, take it back after
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam rescue")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rescue")
				_release(Step.DONE)
		Step.SWING:
			if _swing_at >= 0.0:
				if _whiff_at >= 0.0 and bot.elapsed - _whiff_at > 0.4:
					# It landed on nothing (the walker shuffled as it rose): swing again while its arms are up.
					whiffs += 1
					_swing_at = -1.0
					_whiff_at = -1.0
					if whiffs >= 3:
						fail("three haymakers at walker %d (on the wire %.1f m off) all missed" % [_walker, _seen.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z))])
						_rest()
					return
				if bot.elapsed - _swing_at > SWING_TIMEOUT:
					fail("our haymaker at walker %d never landed" % _walker)
					_rest()
				return
			if not windup_seen or bot.elapsed < _next_at:
				return
			if _seen_state != "grab" or _windup_left - (bot.elapsed - _windup_seen_at) < swing_needs():
				if _seen_state != "grab" or bot.elapsed - _windup_seen_at > 1.0:
					late += 1 # its grab closed (or the wire went quiet) before we could swing in time
					skipped += 1
					_rest()
				return # (too little windup left for our haymaker to land in it: wait for it to close)
			if _seen.is_finite():
				var d := _seen - Vector2(bot.my_pos.x, bot.my_pos.z)
				if d.length() > 0.2:
					_face = atan2(d.x, d.y)
			bot.yaw = _face
			_swing_at = bot.elapsed
			_whiff_at = -1.0
			swings += 1
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.WATCH:
			if bot.elapsed - _landed_at > REEL_WITHIN:
				if _meddled:
					meddled += 1 # another blow turned it on us first: poise rightly held
				else:
					fail("a %s haymaker landed on walker %d reaching for someone else, but it never reeled (still %s; before the blow %s with %.2f s of windup left, %d wires after)" \
						% [weapon, _walker, _seen_state, _before_state, _before_windup, _wire_after])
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
	match _step:
		Step.SUMMON:
			if text.begins_with("A Zombai rises") and text.contains("someone else"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_sent_at = -1.0
				_swing_at = -1.0
				_step = Step.SWING
			elif text.begins_with("A "):
				fail("/gloam rescue answered: %s" % text)
				_release(Step.DONE)
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.SWING, Step.WATCH]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		_seen = Vector2(float(w.x), float(w.z))
		_seen_state = str(w.state)
		_windup_left = float(w.windup_left)
		_windup_seen_at = bot.elapsed
		if _step == Step.SWING:
			_before_state = _seen_state
			_before_windup = _windup_left
		else:
			_wire_after += 1
		if _step == Step.SWING and _seen_state == "grab" and float(w.windup_left) > 0.6:
			windup_seen = true
		if _step == Step.WATCH and _seen_state == "stagger":
			if Weapons.damage(weapon if weapon != "" else Weapons.FISTS, "heavy") >= Gloam.poise("walker"):
				armed += 1
			else:
				rescued += 1
			_rest()


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or _swing_at < 0.0 or kind != "heavy":
		return
	_whiff_at = bot.elapsed


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if _step == Step.SWING and _names(walker_ids) and (peer != bot.my_id or kind != "heavy" or _swing_at < 0.0):
		_meddled = true # not our haymaker: someone else's blow, or one of ours we didn't throw here
		return
	if peer != bot.my_id or _step != Step.SWING or _swing_at < 0.0 or kind != "heavy" or not _names(walker_ids):
		return
	if _names(downed):
		fail("one bare-handed haymaker put walker %d down" % _walker)
		_release(Step.DONE)
		return
	landed += 1
	_landed_at = bot.elapsed
	_step = Step.WATCH


## Seconds of windup the walker must have left when we swing: our heavy blow's windup, the
## round trip, and a margin, so it lands while the arms are still up.
func swing_needs() -> float:
	return needs_for(Weapons.hit_at(Weapons.FISTS, "heavy"))


static func needs_for(hit_at: float) -> float:
	return hit_at + SWING_MARGIN


func _names(ids: Array) -> bool:
	for i in ids:
		if int(i) == _walker:
			return true
	return false


func _on_swing(peer: int, w: String, kind: String, _seconds: float) -> void:
	if peer == bot.my_id and _step == Step.SWING and kind == "heavy":
		weapon = w


func _on_refused(_kind: String, reason: String) -> void:
	if _step != Step.SWING or _swing_at < 0.0:
		return
	_swing_at = -1.0
	if reason in ["busy", "tired", "winded"]:
		_next_at = bot.elapsed + 0.4
	else:
		fail("our haymaker was refused: %s" % reason)
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("windup_seen", windup_seen)
	stat("swings", swings)
	stat("landed", landed)
	stat("whiffs", whiffs)
	stat("rescued", rescued)
	stat("weapon", weapon)
	stat("armed", armed)
	stat("rested", rested)
	stat("meddled", meddled)
	stat("late", late)
	stat("skipped", skipped)
	if summoned > 0 and skipped == 0 and not windup_seen:
		fail("walker %d never showed its arms up on the wire" % _walker)
