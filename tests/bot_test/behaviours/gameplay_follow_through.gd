extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, followed through): one bot per run (the one named *_1, in long runs
## only), once, after the reconnect, when gameplay_kick is done with it and between two of
## gameplay_gather_v3's gathers, borrows itself (bot meta "wildlife_stalking"), puts any tool
## away, stands still and:
##   1. "/gloam reel": a walker rises in reach, already reeling from a haymaker
##      (Server.REEL_RIG_SECONDS, inside Gloam.FOLLOW_UP);
##   2. one bare-handed haymaker at it: s2c_gloam_hits must name it;
##   3. the wire must then show it over ("trip"), down for the finish, and the client's
##      ZombaiView (fed the same wire and hits) must have shown it go over on the blow's frame;
##   4. "/gloam rest".
## A refused swing, a whiff, or a login too short, is counted, not failed.

const MY_SUFFIX := "_1"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := 1.2 ## seconds from the blow for the wire to show it over

enum Step { WAIT, SUMMON, SWING, WATCH, REST, DONE }

var _me := false
var _view := ZombaiView.new() ## the client's read: it must put the walker over on the blow
var _shown := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _swing_at := -1.0
var _struck_at := -1.0
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1
var summoned := 0
var swings := 0
var struck := 0
var felled := 0
var shown := 0 ## follow-throughs the client showed on the frame
var heavier := 0 ## and caught with HitFeel's longer "over" hit-stop
var unseen := 0 ## the walker wasn't in the client's view yet when the blow landed: counted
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
		if b.name in ["gameplay_kick", "gameplay_buried", "gameplay_detour"] and int(b._step) != int(b.Step.DONE):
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
				if _held >= 0: # bare hands: a weapon's haymaker might fell it outright
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam reel")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam reel")
				_release(Step.DONE)
		Step.SWING:
			if _swing_at < 0.0:
				_swing_at = bot.elapsed
				swings += 1
				bot.send_play("c2s_attack", ["heavy", _face])
			elif bot.elapsed - _swing_at > 2.5:
				whiffs += 1 # no answer we could read: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _struck_at > WATCH:
				fail("our haymaker on walker %d, still reeling, didn't put it over" % _walker)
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
	if _step == Step.SUMMON and text.begins_with("A Zombai rises") and text.contains("reeling"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_swing_at = -1.0
		_step = Step.SWING
	elif _step == Step.REST:
		if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or _swing_at < 0.0 or kind != "heavy":
		return
	# A whiff answers with s2c_swing_hits alone; a hit is followed by s2c_gloam_hits.
	bot.get_tree().create_timer(0.4).timeout.connect(func():
		if _step == Step.SWING:
			whiffs += 1
			_rest())


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or kind != "heavy" or not walker_ids.has(_walker):
		return
	struck += 1
	if not _view.has(_walker):
		unseen += 1
	if _view.follows_through(_walker, bot.elapsed) and HitFeel.stop_seconds("over") > HitFeel.stop_seconds(kind):
		heavier += 1
	_view.struck(kind, walker_ids, downed, bot.elapsed)
	_shown = _view.state(_walker) == "trip"
	if downed.has(_walker):
		fail("one bare haymaker put walker %d down" % _walker)
		_rest()
		return
	_struck_at = bot.elapsed
	_step = Step.WATCH


func _on_refused(_kind: String, _reason: String) -> void:
	if _step != Step.SWING:
		return
	refused += 1 # winded or tired from the run before: counted
	_rest()


func _on_gloam(entries: PackedFloat32Array) -> void:
	_view.feed(entries, bot.elapsed)
	if _walker < 0 or _step != Step.WATCH:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) == _walker and str(w.state) == "trip":
			felled += 1
			if _shown:
				shown += 1
				if heavier == 0:
					fail("walker %d went over without the longer hit-stop" % _walker)
			elif unseen == 0:
				fail("walker %d went over but the client's view didn't show it on the blow" % _walker)
			_rest()
			return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("swings", swings)
	stat("struck", struck)
	stat("felled", felled)
	stat("shown", shown)
	stat("heavier", heavier)
	stat("unseen", unseen)
	stat("whiffs", whiffs)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
