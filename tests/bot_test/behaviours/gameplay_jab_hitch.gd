extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the jab's hitch, Gloam.JAB_HITCH, 2026-12-11): one bot per run (the
## one named *_1, in long runs only), once, after the reconnect, when gameplay_floored and the
## fights before it are done with it and between two of gameplay_gather_v3's gathers, borrows
## itself (bot meta "wildlife_stalking"), puts any tool away, stands still and:
##   1. "/gloam hitch": a walker rises in reach (Server.HITCH_RIG_DISTANCE), its back to us;
##   2. one bare-handed light jab at it: s2c_gloam_hits must name it and not put it down;
##   3. the wire must show it hitch ("stagger") within WATCH, and the client's ZombaiView (fed
##      the same wire) must show it hitch on the frame the blow lands;
##   4. "/gloam rest".
## A refused jab, a whiff, a grab already raised when the jab landed (it turned on us: at night
## the dead sense all round), or a login too short, is counted, not failed.

const MY_SUFFIX := "_1"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := Gloam.JAB_HITCH + 0.6 ## from the jab: the hitch and a wire or two past it
const KICKED_MIN := 0.15 ## m further off than before the jab (JAB_SHOVE 0.3, less the wire's lag)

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
var _risen_at := -1.0
var _view := ZombaiView.new() ## the client's read of the wire: it must show the hitch on the frame
var client_hitches := 0
var _before := -1.0 ## its distance on the last wire before the jab landed
var _clawing := false ## the last wire showed its grab raised
var summoned := 0
var reeled := 0
var too_late := 0
var _grabbing := false ## a wire after the jab showed its grab up: it had turned on us before the blow landed
var held_back := 0 ## it reeled but wasn't seen knocked back KICKED_MIN (a wall behind it, the wire's lag)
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
		if b.name in ["gameplay_floored", "gameplay_follow_through", "gameplay_kick", "gameplay_buried", "gameplay_detour"] and int(b._step) != int(b.Step.DONE):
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
				if _held >= 0: # a jab with bare hands: a tool might fell it outright
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam hitch")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam hitch")
				_release(Step.DONE)
		Step.JAB:
			if _jab_at < 0.0:
				if _before < 0.0 and bot.elapsed - _risen_at < 1.0:
					return # one wire first, to know how far off it was before the jab
				_jab_at = bot.elapsed
				jabs += 1
				bot.send_play("c2s_attack", ["light", _face])
			elif bot.elapsed - _jab_at > 2.0:
				whiffs += 1 # no answer we could read: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _jab_at > WATCH:
				if reeled == 0 and (_grabbing or bitten > 0):
					# At night the dead sense all round: it turned on us and raised its grab before
					# our jab reached it on the server (a jab never stops a grab). Counted.
					too_late += 1
				elif reeled == 0:
					fail("walker %d took our jab but the wire never showed it hitch" % _walker)
				elif farthest - _before >= KICKED_MIN:
					backed_out += 1
				else:
					# It hitched but the wire never showed it much further off: something behind it
					# stopped the step back, or the 5 Hz wire caught it only after it came on again.
					# The hitch is the point; the distance is held by test_gameplay_jab_hitch. Counted.
					held_back += 1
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
	if _step == Step.SUMMON and text.begins_with("A Zombai rises") and text.contains("its back to you"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_jab_at = -1.0
		_grabbing = false
		_risen_at = bot.elapsed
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
	if downed.has(_walker):
		fail("a bare-handed jab put walker %d down" % _walker)
		_rest()
		return
	if not _clawing and _view.state(_walker) in ["hunt", "drawn", "wander"]:
		_view.struck(kind, walker_ids, downed, bot.elapsed)
		if _view.state(_walker) == "stagger":
			client_hitches += 1
		else:
			fail("the client drew our jab on walker %d as %s, not a hitch" % [_walker, _view.state(_walker)])
	if _clawing or _before < 0.0:
		too_late += 1 # its grab was already up (a jab never stops that), or never seen: counted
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
		if _step == Step.WATCH and bot.elapsed - _jab_at < Gloam.JAB_HITCH and not _clawing and not _grabbing and reeled > 0:
			fail("walker %d grabbed us %.1f s after our jab knocked it back" % [_walker, bot.elapsed - _jab_at])
			_rest()
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.JAB, Step.WATCH]:
		return
	_view.feed(entries, bot.elapsed)
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		var d := Vector2(float(w.x), float(w.z)).distance_to(me)
		if _step == Step.JAB:
			_before = d
			_clawing = str(w.state) == "grab"
		else:
			farthest = maxf(farthest, d)
			if str(w.state) == "stagger":
				reeled += 1
			elif str(w.state) in ["grab", "recover"]:
				_grabbing = true


func on_finish() -> void:
	stat("summoned", summoned)
	stat("jabs", jabs)
	stat("struck", struck)
	stat("reeled", reeled)
	stat("client_hitches", client_hitches)
	stat("too_late", too_late)
	stat("held_back", held_back)
	stat("before", snappedf(_before, 0.01))
	stat("bitten", bitten)
	stat("backed_out", backed_out)
	stat("farthest", snappedf(farthest, 0.1))
	stat("whiffs", whiffs)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
