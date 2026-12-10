extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the quake): one bot per run (the one named *_5, in long runs only),
## once, after the reconnect, between two of gameplay_gather_v3's gathers and when nothing else
## has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam quake": a brute rises in reach with its slam on us winding up, and a walker
##      stands reeling just behind us, where the brute's fists will land;
##   2. from the wire's windup_left, a sideways dodge timed to land inside Dodge.CLOSE_CALL;
##   3. if the wire then shows the brute in "recover" (the slam met earth), it must show the
##      walker go down ("trip") before its fists come up (it lies buried, KINDS.brute.recover + BRUTE_BURIED): the ground threw it (Gloam.QUAKE_AT);
##      and the client's read of it (ZombaiFigures.quake_threw, from the brute's wire spot and
##      facing) must place the throw under its fists: the quake's thump plays;
##   4. "/gloam rest".
## A dodge the wire put out of the window (no overreach), or a login too short, is counted, not failed.

const MY_SUFFIX := "_5"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const AIM_LEFT := 0.22 ## the windup we aim to have left when the dodge lands (inside CLOSE_CALL 0.35)
## The wire is 5 Hz: a buried recovery (KINDS.brute.recover + BRUTE_BURIED) reads up to 0.4 s short.
const BURIED_MIN := 2.0 + Gloam.BRUTE_BURIED - 0.5
const WATCH := 6.0 ## from the rise, the whole try

enum Step { WAIT, SUMMON, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _risen_at := -1.0
var _first := -1
var _second := -1
var _face := 0.0
var _dodge_at := -1.0
var _dodged := false
var _lunged_at := -1.0
var _buried_for := -1.0 ## how long the wire showed the brute's recovery, once it is over
var summoned := 0
var dodges := 0
var slammed := 0
var thrown := 0
var heard := 0 ## the client would play the quake's thump for this throw
var _slam := {} ## the brute's spot and facing on the wire as its slam came down
var off_window := 0 ## the slam never showed (or never closed) (the dodge missed the window over the wire): counted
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
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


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
				_send("/gloam quake")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam quake")
				_release(Step.DONE)
		Step.WATCH:
			if not _dodged and _dodge_at >= 0.0 and bot.elapsed >= _dodge_at:
				_dodged = true
				dodges += 1
				bot.send_play("c2s_dodge", [Dodge.heading(Vector2(cos(_face), -sin(_face)), _face)]) # square to our facing: out from between them
			if _lunged_at >= 0.0 and _buried_for >= 0.0:
				# The slam's recovery is over: buried (a close call: the slam met only earth) and
				# no throw is a fail; the plain recovery was a dodge the wire put out of the window.
				if _buried_for >= BURIED_MIN:
					fail("brute %d's slam met earth (buried %.1f s) but walker %d where it landed was never thrown down" % [_first, _buried_for, _second])
				else:
					off_window += 1
				_rest()
			elif _lunged_at >= 0.0 and bot.elapsed - _lunged_at > Gloam.blow_recover("brute") + Gloam.BRUTE_BURIED + 1.5:
				off_window += 1
				_rest()
			elif _lunged_at < 0.0 and bot.elapsed - _risen_at > WATCH:
				off_window += 1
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
	if _step == Step.SUMMON and text.begins_with("A brute rises") and text.contains("just behind you"):
		var ids := text.substr(text.rfind("(") + 1).trim_suffix(").").replace("walker ", "").split(", ")
		_first = int(ids[0])
		_second = int(ids[1])
		summoned += 1
		_sent_at = -1.0
		_risen_at = bot.elapsed
		_dodge_at = -1.0
		_dodged = false
		_lunged_at = -1.0
		_buried_for = -1.0
		_slam = {}
		_step = Step.WATCH
	elif _step == Step.REST:
		if text.contains("crumbles") or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _step != Step.WATCH:
		return
	for w in Gloam.from_wire(entries):
		var wid := int(w.id)
		if wid == _first:
			if str(w.state) == "grab" and _dodge_at < 0.0:
				_dodge_at = bot.elapsed + maxf(float(w.windup_left) - AIM_LEFT, 0.0)
			elif str(w.state) == "recover" and _lunged_at < 0.0 and _dodged:
				_lunged_at = bot.elapsed
				_slam = {"pos": Vector3(float(w.x), 0.0, float(w.z)), "yaw": float(w.yaw)}
				slammed += 1
			elif str(w.state) != "recover" and _lunged_at >= 0.0 and _buried_for < 0.0:
				_buried_for = bot.elapsed - _lunged_at
		elif wid == _second and str(w.state) == "trip" and _dodged:
			thrown += 1
			if not _slam.is_empty() and ZombaiFigures.quake_threw(_slam.pos, float(_slam.yaw), Vector3(float(w.x), 0.0, float(w.z))):
				heard += 1
			elif not _slam.is_empty():
				fail("walker %d went down %s, which the client doesn't place under brute %d's fists (%s)" % [_second, Vector2(float(w.x), float(w.z)), _first, _slam])
			_rest()
			return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("dodges", dodges)
	stat("slammed", slammed)
	stat("thrown", thrown)
	stat("heard", heard)
	stat("off_window", off_window)
	stat("rested", rested)
	stat("skipped", skipped)
