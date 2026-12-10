extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, they falter): one bot per run (the one named *_3, in long runs only),
## once, after the reconnect and after gameplay_gloam is done with it, between two of
## gameplay_gather_v3's gathers and when nothing else
## has borrowed it (bot meta "wildlife_stalking"), puts any tool away, stands still and:
##   1. "/gloam falter": a walker rises in reach on its last legs, reeling, and a second comes
##      on behind it (Server.FALTER_RIG_GAP);
##   2. one bare-handed haymaker: s2c_gloam_hits must name the first as down;
##   3. within Gloam.FALTER_SECONDS (plus the wire's slack) the wire must show the second
##      reeling ("stagger"): it flinched as the first fell;
##      and the client's read of the same wire (ZombaiView, ZombaiFigures.falters) must give
##      it the falter's grunt: it reels with no blow of ours on it;
##   4. "/gloam rest" lays the second to rest.
## A refused or missed haymaker, or a login too short, is counted, not failed.

const MY_SUFFIX := "_3"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := Gloam.FALTER_SECONDS + 0.6 ## from the down: the wire is 5 Hz, and room for the round trip

enum Step { WAIT, SUMMON, SWING, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _first := -1
var _second := -1
var _face := 0.0
var _swing_at := -1.0
var _down_at := -1.0
var _held := -1
var _put_away := -1
var _view := ZombaiView.new()
var _was := "" ## the second's state on the last wire, as the client last read it
var summoned := 0
var grunts := 0 ## the client would grunt for the second's falter
var swings := 0
var downs := 0
var faltered := 0
var missed := 0 ## the haymaker didn't put the first down (a whiff, or it came round): counted
var refused := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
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
		_next_at = bot.elapsed + 4.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
		# gameplay_gloam (bot _3 too) needs the first walker down in a login to be its own: the
		# first always leaves cloth, and it checks for it. Go once it is done.
		if b.name == "gameplay_gloam" and int(b._step) != int(b.Step.DONE):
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
				if _held >= 0: # bare hands, as the rig's reach is set for them
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam falter")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam falter")
				_release(Step.DONE)
		Step.SWING:
			if _swing_at < 0.0:
				_swing_at = bot.elapsed
				swings += 1
				bot.send_play("c2s_attack", ["heavy", _face])
			elif bot.elapsed - _swing_at > Weapons.swing_seconds(Weapons.FISTS, "heavy") + 1.5:
				missed += 1 # no hit came back: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _down_at > WATCH:
				fail("walker %d went down to our haymaker and walker %d behind it never faltered" % [_first, _second])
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
	if _step == Step.SUMMON and text.begins_with("A Zombai rises") and text.contains("last legs"):
		var ids := text.substr(text.rfind("(") + 1).trim_suffix(").").replace("walker ", "").split(", ")
		_first = int(ids[0])
		_second = int(ids[1])
		summoned += 1
		_sent_at = -1.0
		_swing_at = -1.0
		_step = Step.SWING
	elif _step == Step.REST:
		# The first is down, so "/gloam rest" answers for the second (the partner) with
		# "Your walker N is down." or "No walker ...", or the first's own line if it stood.
		if text.contains("crumbles") or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or kind != "heavy" or not walker_ids.has(_first):
		return
	if not downed.has(_first):
		missed += 1
		_rest()
		return
	downs += 1
	_down_at = bot.elapsed
	_step = Step.WATCH


func _on_refused(_kind: String, _reason: String) -> void:
	if _step != Step.SWING:
		return
	refused += 1
	_rest()


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _second < 0 or not _step in [Step.SWING, Step.WATCH]:
		return
	_view.feed(entries, bot.elapsed)
	var st := _view.state(_second)
	# (The wire can show the reel before s2c_gloam_hits names the down: read it in either step.)
	if ZombaiFigures.falters(_was, st, _view.since_flinch(_second, bot.elapsed)):
		grunts += 1
	_was = st
	if _step == Step.WATCH and st == "stagger":
		if grunts == 0:
			fail("walker %d faltered but the client wouldn't grunt" % _second)
		faltered += 1
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("swings", swings)
	stat("downs", downs)
	stat("faltered", faltered)
	stat("grunts", grunts)
	stat("missed", missed)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
