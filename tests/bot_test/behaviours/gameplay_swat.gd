extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, swatted): one bot per run (the one named *_8, in long runs only),
## once, after the reconnect, when gameplay_hound is done with it and between two of
## gameplay_gather_v3's gathers, borrows itself (bot meta "wildlife_stalking"), puts any tool
## away, stands still and:
##   1. "/gloam swat": a hound rises in reach with its bite on us already winding up
##      (Server.SWAT_RIG_WINDUP, slower than a real bite so a jab over the wire is in time);
##   2. one bare-handed light jab at it: s2c_gloam_hits must name it, and the client's
##      ZombaiView (fed the same wire) must read it as "swatted" if it showed the bite winding up;
##   3. for the rest of the windup and HOUND_SWAT past it we must lose no health (the bite is
##      off), and the wire must show it back out past its bite's reach;
##   4. "/gloam rest".
## A refused jab (winded) or a whiff, or a login too short, is counted, not failed.

const MY_SUFFIX := "_8"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const RIG_WINDUP := 1.5 ## Server.SWAT_RIG_WINDUP
const WATCH := RIG_WINDUP + Gloam.HOUND_SWAT + 1.0 ## from the jab: past when the bite would have closed

enum Step { WAIT, SUMMON, JAB, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _jab_at := -1.0
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1
var _view := ZombaiView.new() ## the client's read of the wire: it must break the bite off on our jab
var summoned := 0
var client_swats := 0
var jabs := 0
var struck := 0
var bitten := 0
var backed_out := 0
var farthest := 0.0 ## how far out it was seen after the jab
var whiffs := 0
var refused := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
	net.hands_changed.connect(func(_slots: PackedStringArray, held: int): _held = held)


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
		_next_at = bot.elapsed + 2.0


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name in ["gameplay_hound", "gameplay_sprinter", "gameplay_brute", "gameplay_crawler"] and int(b._step) != int(b.Step.DONE):
			return false
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and _hp >= 0 and clear_of_fires()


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
				if _held >= 0: # a jab with bare hands: a tool might fell the hound outright
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam swat")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam swat")
				_release(Step.DONE)
		Step.JAB:
			if _jab_at < 0.0:
				_jab_at = bot.elapsed
				jabs += 1
				bot.send_play("c2s_attack", ["light", _face])
			elif bot.elapsed - _jab_at > 2.0:
				whiffs += 1 # no answer we could read: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _jab_at > WATCH:
				if farthest > Gloam.blow_reach("hound"):
					backed_out += 1
				else:
					fail("swatted hound %d never went back out (farthest %.1f m in %.1f s)" % [_walker, farthest, WATCH])
				_rest()
		Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _rest() -> void:
	bot.move = Vector2.ZERO
	_step = Step.REST
	_send("/gloam rest")


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.SUMMON and text.begins_with("A hound rises"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_jab_at = -1.0
		_step = Step.JAB
	elif _step == Step.REST:
		if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.JAB or _jab_at < 0.0 or kind != "light":
		return
	# A whiff answers with s2c_swing_hits alone; a hit is followed by s2c_gloam_hits.
	bot.get_tree().create_timer(0.4).timeout.connect(func():
		if _step == Step.JAB:
			whiffs += 1
			_rest())


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _step != Step.JAB or kind != "light" or not walker_ids.has(_walker):
		return
	struck += 1
	if _view.state(_walker) == "grab":
		var events := _view.struck(kind, walker_ids, downed, bot.elapsed)
		if events.any(func(e): return int(e.id) == _walker and str(e.event) == "swatted"):
			client_swats += 1
		else:
			fail("the client read our jab on hound %d's bite as %s, not a swat" % [_walker, events])
	if downed.has(_walker):
		fail("a bare-handed jab put hound %d down" % _walker)
		_rest()
		return
	_step = Step.WATCH


func _on_refused(_kind: String, _reason: String) -> void:
	if _step != Step.JAB:
		return
	refused += 1 # winded or tired from the run before: counted
	_rest()


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _hp >= 0 and hp < _hp and _step in [Step.JAB, Step.WATCH]:
		bitten += 1
		if _step == Step.WATCH:
			fail("hound %d bit us %.1f s after our jab turned it away" % [_walker, bot.elapsed - _jab_at])
			_rest()
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.JAB, Step.WATCH]:
		return
	_view.feed(entries, bot.elapsed)
	if _step != Step.WATCH:
		return
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	for w in Gloam.from_wire(entries):
		if int(w.id) == _walker:
			farthest = maxf(farthest, Vector2(float(w.x), float(w.z)).distance_to(me))


func on_finish() -> void:
	stat("summoned", summoned)
	stat("jabs", jabs)
	stat("struck", struck)
	stat("client_swats", client_swats)
	stat("bitten", bitten)
	stat("backed_out", backed_out)
	stat("farthest", snappedf(farthest, 0.1))
	stat("whiffs", whiffs)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
