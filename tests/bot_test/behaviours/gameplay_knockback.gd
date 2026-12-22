extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the knock, Knockback, owner 2026-12-18: "if i hit the zombie on the left
## side of the head with a sledgehammer it should get knocked right"): one bot per run (the one
## named *_1, in long runs only), once, after the reconnect, when gameplay_jab_hitch and the fights
## before it are done with it and between two of gameplay_gather_v3's gathers, borrows itself (bot
## meta "wildlife_stalking"), puts any tool away, stands still and:
##   1. "/gloam knock": a walker rises in bare hands' reach (Server.HITCH_RIG_DISTANCE) facing us,
##      off balance from a grab that missed (Server.KNOCK_RIG_RECOVER), so the haymaker meets the
##      left side of its head and not a grab winding up;
##   2. one bare-handed heavy (a right haymaker, the sweep): s2c_gloam_hits must name it and not
##      put it down (9 of a walker's 30);
##   3. the wire must show it reel ("stagger") within WATCH and driven across to our left, the way
##      the haymaker swept (never to our right), and the client's ZombaiView (fed the same wire and
##      the same knock) must lean its reel that way;
##   4. "/gloam rest".
## A refused swing, a whiff, a grab already raised when the blow landed, a reel the wire never
## caught moving across (a wall beside it, the wire's lag) or a login too short, is counted, not failed.

const MY_SUFFIX := "_1"
const LONG_RUN := 120.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WATCH := Gloam.STAGGER_SECONDS + 0.6 ## from the blow: the reel and a wire or two past it
## m across to our left it must be seen at least (STAGGER_SHOVE 0.8 at about 60 degrees: 0.7 across,
## less the wire's lag) to count as knocked across ...
const ACROSS_MIN := 0.25
## ... and m to our right past which it went the wrong way (a straight shove's wire noise is far less).
const WRONG_WAY := 0.2

