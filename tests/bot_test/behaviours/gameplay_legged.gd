extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, legged): one bot per run (the one named *_7, in long runs only),
## once, after the reconnect, between two of gameplay_gather_v3's gathers and when nothing else
## has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/archery": a bow in hand ("A short bow in hand ...");
##   2. "/gloam legs": a sprinter rises Server.LEGS_RIG_DISTANCE off and comes for us on the run;
##   3. once the wire shows it within SHOOT_INSIDE, a snap shot (a light draw) aimed where the wire shows it;
##   4. if s2c_gloam_hits names it while the wire last showed it running at us ("hunt"), the
##      wire must show it go down ("trip") within LEG_WATCH: the arrow took its legs (Gloam.legged);
##   5. "/gloam rest", then "/archery done".
## A miss (it ran out of the arrow's line) or a hit while it was already swiping is counted, not failed.

const MY_SUFFIX := "_7"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const LEG_WATCH := 0.8 ## from the hit: the 5 Hz wire, and room
const SHOT_WAIT := 3.0 ## from the shot: no hit by then is a miss
const SHOOT_INSIDE := 9.0 ## loose once it is this close (a short, flat shot; still far outside its swipe)

enum Step { WAIT, BOW, SUMMON, SHOOT, WATCH, REST, RETURN, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _shot_at := -1.0
var _hit_at := -1.0
var _last_state := ""
var _seen := Vector2.INF
var _summoned_at := -1.0
var summoned := 0
var shots := 0
var hits := 0
var legged := 0
var misses := 0
var swiping := 0 ## the arrow found it already swiping (the check is the answer there): counted
var rested := 0
var returned := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.BOW
		_sent_at = -1.0
		_next_at = bot.elapsed + 3.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and bot.have_pos and clear_of_fires(Gloam.SUMMON_FAR)


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	bot.move = Vector2.ZERO
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.BOW or _sent_at >= 0.0:
		bot.move = Vector2.ZERO
		bot.yaw = _face
	match _step:
		Step.BOW:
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
				_send("/archery")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /archery")
				_release(Step.DONE)
		Step.SUMMON:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam legs")
				_give_back()
		Step.SHOOT:
			if _shot_at < 0.0 and _seen.is_finite() and (_seen - Vector2(bot.my_pos.x, bot.my_pos.z)).length() <= SHOOT_INSIDE:
				var d := _seen - Vector2(bot.my_pos.x, bot.my_pos.z)
				_face = atan2(d.x, d.y)
				bot.yaw = _face
				_shot_at = bot.elapsed
				shots += 1
				bot.send_play("c2s_attack", ["light", _face])
			elif (_shot_at >= 0.0 and bot.elapsed - _shot_at > SHOT_WAIT) or (_shot_at < 0.0 and bot.elapsed - _summoned_at > 8.0):
				misses += 1
				_rest()
		Step.WATCH:
			if bot.elapsed - _hit_at > LEG_WATCH:
				fail("our snap shot struck sprinter %d on the run and it kept its feet" % _walker)
				_rest()
		Step.REST, Step.RETURN:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to %s" % ("/gloam rest" if _step == Step.REST else "/archery done"))
				_release(Step.DONE)


func _rest() -> void:
	_step = Step.REST
	_send("/gloam rest")


func _give_back() -> void:
	_step = Step.RETURN
	_send("/archery done")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.BOW and text.begins_with("A short bow in hand"):
		_step = Step.SUMMON
		_send("/gloam legs")
	elif _step == Step.SUMMON and text.begins_with("A sprinter rises") and text.contains("running at you"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_summoned_at = bot.elapsed
		_sent_at = -1.0
		_shot_at = -1.0
		_hit_at = -1.0
		_seen = Vector2.INF
		_last_state = ""
		_step = Step.SHOOT
	elif _step == Step.REST:
		if text.contains("crumbles") or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_give_back()
	elif _step == Step.RETURN and text.begins_with("You hand back the bow"):
		returned += 1
		_release(Step.DONE)


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _step != Step.SHOOT or kind != "light" or not walker_ids.has(_walker):
		return
	hits += 1
	if downed.has(_walker):
		_rest() # (a snap shot doesn't kill a sprinter at full health; a rare earlier hit could)
		return
	if _last_state == "trip": # (the wire showed it go down before the hit's own message came)
		legged += 1
		_rest()
		return
	if _last_state != "hunt":
		swiping += 1
		_rest()
		return
	_hit_at = bot.elapsed
	_step = Step.WATCH


func _on_gloam(entries: PackedFloat32Array) -> void:
	if not _step in [Step.SHOOT, Step.WATCH]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		_seen = Vector2(float(w.x), float(w.z))
		if _step == Step.WATCH and str(w.state) == "trip":
			legged += 1
			_rest()
			return
		_last_state = str(w.state)


func on_finish() -> void:
	stat("summoned", summoned)
	stat("shots", shots)
	stat("hits", hits)
	stat("legged", legged)
	stat("misses", misses)
	stat("swiping", swiping)
	stat("rested", rested)
	stat("returned", returned)
	stat("skipped", skipped)
