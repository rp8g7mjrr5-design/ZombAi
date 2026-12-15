extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, only the brain; owner 2026-12-15): one bot per run (the one named
## *_5, in long runs only), once, after the reconnect, between two of gameplay_gather_v3's
## gathers and when nothing else has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam": a walker bound to us rises and comes for us;
##   2. once it is in reach, swings aimed haymakers at its legs (c2s_attack_aimed, protocol v29,
##      the pitch that puts the line LEG_AT above its feet): none of them may put it down (only
##      the head does), and within LEG_HITS blows that struck it, s2c_gloam must show a leg gone
##      (Gloam.LIMB_BITS) and it comes up a crawler;
##   3. swings aimed down at the crawler's head (HEAD_AT): within HEAD_HITS blows that struck it,
##      it goes down for good (s2c_gloam_hits names it downed).
## Out of reach for too long (a hill or a wall), refused swings or a knock-down are counted,
## not failed, and "/gloam rest" lays it to rest.

const MY_SUFFIX := "_5"
const LONG_RUN := 120.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const IN_REACH := 1.75 ## m, flat, to the walker on the wire before a haymaker (bare reach 1.4 + its radius 0.45; a walker stops at Gloam.GRAB_START, 1.5)
const CLOSE_WITHIN := 14.0 ## s from the rise for it to walk the 7 m in, with slack
const CRAWL_WITHIN := 4.0 ## s from the leg coming off to the wire showing a crawler (fall and lie, 1.75 s)
const LEG_AT := 0.4 ## m above its feet: the knees
const HEAD_AT := 0.15 ## m above the turf: a crawler's head
const LEG_HITS := 3 ## a bare haymaker (9) takes a leg (15) in two
const HEAD_HITS := 3 ## a bare haymaker on the ground (9 x 2 x 1.5 = 27) takes a crawler (30) in two
const MAX_SWINGS := 8 ## swings (hits and whiffs) in one step before it is counted, not failed
const SWING_TIMEOUT := 3.0

enum Step { WAIT, SUMMON, LEG, HEAD, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _risen_at := -1.0
var _leg_at := -1.0
var _seen := Vector3.INF
var _kind := ""
var _limbs := 0
var _swinging := false
var _swing_at := 0.0
var _step_swings := 0
var summoned := 0
var leg_swings := 0
var leg_hits := 0
var legs_off := 0
var crawled := 0
var head_swings := 0
var head_hits := 0
var finished := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.swing_landed.connect(_on_landed)
	net.gloam_struck.connect(_on_struck)
	net.attack_refused.connect(_on_refused)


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
		_next_at = bot.elapsed + 3.5


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
			return false
	return not bot.get_meta("wildlife_stalking", false) and vitals_done() and bot.have_pos and clear_of_fires()


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	_swinging = false
	bot.move = Vector2.ZERO
	bot.set_meta("wildlife_stalking", false)


## The camera pitch (ActionCamera's: + looks up) that puts the reticle's line `h` m above the
## feet of a walker standing at `at`, from where we stand (Gloam.zone_of's line).
static func pitch_for(me: Vector3, at: Vector3, h: float) -> float:
	var dist := Vector2(at.x - me.x, at.z - me.z).length()
	return atan2(at.y + h - (me.y + Gloam.AIM_PIVOT), maxf(dist, 0.1))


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
				_send("/gloam")
			elif _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.LEG, Step.HEAD:
			_fight()
		Step.REST:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam rest")
				_release(Step.DONE)


func _fight() -> void:
	if _swinging:
		if bot.elapsed - _swing_at > SWING_TIMEOUT:
			_swinging = false # the answer went missing: try again
		return
	if _step == Step.LEG and _risen_at >= 0.0 and bot.elapsed - _risen_at > CLOSE_WITHIN and leg_hits == 0:
		skipped += 1 # it never came to us (something in the way): the aim wasn't tested
		_rest()
		return
	if _step == Step.HEAD and _kind != "crawler":
		if bot.elapsed - _leg_at > CRAWL_WITHIN:
			fail("walker %d lost a leg but never came up a crawler" % _walker)
			_rest()
		return
	if bot.elapsed < _next_at or not _seen.is_finite():
		return
	var me: Vector3 = bot.my_pos
	var to := Vector2(_seen.x - me.x, _seen.z - me.z)
	if to.length() > IN_REACH:
		return # it comes to us
	if _step_swings >= MAX_SWINGS:
		skipped += 1 # all whiffs on a moving target: counted
		_rest()
		return
	_face = atan2(to.x, to.y)
	bot.yaw = _face
	var h := LEG_AT if _step == Step.LEG else HEAD_AT
	_swinging = true
	_swing_at = bot.elapsed
	_step_swings += 1
	if _step == Step.LEG:
		leg_swings += 1
	else:
		head_swings += 1
	bot.send_play("c2s_attack_aimed", ["heavy", _face, pitch_for(me, _seen, h), 0.0])


func _rest() -> void:
	_step = Step.REST
	_swinging = false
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
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_seen = Vector3.INF
				_kind = ""
				_limbs = 0
				_step_swings = 0
				_step = Step.LEG
		Step.REST:
			if text.contains("crumbles") or text.begins_with("Your walker") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or not _step in [Step.LEG, Step.HEAD]:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		_seen = Vector3(float(w.x), Terrain.height(float(w.x), float(w.z)), float(w.z))
		_kind = str(w.kind)
		_limbs = int(w.limbs)
		var legs := _limbs & (int(Gloam.LIMB_BITS.leg_l) | int(Gloam.LIMB_BITS.leg_r))
		if _step == Step.LEG and legs != 0:
			legs_off += 1
			_leg_at = bot.elapsed
			_step_swings = 0
			_next_at = bot.elapsed + 0.3
			_step = Step.HEAD
		if _step == Step.HEAD and _kind == "crawler" and crawled == 0:
			crawled += 1


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or not _swinging or kind != "heavy":
		return
	_swinging = false
	_next_at = _swing_at + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.15


func _on_struck(peer: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != bot.my_id or kind != "heavy" or not walker_ids.has(_walker):
		return
	var down := downed.has(_walker)
	match _step:
		Step.LEG:
			leg_hits += 1
			if down:
				fail("a haymaker aimed at walker %d's legs put it down: only the head should" % _walker)
				_release(Step.DONE)
			elif leg_hits > LEG_HITS:
				fail("%d haymakers struck walker %d's legs and none came off" % [leg_hits, _walker])
				_rest()
		Step.HEAD:
			head_hits += 1
			if down:
				finished += 1
				_release(Step.DONE)
			elif head_hits >= HEAD_HITS:
				fail("%d haymakers struck crawler %d's head and it still crawls" % [head_hits, _walker])
				_rest()


func _on_refused(_kind: String, reason: String) -> void:
	if not _swinging:
		return
	_swinging = false
	if reason in ["busy", "tired", "winded"]:
		_next_at = bot.elapsed + 0.5
	else:
		skipped += 1 # knocked down mid-fight ("dead"): counted
		_rest()


func on_finish() -> void:
	stat("summoned", summoned)
	stat("leg_swings", leg_swings)
	stat("leg_hits", leg_hits)
	stat("legs_off", legs_off)
	stat("crawled", crawled)
	stat("head_swings", head_swings)
	stat("head_hits", head_hits)
	stat("finished", finished)
	stat("rested", rested)
	stat("skipped", skipped)
	if summoned == 0 or skipped > 0:
		return
	if legs_off == 0:
		fail("never took a leg off walker %d" % _walker)
	elif finished == 0:
		fail("never put crawler %d down with a blow to the head" % _walker)
