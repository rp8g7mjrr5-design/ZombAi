extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, flank): one bot per run (the one named *_6, in long runs only),
## once, after the reconnect, between two of gameplay_gather_v3's gathers and when nothing else
## has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam flank": two walkers rise in line in front of us, one behind the other, and come
##      for us as free ones do (Gloam.FLANK_ANGLE);
##   2. watches s2c_gloam: once both are within CLOSE of us, their bearings from us must be at
##      least SPREAD apart: the second came round to a flank instead of queueing behind the first;
##   3. at the rise we turn our back on them: the first to come within ZombaiFigures.BACK_NEAR
##      behind us must cue its groan (ZombaiFigures.back_cue, fed the wire): you hear it get there;
##   4. "/gloam rest" lays both to rest.
## If they never both close in within WATCH (a hill or a wall in the way), it is counted, not failed.

const MY_SUFFIX := "_6"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := 9.0 ## from the rise: a walk of about 10 m in at a walker's pace, and room
const CLOSE := 3.5
const SPREAD := deg_to_rad(30.0)

enum Step { WAIT, SUMMON, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _risen_at := -1.0
var _first := -1
var _second := -1
var _face := 0.0
var summoned := 0
var spread_deg := -1 ## the widest the two were apart round us once both were close
var flanked := 0
var queued := 0 ## both close, never SPREAD apart: a fail
var too_far := 0
var back_cues := 0 ## ZombaiFigures.back_cue fired for one of them coming up behind us
var _backs := {} ## walker id -> the cue's own state (ZombaiFigures.back_cue)
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)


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
		_next_at = bot.elapsed + 3.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and bot.have_pos and clear_of_fires()


func _release(next: Step) -> void:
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
				_send("/gloam flank")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam flank")
				_release(Step.DONE)
		Step.WATCH:
			if bot.elapsed - _risen_at > WATCH:
				if spread_deg < 0:
					too_far += 1
				elif back_cues == 0:
					fail("walkers %d and %d closed in behind us and neither cued its groan" % [_first, _second])
				elif flanked == 0:
					queued += 1
					fail("walkers %d and %d came at us in a queue (at most %d deg apart round us)" % [_first, _second, spread_deg])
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
	if _step == Step.SUMMON and text.begins_with("Two Zombai rise"):
		var ids := text.substr(text.rfind("(") + 1).trim_suffix(").").replace("walker ", "").split(", ")
		_first = int(ids[0])
		_second = int(ids[1])
		summoned += 1
		_sent_at = -1.0
		_risen_at = bot.elapsed
		_backs = {}
		_face = wrapf(_face + PI, -PI, PI) # our back to them: they come up behind us
		_step = Step.WATCH
	elif _step == Step.REST:
		if text.contains("%d crumbles" % _first) or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _step != Step.WATCH or not bot.have_pos:
		return
	var at := {}
	var fwd := Vector3(sin(_face), 0.0, cos(_face))
	for w in Gloam.from_wire(entries):
		if int(w.id) in [_first, _second]:
			at[int(w.id)] = Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z)
			if not _backs.has(int(w.id)):
				_backs[int(w.id)] = {}
			var back := ZombaiFigures.at_your_back(Vector3(float(w.x), 0.0, float(w.z)), bot.my_pos, fwd)
			if ZombaiFigures.back_cue(_backs[int(w.id)], back, str(w.state), bot.elapsed):
				back_cues += 1
	if at.size() < 2 or (at[_first] as Vector2).length() > CLOSE or (at[_second] as Vector2).length() > CLOSE:
		return
	var apart := absf((at[_first] as Vector2).angle_to(at[_second]))
	spread_deg = maxi(spread_deg, roundi(rad_to_deg(apart)))
	if apart >= SPREAD and flanked == 0:
		flanked += 1
	if flanked > 0 and back_cues > 0:
		# Seen what we came for: lay them to rest before two sets of hands knock us down (a
		# knock-down moves us, and the wildlife check would read the move as a desync).
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("spread_deg", spread_deg)
	stat("flanked", flanked)
	stat("queued", queued)
	stat("too_far", too_far)
	stat("back_cues", back_cues)
	stat("rested", rested)
	stat("skipped", skipped)
