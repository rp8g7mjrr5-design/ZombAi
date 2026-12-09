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
##   5. "/gloam rest": it crumbles ("Crawler N crumbles.").
## A login too short to finish, or "can't go down now" (it was already reaching for us), is
## counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 4.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const CLAW_WITHIN := 16.0 ## the fall and lie (1.75 s), 7 m at 1 m/s, the lunge, slack
const SPEED_SLACK := 0.35

enum Step { WAIT, SUMMON, CRIPPLE, CRAWL, REST, DONE }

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
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.gloam_changed.connect(_on_gloam)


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
				if bot.get_meta("wildlife_stalking", false) or not _others_done() or _hp < 0:
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				_face = bot.yaw
				_send("/gloam")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.CRIPPLE, Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to %s" % ("/gloam crawl" if _step == Step.CRIPPLE else "/gloam rest"))
				_release(Step.DONE)
		Step.CRAWL:
			if bot.elapsed - _crippled_at > CLAW_WITHIN:
				fail("crawler %d never clawed at us in %.0f s" % [_walker, CLAW_WITHIN])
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
				_sent_at = -1.0
				_step = Step.CRAWL
			elif text.contains("can't go down now"):
				skipped += 1
				_rest()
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
		_rest()
		return
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.CRAWL:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker or str(w.kind) != "crawler":
			continue
		kind_seen = "crawler"
		var at := Vector2(float(w.x), float(w.z))
		if _first_at < 0.0:
			_first_at = bot.elapsed
			_first = at
		elif str(w.state) in ["hunt", "drawn"] and bot.elapsed - _first_at > 1.5:
			crawl_speed = maxf(crawl_speed, _first.distance_to(at) / (bot.elapsed - _first_at))


func on_finish() -> void:
	stat("summoned", summoned)
	stat("crippled", crippled)
	stat("kind_seen", kind_seen)
	stat("crawl_speed", snappedf(crawl_speed, 0.01))
	stat("claws", claws)
	stat("rested", rested)
	stat("skipped", skipped)
	if crippled == 0 or skipped > 0:
		return
	if kind_seen != "crawler":
		fail("our walker never came over the wire as a crawler")
	if crawl_speed > Gloam.CRAWLER_SPEED + SPEED_SLACK:
		fail("the crawler closed at %.2f m/s, faster than it can drag itself" % crawl_speed)
	if claws == 0:
		fail("the crawler never clawed at us")