enum Step { WAIT, SUMMON, SWING, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _hp := -1
var _swing_at := -1.0
var _held := -1 ## the hand bar slot in hand (s2c_hands), -1 bare
var _put_away := -1
var _risen_at := -1.0
var _view := ZombaiView.new() ## the client's read of the wire: its reel must lean the way it was knocked
var _before := Vector2.INF ## where the last wire before the blow had it
var _clawing := false ## the last wire showed its grab raised
var _grabbing := false ## a wire after the blow showed its grab up
var summoned := 0
var swings := 0
var struck := 0
var reeled := 0
var client_leans := 0
var across := 0.0 ## the furthest it was seen to our left of where it stood before the blow (m)
var wrong_way := 0.0 ## the furthest it was seen to our right of it (m)
var knocked_across := 0
var held_back := 0
var too_late := 0
var bitten := 0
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
		if b.name in ["gameplay_floored", "gameplay_follow_through", "gameplay_kick", "gameplay_buried", "gameplay_detour", "gameplay_jab_hitch"] and int(b._step) != int(b.Step.DONE):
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
				if _held >= 0: # bare hands: a weapon might fell it outright
					_put_away = _held
					bot.send_play("c2s_hand", [-1])
				_send("/gloam knock")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam knock")
				_release(Step.DONE)
		Step.SWING:
			if _swing_at < 0.0:
				if not _before.is_finite() and bot.elapsed - _risen_at < 1.0:
					return # one wire first, to know where it stood before the blow
				_swing_at = bot.elapsed
				swings += 1
				bot.send_play("c2s_attack", ["heavy", _face])
			elif bot.elapsed - _swing_at > 2.5:
				whiffs += 1 # no answer we could read: counted
				_rest()
		Step.WATCH:
			if bot.elapsed - _swing_at > WATCH:
				if reeled == 0 and (_grabbing or bitten > 0):
					too_late += 1 # it turned on us and raised its grab before the blow: counted
				elif reeled == 0:
					fail("walker %d took our haymaker but the wire never showed it reel" % _walker)
				elif wrong_way > WRONG_WAY and across < ACROSS_MIN:
					fail("our haymaker swept to our left but walker %d was knocked %.2f m to our right" % [_walker, wrong_way])
				elif across >= ACROSS_MIN:
					knocked_across += 1
				else:
					held_back += 1 # it reeled, but something beside it stopped it or the wire missed it: counted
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
	if _step == Step.SUMMON and text.begins_with("A Zombai rises") and text.contains("off balance"):
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_sent_at = -1.0
		_swing_at = -1.0
		_before = Vector2.INF
		_grabbing = false
		_risen_at = bot.elapsed
		_step = Step.SWING
	elif _step == Step.REST:
		if text.contains("%d crumbles" % _walker) or text.begins_with("Your walker") or text.begins_with("No walker"):
			rested += 1
			_release(Step.DONE)


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or _swing_at < 0.0 or kind != "heavy":
		return
	# A whiff answers with s2c_swing_hits alone; a hit is followed by s2c_gloam_hits.
	bot.get_tree().create_timer(0.4).timeout.connect(func():
		if _step == Step.SWING:
			whiffs += 1
			_rest())


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _step != Step.SWING or kind != "heavy" or not walker_ids.has(_walker):
		return
	struck += 1
	if downed.has(_walker):
		fail("a bare-handed haymaker put walker %d down" % _walker)
		_rest()
		return
	if _clawing or not _before.is_finite():
		too_late += 1 # its grab was already up, or never seen: counted
		_rest()
		return
	# The client's knock, worked out as client.blow_knocks does: its reel leans across to our left.
	var knock := Knockback.push(bot.my_pos, _face, "fists", "heavy", _view.position(_walker, bot.elapsed))
	_view.struck(kind, walker_ids, downed, bot.elapsed, 0.0, [], {_walker: knock})
	var lean := _view.push(_walker, bot.elapsed)
	var world := _lean_world(lean, _view.facing(_walker, bot.elapsed))
	if _view.state(_walker) == "stagger" and world.dot(_left()) > 0.5:
		client_leans += 1
	elif _view.state(_walker) == "stagger":
		fail("the client leaned walker %d's reel %s, not across to our left" % [_walker, world])
	_step = Step.WATCH


## Our left, flat (the avatar convention: forward (sin yaw, cos yaw)).
func _left() -> Vector2:
	return Vector2(cos(_face), -sin(_face))


## A push in a walker's own frame (Knockback.local) back to the world, for a walker facing `facing`.
static func _lean_world(lean: Vector2, facing: float) -> Vector2:
	return Vector2(cos(facing), -sin(facing)) * lean.x - Vector2(sin(facing), cos(facing)) * lean.y


func _on_refused(_kind: String, _reason: String) -> void:
	if _step != Step.SWING:
		return
	refused += 1 # winded or tired from the run before: counted
	_rest()


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _hp >= 0 and hp < _hp and _step in [Step.SWING, Step.WATCH]:
		bitten += 1
		if _step == Step.WATCH and bot.elapsed - _swing_at < Gloam.STAGGER_SECONDS * 0.5 and not _clawing and not _grabbing and reeled > 0:
			fail("walker %d grabbed us %.1f s after our haymaker knocked it reeling" % [_walker, bot.elapsed - _swing_at])
			_rest()
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.SWING, Step.WATCH]:
		return
	_view.feed(entries, bot.elapsed)
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		var at := Vector2(float(w.x), float(w.z))
		if _step == Step.SWING:
			_before = at
			_clawing = str(w.state) == "grab"
		elif _before.is_finite():
			var side := (at - _before).dot(_left())
			across = maxf(across, side)
			wrong_way = maxf(wrong_way, -side)
			if str(w.state) == "stagger":
				reeled += 1
			elif str(w.state) in ["grab", "recover"]:
				_grabbing = true


func on_finish() -> void:
	stat("summoned", summoned)
	stat("swings", swings)
	stat("struck", struck)
	stat("reeled", reeled)
	stat("client_leans", client_leans)
	stat("across", snappedf(across, 0.01))
	stat("wrong_way", snappedf(wrong_way, 0.01))
	stat("knocked_across", knocked_across)
	stat("held_back", held_back)
	stat("too_late", too_late)
	stat("bitten", bitten)
	stat("whiffs", whiffs)
	stat("refused", refused)
	stat("rested", rested)
	stat("skipped", skipped)
