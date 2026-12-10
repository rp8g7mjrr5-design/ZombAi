extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, floored): one bot per run (the one named *_1, in long runs only),
## once, after the reconnect, when gameplay_follow_through is done with it and between two of
## gameplay_gather_v3's gathers, borrows itself (bot meta "wildlife_stalking"), puts any tool
## away, stands still and:
##   1. "/gloam buried": a brute rises in reach with its fists in the dirt (Server.BURIED_RIG_SECONDS,
##      as after a late dodge of its slam: Gloam.BRUTE_BURIED);
##   2. two bare-handed haymakers at it, the second sent once s2c_gloam_hits named the first;
##   3. after the second, the wire must show it over ("trip"), down for the finish, and the
##      client's ZombaiView (fed the same wire and hits, told it was buried as the client is
##      after a close call) must have floored it on the second blow's frame;
##   4. a third haymaker once the second swing is over, on it lying there: the finish, which the
##      client's view must call grounded, so it lands with HitFeel's "over" feel (feel_for);
##   5. "/gloam rest".
## A refused swing, a whiff, or a login too short, is counted, not failed.

const MY_SUFFIX := "_1"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := 1.2 ## seconds from the second blow for the wire to show it over

enum Step { WAIT, SUMMON, SWING, WATCH, FINISH, REST, DONE }

var _me := false
var _view := ZombaiView.new() ## the client's read of it
var _shown := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _swing_at := -1.0
var _last_swing := -1.0 ## when we sent our last haymaker
var _mark := false ## mark it buried in the view once the view has it
var _swing_due := 0.0 ## the second waits for the first swing to finish (the server says "busy" before)
var _hits := 0 ## our haymakers on it so far
var _struck_at := -1.0
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1
var summoned := 0
var swings := 0
var struck := 0
var floored := 0
var finishes := 0 ## finishing blows that landed with the "over" feel
var finish_missed := 0 ## a finish refused, whiffed or unanswered: counted
var shown := 0 ## the client view floored it on the frame too
var unseen := 0 ## the view didn't have it yet at the first blow: counted
var whiffs := 0
var refused := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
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
		if b.name in ["gameplay_follow_through", "gameplay_kick", "gameplay_buried", "gameplay_detour"] and int(b._step) != int(b.Step.DONE):
			return false
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


func _release(next: Step) -> void:
	if _put_away >= 0:
		bot.send_play("c2s_hand", [_put_away])
		_put_away = -1
	_step = next
	_sent_at = -1.0
	bot.move = Vector2.ZERO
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
				if _held >= 0: # bare hands, the same two haymakers every run
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam buried")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam buried")
				_release(Step.DONE)
		Step.SWING:
			if _swing_at < 0.0:
				if bot.elapsed < _swing_due:
					return
				_swing_at = bot.elapsed
				_last_swing = _swing_at
				swings += 1
				bot.send_play("c2s_attack", ["heavy", _face])
			elif bot.elapsed - _swing_at > 2.5:
				whiffs += 1 # no answer we could read: counted
				_rest()
		Step.FINISH:
			if _swing_at < 0.0:
				if bot.elapsed < _swing_due:
					return
				_swing_at = bot.elapsed
				swings += 1
				bot.send_play("c2s_attack", ["heavy", _face])
			elif bot.elapsed - _swing_at > 2.5:
				finish_missed += 1
				_rest()
		Step.WATCH:
			if bot.elapsed - _struck_at > WATCH:
				fail("two haymakers on brute %d, its fists still buried, didn't floor it" % _walker)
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
	if _step == Step.SUMMON and text.begins_with("A brute rises") and text.contains("fists in the dirt"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_swing_at = -1.0
		_swing_due = 0.0
		_hits = 0
		_shown = false
		_step = Step.SWING
		_mark = true # as the client does after a close call on its slam
	elif _step == Step.REST:
		if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or _swing_at < 0.0 or kind != "heavy":
		return
	# A whiff answers with s2c_swing_hits alone; a hit is followed by s2c_gloam_hits.
	var swing := _swing_at
	bot.get_tree().create_timer(0.4).timeout.connect(func():
		if _step == Step.SWING and _swing_at == swing:
			whiffs += 1
			_rest())


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer == bot.my_id and _step == Step.FINISH and kind == "heavy" and walker_ids.has(_walker):
		var lying: float = bot.elapsed - _struck_at
		if HitFeel.feel_for(kind, _view.grounded(_walker, bot.elapsed)) == "over":
			finishes += 1
		elif lying >= Gloam.TRIP_FALL * 0.6 + 0.1 and lying < Gloam.TRIP_FALL + Gloam.TRIP_LIE:
			fail("our finish on floored brute %d, %.2f s after it went over, didn't land with the heavy feel" % [_walker, lying])
		else:
			finish_missed += 1
		_rest()
		return
	if peer != bot.my_id or _step != Step.SWING or kind != "heavy" or not walker_ids.has(_walker):
		return
	struck += 1
	_hits += 1
	if _mark:
		unseen += 1 # no wire about it yet: the view can't know it was buried
		_mark = false
	_view.struck(kind, walker_ids, downed, bot.elapsed)
	_shown = _view.state(_walker) == "trip"
	if downed.has(_walker):
		fail("bare haymakers put brute %d down outright" % _walker)
		_rest()
		return
	if _hits < 2:
		# The second goes once the first swing is over (Weapons.swing_seconds), plus a little for the wire.
		_swing_due = _swing_at + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.15
		_swing_at = -1.0
		return
	_struck_at = bot.elapsed
	_step = Step.WATCH


func _on_refused(_kind: String, _reason: String) -> void:
	if _step == Step.FINISH:
		finish_missed += 1
		_rest()
		return
	if _step != Step.SWING:
		return
	refused += 1 # winded, tired, or the second sent while the first was still swinging: counted
	_rest()


func _on_gloam(entries: PackedFloat32Array) -> void:
	_view.feed(entries, bot.elapsed)
	if _mark and _view.has(_walker):
		_view.mark_buried(_walker, bot.elapsed)
		_mark = false
	if _walker < 0 or _step != Step.WATCH:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) == _walker and str(w.state) == "trip":
			floored += 1
			if _shown:
				shown += 1
			elif unseen == 0:
				fail("brute %d was floored but the client's view didn't show it on the blow" % _walker)
			# The finish: once the second swing is over (the server says "busy" before).
			_step = Step.FINISH
			_swing_at = -1.0
			_swing_due = _last_swing + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.15
			return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("swings", swings)
	stat("struck", struck)
	stat("floored", floored)
	stat("finishes", finishes)
	stat("finish_missed", finish_missed)
	stat("shown", shown)
	stat("unseen", unseen)
	stat("whiffs", whiffs)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
