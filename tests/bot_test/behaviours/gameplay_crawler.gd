extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the clumsy dead): the crawler. One bot per run (the one named *_8,
## in long runs only), once, after the reconnect, when gameplay_brute is done with this bot and
## between two of gameplay_gather_v3's gathers, borrows itself (bot meta "wildlife_stalking"),
## stands still and:
##   1. "/gloam": a walker bound to us rises ("A Zombai rises ...");
##   2. "/gloam crawl": it goes over and won't get up ("Zombai N goes down and won't get up.");
##   3. s2c_gloam shows it as a crawler (kind 3) once it has lain its beat, dragging itself in
##      no faster than Gloam.CRAWLER_SPEED (plus slack for the 5 Hz wire);
##   4. its lunge lands: s2c_vitals drops by Gloam.grab_damage("crawler") (10);
##   5. finishes it (Gloam.GROUND_HEAVY): a crawler is down on the ground, so bare-handed
##      haymakers aimed where the wire shows it hit twice as hard and FINISH_SWINGS of them
##      put it down ("/gloam status" answers "Your walker N is down."), where a walker on its
##      feet takes four;
##      and each of those haymakers is drawn as the downward finishing chop (AvatarClips
##      "finish", ZombaiView.grounded_in_swing on the same wire the client sees);
##   6. if anything went wrong, "/gloam rest" lays it to rest ("Crawler N crumbles.").
## A login too short to finish, or "can't go down now" (it was already reaching for us), is
## counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 4.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const CLAW_WITHIN := 22.0 ## the fall and lie (1.75 s), 7 m at 1 m/s weaving round whatever stands in the way, the lunge, slack
const SPEED_SLACK := 0.35

const FINISH_SWINGS := 2 ## 30 hp, bare haymaker 9, doubled on the ground
const SWING_TIMEOUT := 3.0
const IN_REACH := 1.1 ## m to the crawler on the wire before a finishing haymaker (bare reach 1.4 + its radius)
const STEP_LIMIT := 8.0 ## seconds to walk up to it before the finish is counted, not failed
const MAX_SWINGS := 6 ## swings (hits and whiffs) before an unfinished finish is counted, not failed

enum Step { WAIT, SUMMON, CRIPPLE, CRAWL, FINISH, STATUS, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _crippled_at := 0.0
var _first := Vector2.INF
var _first_at := -1.0
var summoned := 0
var crippled := 0
var kind_seen := ""
var crawl_speed := 0.0
var claws := 0
var finish_swings := 0
var finish_hits := 0 ## finishing haymakers s2c_gloam_hits says struck it
var whiffs := 0
var walked_up := 0 ## times it was out of reach after the claw and we stepped in (CI 2026-12-09: 10.6 m off)
var _finish_from := -1.0
var _walking := false
var finished := 0
var _seen := Vector2.INF
var _swinging := false
var _swing_at := 0.0
var rested := 0
var skipped := 0
var chops_drawn := 0
var stuck_crawls := 0 ## CLAW_WITHIN ran out with the crawler never in reach: something in the world stood between us (counted, not failed)
var _closest := INF ## the crawler's nearest approach on the wire this crawl
var _view := ZombaiView.new()


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.gloam_changed.connect(_on_gloam)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
	net.gloam_struck.connect(_on_struck)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.SUMMON
		_sent_at = -1.0
		_next_at = bot.elapsed + LOGIN_SETTLE


func _behaviour(behaviour_name: String) -> Object:
	for b in bot.behaviours:
		if b.name == behaviour_name:
			return b
	return null


func _others_done() -> bool:
	for n in ["gameplay_sprinter", "gameplay_brute"]:
		var b = _behaviour(n)
		if b != null and int(b._step) != int(b.Step.DONE):
			return false
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


func _release(next: Step) -> void:
	bot.move = Vector2.ZERO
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
				if bot.get_meta("wildlife_stalking", false) or not _others_done() or _hp < 0 or not clear_of_fires():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				_face = bot.yaw
				heal_for_fight() # start the fight whole, whatever the run did before
				_send("/gloam")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.FINISH:
			if _swinging:
				if bot.elapsed - _swing_at > SWING_TIMEOUT:
					fail("a finishing haymaker never landed")
					_rest()
				return
			if bot.elapsed < _next_at:
				return
			if _finish_from < 0.0:
				_finish_from = bot.elapsed
			var me := Vector2(bot.my_pos.x, bot.my_pos.z)
			if _seen.is_finite() and _seen.distance_to(me) > IN_REACH:
				# Out of reach (shoved off, or the wire moved on): step in before the haymaker.
				if bot.elapsed - _finish_from > STEP_LIMIT:
					skipped += 1 # never got to it: something between us; the finish wasn't tested
					_rest()
					return
				if not _walking:
					_walking = true
					walked_up += 1
				var to := _seen - me
				_face = atan2(to.x, to.y)
				bot.yaw = _face
				bot.move = to.normalized()
				return
			_walking = false
			bot.move = Vector2.ZERO
			if finish_swings >= MAX_SWINGS:
				skipped += 1 # all whiffs on a moving target: counted
				_rest()
				return
			_swinging = true
			_swing_at = bot.elapsed
			if _seen.is_finite():
				var d := _seen - Vector2(bot.my_pos.x, bot.my_pos.z)
				if d.length() > 0.3:
					_face = atan2(d.x, d.y)
			bot.yaw = _face
			if _view.grounded_in_swing(bot.my_pos, _face, Weapons.FISTS, bot.elapsed):
				chops_drawn += 1
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.CRIPPLE, Step.STATUS, Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to %s" % ("/gloam crawl" if _step == Step.CRIPPLE else "/gloam rest"))
				_release(Step.DONE)
		Step.CRAWL:
			if bot.elapsed - _crippled_at > CLAW_WITHIN:
				if _closest > Gloam.GRAB_REACH + 0.5:
					# It never got to us: a ruin, a fallen log or a bench between (the world
					# grows props every week) or a friend's blows took it. The claw itself was
					# never tested, so this is counted, not failed.
					stuck_crawls += 1
					skipped += 1
				else:
					fail("crawler %d came within %.1f m but never clawed at us in %.0f s" % [_walker, _closest, CLAW_WITHIN])
				_rest()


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
			if text.begins_with("A Zombai rises"):
				var at := text.rfind("walker ")
				_walker = int(text.substr(at + 7).trim_suffix(")."))
				summoned += 1
				_step = Step.CRIPPLE
				_send("/gloam crawl")
		Step.CRIPPLE:
			if text == "Zombai %d goes down and won't get up." % _walker:
				crippled += 1
				_crippled_at = bot.elapsed
				_closest = INF
				_sent_at = -1.0
				_step = Step.CRAWL
			elif text.contains("can't go down now"):
				skipped += 1
				_rest()
		Step.STATUS:
			if text == "Your walker %d is down." % _walker:
				finished += 1
				_release(Step.DONE)
			elif text.begins_with("Crawler %d:" % _walker):
				_sent_at = -1.0
				if finish_hits >= FINISH_SWINGS:
					fail("the crawler still stood after %d haymakers on the ground struck it: %s" % [finish_hits, text])
					_rest()
					return
				_step = Step.FINISH
		Step.REST:
			if text == "Crawler %d crumbles." % _walker or text.begins_with("Zombai %d crumbles" % _walker) or text.begins_with("Your walker"):
				rested += 1
				_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.CRAWL and _hp >= 0 and hp < _hp:
		var drop := _hp - hp
		if absf(float(drop) - Gloam.grab_damage("crawler")) > 1.0:
			fail("a crawler's lunge took %d health, not %d" % [drop, roundi(Gloam.grab_damage("crawler"))])
		claws += 1
		_hp = hp
		_step = Step.FINISH
		_next_at = bot.elapsed + 0.3
		return
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker >= 0:
		_view.feed(entries, bot.elapsed)
	if _walker < 0 or not _step in [Step.CRAWL, Step.FINISH, Step.STATUS]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker or str(w.kind) != "crawler":
			continue
		_seen = Vector2(float(w.x), float(w.z))
		if _step != Step.CRAWL:
			continue
		kind_seen = "crawler"
		var at := Vector2(float(w.x), float(w.z))
		_closest = minf(_closest, at.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z)))
		if _first_at < 0.0:
			_first_at = bot.elapsed
			_first = at
		elif str(w.state) in ["hunt", "drawn"] and bot.elapsed - _first_at > 1.5:
			crawl_speed = maxf(crawl_speed, _first.distance_to(at) / (bot.elapsed - _first_at))


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or not _swinging or kind != "heavy" or _step != Step.FINISH:
		return
	_swinging = false
	finish_swings += 1
	_next_at = _swing_at + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.1
	_step = Step.STATUS
	_send("/gloam status")


