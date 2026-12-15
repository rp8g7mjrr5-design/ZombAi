extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the landmarks bite back, part 2): at night a hound pack idles at a
## forest feeding ground (Gloam.rise_at_feeding_grounds, generator v4), wandering round the
## carcass unaware until someone comes close, so you can see it from the trees before it sees
## you. The bot-test world has no feeding ground, so one bot per run (the one named *_3, in
## long runs only), once, after gameplay_risen is done and when nothing else has borrowed it
## (bot meta "wildlife_stalking"):
##   1. "/gloam feeding": a pack of Gloam.HOUND_PACK rises idling server.FEED_RIG_DISTANCE (36 m) in front of us, past a
##      hound's sight (bound to us, so nobody else is bothered);
##   2. for WATCH_SECONDS every s2c_gloam must show all of them, hounds, not hunting us, still
##      about the spot they rose on;
##   3. "/gloam rest" lays them to rest.
## The rising itself (where, when, how often) is the unit tests' job (test_gameplay_landmarks_bite_2).

const MY_SUFFIX := "_3"
const LONG_RUN := 120.0
const QUIET_BEFORE := 12.0 ## the watch (3 s) and the rest's answer
const ANSWER_TIMEOUT := 4.0
const WATCH_SECONDS := 3.0
const STRAY := 12.0 ## metres from the first sighting's middle they may wander (WANDER_RADIUS 8 and the pack's gap)

enum Step { WAIT, SUMMON, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _face := 0.0
var _ids: Array = []
var _risen_at := -1.0
var _middle := Vector2.INF
var summoned := 0
var seen_idle := 0
var hunted := 0
var drawn_off := 0 ## watches cut short by someone else's noise drawing a hound off
var max_stray := 0.0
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
		if b.name in ["gameplay_gloam", "gameplay_falter", "gameplay_risen"] and int(b._step) != int(b.Step.DONE):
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
				_send("/gloam feeding")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam feeding")
				_release(Step.DONE)
		Step.WATCH:
			if bot.elapsed - _risen_at >= WATCH_SECONDS:
				if seen_idle == 0:
					fail("the feeding ground's pack (%s) never showed on the wire" % str(_ids))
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
			if text.begins_with("A pack of ") and text.contains("idles"):
				var at := text.rfind("walkers ")
				_ids = []
				for part in text.substr(at + 8).trim_suffix(").").split(",", false):
					_ids.append(int(part.strip_edges()))
				summoned += 1
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_step = Step.WATCH
				if _ids.size() < 2:
					fail("/gloam feeding raised %d hounds, not a pack" % _ids.size())
		Step.REST:
			if text.begins_with("The pack crumbles"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _ids.is_empty() or _step != Step.WATCH:
		return
	var seen: Array = []
	for w in Gloam.from_wire(entries):
		if _ids.has(int(w.id)):
			seen.append(w)
	if seen.size() != _ids.size():
		return # (the first update can go out a tick before all of them are in it)
	var mid := Vector2.ZERO
	for w in seen:
		mid += Vector2(float(w.x), float(w.z)) / float(seen.size())
	if _middle == Vector2.INF:
		_middle = mid
	for w in seen:
		if str(w.kind) != "hound":
			fail("walker %d of the feeding ground's pack is a %s, not a hound" % [int(w.id), str(w.kind)])
			_rest()
			return
		if str(w.state) in ["hunt", "grab"]:
			hunted += 1
			fail("hound %d is hunting us from the rigged feeding ground, past its sight: it should idle" % int(w.id))
			_rest()
			return
		if str(w.state) == "drawn":
			# Someone's noise (Gloam.noise, NOISE_RADIUS 25 m: another bot gathering or fighting
			# near the carcass) drew it off at a run. That's the dead hearing a noise, not the
			# feeding ground's idle wander, so the watch ends here without a verdict (main's
			# 2026-12-15 run on #662: hound 34 was 12.5 m off within 2 s, at a hound's run).
			drawn_off += 1
			_rest()
			return
		var off := Vector2(float(w.x), float(w.z)).distance_to(_middle)
		max_stray = maxf(max_stray, snappedf(off, 0.1))
		if off > STRAY:
			fail("hound %d wandered %.1f m off the carcass" % [int(w.id), off])
			_rest()
			return
	seen_idle += 1


func on_finish() -> void:
	stat("summoned", summoned)
	stat("drawn_off", drawn_off)
	stat("seen_idle", seen_idle)
	stat("hunted", hunted)
	stat("max_stray", max_stray)
	stat("rested", rested)
	stat("skipped", skipped)
