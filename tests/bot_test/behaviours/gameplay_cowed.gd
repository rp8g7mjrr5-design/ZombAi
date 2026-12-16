extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the cowed pack): one bot per run (the one named *_4, in long runs
## only), once, after the reconnect, between two of gameplay_gather_v3's gathers and when
## nothing else has borrowed it (bot meta "wildlife_stalking"), stands still and:
##   1. "/gloam pack": a pack of hounds bound to us rises ("A pack of 3 hounds rises ...");
##   2. once the wire shows them out on their ring round us (or RING_WAIT passes), "/gloam fell":
##      the nearest goes down as if struck, and the reply names how many back off (at least one);
##   3. for HOUND_COWED less a margin, the wire must show none of the rest come in to bite
##      (closer than its bite's start plus slack) and we must lose no health;
##   4. "/gloam rest": "The pack crumbles".
## A bite already under way when the hound fell (its windup, or the recover after it) still
## comes and holds that hound close: that hound is counted, not watched (see `_committed`).

const MY_SUFFIX := "_4"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 4.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const RING_WAIT := 4.0
const MARGIN := 0.5 ## seconds off HOUND_COWED for the wire and the round trip
const NEAR_SLACK := 0.4
## Seconds after the answer to /gloam fell that a hound shown mid-bite (grab or recover) is still
## taken as one whose bite was under way when the server cowed the pack: about one wire frame.
const COMMIT_SLACK := 0.3

enum Step { WAIT, SUMMON, RING, FELL, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _face := 0.0
var _hp := -1
var _pack: Array = []
var _fallen := -1
var _risen_at := -1.0
var _watch_from := -1.0 ## when the answer to /gloam fell came (bot seconds)
## When the watch ends: HOUND_COWED less MARGIN from when /gloam fell was SENT. The server cowed
## the pack after that, so everything the wire shows before this happened inside the cowed time,
## however late the answer came. Timed from the answer (until 2026-12-16), a busy CI server's
## slow reply pushed the watch past the cowed time: two runs failed a dart at 2.2 and 2.5 s.
var _watch_until := -1.0
var _fell_sent := -1.0
var _biting_at_fell := false ## any packmate's bite under way (see _committed)
## Hound ids whose bite was under way when the server cowed the pack. The bot can't know the
## instant the server ran /gloam fell, only that it was after the send and before the answer, so
## a hound the wire shows in "grab" or "recover" from the last frame before the send until just
## after the answer had its bite going then. A cowed hound can't start a new bite (no dart before
## HOUND_COWED), so these are the only ones that may come close. Until 2026-12-16 only a "grab" on
## the last frame before the send was excused: on a busy CI server a hound that wound up between
## the send and the server's turn came in to 0.9 and 1.0 m and failed the run (three red runs).
var _committed := {}
var _last := {} ## hound id -> {pos, state} on the last wire
var summoned := 0
var backed_off := 0
var closest := INF
var bitten := 0
var held_off := 0
var biting_at_fell := 0
var rested := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.vitals_changed.connect(_on_vitals)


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


func _ready_to_go() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3" and not b.ready_to_lend():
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
				_send("/gloam pack")
			elif _timed_out():
				fail("no answer to /gloam pack")
				_release(Step.DONE)
		Step.RING:
			if _ringed() or bot.elapsed - _risen_at > RING_WAIT:
				_committed = {}
				for hid in _last:
					if bite_under_way(str(_last[hid].state)):
						_committed[hid] = true
				_step = Step.FELL
				_send("/gloam fell")
		Step.WATCH:
			if bot.elapsed > _watch_until:
				_biting_at_fell = not _committed.is_empty()
				if _biting_at_fell:
					biting_at_fell += 1
				else:
					held_off += 1
				_rest()
		Step.FELL, Step.REST:
			if _timed_out():
				fail("no answer in step %s" % Step.keys()[_step])
				_release(Step.DONE)


func _timed_out() -> bool:
	return _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT


## Every hound of the pack the wire shows is out on its ring round us.
func _ringed() -> bool:
	if _last.size() < _pack.size():
		return false
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	for hid in _last:
		if absf((_last[hid].pos as Vector2).distance_to(me) - Gloam.HOUND_RING) > 1.0:
			return false
	return true


## Whether a hound in wire state `state` has a bite going (its windup or the recover after it),
## which cowing doesn't call off.
static func bite_under_way(state: String) -> bool:
	return state in ["grab", "recover"]


## Whether hound `hid`, seen at `dist` metres, breaks the cowed promise: closer than its bite's
## start (less slack) without a bite that was under way when the pack was cowed.
static func came_in(hid: int, dist: float, committed: Dictionary) -> bool:
	return not committed.has(hid) and dist < Gloam.blow_start("hound") - NEAR_SLACK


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
			if text.begins_with("A pack of"):
				var list := text.substr(text.find("(walkers ") + 9).trim_suffix(").")
				_pack = []
				for part in list.split(","):
					_pack.append(int(part.strip_edges()))
				summoned += 1
				_sent_at = -1.0
				_risen_at = bot.elapsed
				_step = Step.RING
		Step.FELL:
			if text.begins_with("Hound "):
				_fallen = int(text.substr(6, text.find(" ", 6) - 6))
				var n := int(text.substr(text.find("; ") + 2))
				backed_off = n
				if n < 1 and _pack.size() > 1:
					fail("hound %d fell but none of its pack of %d backed off: %s" % [_fallen, _pack.size(), text])
					_rest()
					return
				_fell_sent = _sent_at
				_sent_at = -1.0
				_watch_from = bot.elapsed
				_watch_until = _fell_sent + Gloam.HOUND_COWED - MARGIN
				_last.erase(_fallen)
				_step = Step.WATCH
			elif text.begins_with("No hound"):
				fail("/gloam fell found no hound of our pack standing")
				_rest()
		Step.REST:
			if text.begins_with("The pack crumbles") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.WATCH and _hp >= 0 and hp < _hp and bot.elapsed <= _watch_until:
		bitten += 1
		if _committed.is_empty():
			fail("a cowed hound bit us %.1f s after we asked its packmate to fall" % (bot.elapsed - _fell_sent))
			_rest()
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _pack.is_empty() or not _step in [Step.RING, Step.FELL, Step.WATCH]:
		return
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	for w in Gloam.from_wire(entries):
		var hid := int(w.id)
		if not _pack.has(hid) or hid == _fallen:
			continue
		var at := Vector2(float(w.x), float(w.z))
		_last[hid] = {"pos": at, "state": str(w.state)}
		if bite_under_way(str(w.state)) and (_step == Step.FELL \
				or (_step == Step.WATCH and bot.elapsed <= _watch_from + COMMIT_SLACK)):
			_committed[hid] = true
		if _step == Step.WATCH and bot.elapsed - _watch_from > 0.4 and bot.elapsed <= _watch_until:
			if _committed.has(hid):
				continue
			closest = minf(closest, at.distance_to(me))
			if came_in(hid, at.distance_to(me), _committed):
				fail("cowed hound %d came in to %.1f m within %.1f s of asking its packmate to fall" % [hid, at.distance_to(me), bot.elapsed - _fell_sent])
				_rest()
				return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("backed_off", backed_off)
	stat("closest", snappedf(closest, 0.1) if is_finite(closest) else -1.0)
	stat("bitten", bitten)
	stat("held_off", held_off)
	stat("biting_at_fell", biting_at_fell)
	stat("rested", rested)
	stat("skipped", skipped)