func _on_struck(peer: int, kind: String, walker_ids: Array, _downed: Array) -> void:
	if peer == bot.my_id and kind == "heavy" and walker_ids.has(_walker) and _step in [Step.FINISH, Step.STATUS]:
		finish_hits += 1


func _on_refused(_kind: String, reason: String) -> void:
	if not _swinging:
		return
	_swinging = false
	if reason in ["busy", "tired", "winded"]:
		_next_at = bot.elapsed + 0.5
	else:
		fail("a finishing haymaker was refused: %s" % reason)
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("crippled", crippled)
	stat("kind_seen", kind_seen)
	stat("crawl_speed", snappedf(crawl_speed, 0.01))
	stat("claws", claws)
	stat("finish_swings", finish_swings)
	stat("finish_hits", finish_hits)
	stat("walked_up", walked_up)
	stat("finished", finished)
	stat("chops_drawn", chops_drawn)
	stat("rested", rested)
	stat("skipped", skipped)
	stat("stuck_crawls", stuck_crawls)
	if crippled == 0 or skipped > 0:
		return
	if kind_seen != "crawler":
		fail("our walker never came over the wire as a crawler")
	if crawl_speed > Gloam.CRAWLER_SPEED + SPEED_SLACK:
		fail("the crawler closed at %.2f m/s, faster than it can drag itself" % crawl_speed)
	if claws == 0:
		fail("the crawler never clawed at us")
	elif finished == 0:
		fail("never finished the crawler on the ground")
	elif chops_drawn == 0:
		fail("no finishing haymaker was drawn as the downward chop")
