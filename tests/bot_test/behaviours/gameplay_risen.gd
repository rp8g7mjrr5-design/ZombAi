extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the landmarks bite back): the old battlefield's dead get up off the
## ground when you cross its line (Gloam.rise_on_the_line, generator v4), and every client must
## see them do it: lying first, then up and coming. The bot-test world has no battlefield, so
## one bot per run (the one named *_3, in long runs only), once, when nothing else has borrowed
## it (bot meta "wildlife_stalking") and gameplay_gloam and gameplay_falter are done:
##   1. "/gloam risen": one of the fallen gets up in front of us (Gloam.get_up, the same state
##      the line's dead rise in);
##   2. the first s2c_gloam with it must show it down ("trip") with about Gloam.LINE_LIE +
##      Gloam.TRIP_GETUP left to stand (the wire's rate taken off);
##   3. it must be on its feet hunting us (or reaching for us) within that time and a margin;
##   4. "/gloam rest" lays it to rest.

const MY_SUFFIX := "_3"
const LONG_RUN := 120.0
const QUIET_BEFORE := 20.0
const ANSWER_TIMEOUT := 4.0
const WIRE_SLACK := 0.5 ## s2c_gloam is 5 Hz, and the line goes out a tick after the rise
const UP_MARGIN := 1.5 ## seconds past the get-up it may take to show it hunting

enum Step { WAIT, SUMMON, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _risen_at := -1.0
var _seen_down := false
var summoned := 0
var seen_down := 0
var first_left := -1.0
var stood_up := 0
var up_secs := -1.0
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
		if b.name in ["gameplay_gloam", "gameplay_falter"] and int(b._step) != int(b.Step.DONE):
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and clear_of_fires()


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
				if not _ready_to_go():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				_face = bot.yaw
				heal_for_fight()
				_send("/gloam risen")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam risen")
				_release(Step.DONE)
		Step.WATCH:
			var limit := Gloam.LINE_LIE + Gloam.TRIP_GETUP + UP_MARGIN + WIRE_SLACK
			if bot.elapsed - _risen_at > limit:
				if not _seen_down:
					fail("walker %d never showed down on the ground after /gloam risen" % _walker)
				else:
					fail("walker %d was still not up and hunting %.1f s after it rose" % [_walker, limit])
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
			if text.begins_with("A Zombai gets up off the ground"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_step = Step.WATCH
		Step.REST:
			if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.WATCH:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		var d := Vector2(float(w.x), float(w.z)) - Vector2(bot.my_pos.x, bot.my_pos.z)
		if d.length() > 0.2:
			_face = atan2(d.x, d.y)
		var state := str(w.state)
		if not _seen_down:
			_seen_down = true
			first_left = snappedf(float(w.windup_left), 0.01)
			if state != "trip":
				fail("walker %d came into view %s, not down on the ground getting up" % [_walker, state])
				_rest()
				return
			var want := Gloam.LINE_LIE + Gloam.TRIP_GETUP
			if float(w.windup_left) > want + 0.05 or float(w.windup_left) < want - WIRE_SLACK - 0.3:
				fail("walker %d came into view with %.2f s to stand, not about %.2f" % [_walker, float(w.windup_left), want])
			seen_down += 1
			return
		if state in ["hunt", "grab"]:
			stood_up += 1
			up_secs = snappedf(bot.elapsed - _risen_at, 0.1)
			_rest()
			return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("seen_down", seen_down)
	stat("first_left", first_left)
	stat("stood_up", stood_up)
	stat("up_secs", up_secs)
	stat("rested", rested)
	stat("skipped", skipped)
