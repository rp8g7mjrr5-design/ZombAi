extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, the broken pack): one bot per run (the one named *_4, in long runs
## only), once, after gameplay_cowed and gameplay_tumble are done with it, between two of
## gameplay_gather_v3's gathers and when nothing else has borrowed it, stands still and:
##   1. "/gloam pack": a pack of hounds bound to us rises;
##   2. once the wire shows them out on their ring (or RING_WAIT passes), "/gloam fell" twice:
##      the second reply must end "The last one bolts.";
##   3. the wire must then show the last hound never come in to bite (closer than its bite's
##      start) and be gone from the wire within Gloam.HOUND_BOLT_SECONDS plus slack, and we must
##      lose no health after the bolt;
##      and the client's ZombaiView (fed the same wire) must hear it turn tail ("bolt");
##   4. "/gloam rest": "The pack crumbles".
## A pack that rose short of three (no bolt to see), or a login too short, is counted, not failed.
## So is a pack that lost a hound to someone else's blow before our first "/gloam fell" (another
## bot swinging nearby): the reply's "N of its pack back off" counts the packmates still standing,
## and with one already down our first fell is the pack's second down, so its last one rightly
## bolts (Gloam._cow_pack). That is counted as `lost_mate`, not failed.

const MY_SUFFIX := "_4"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 2.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const RING_WAIT := 4.0
const GONE_SLACK := 1.5 ## seconds past HOUND_BOLT_SECONDS for the wire and the round trip
const NEAR_SLACK := 0.4

enum Step { WAIT, SUMMON, RING, FELL1, FELL2, WATCH, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _face := 0.0
var _hp := -1
var _pack: Array = []
var _fallen: Array = []
var _risen_at := -1.0
var _watch_from := -1.0
var _last := {} ## hound id -> {pos, state} on the last wire
var _seen_watching := 0 ## wires that showed the bolter after the bolt
var _last_seen_at := -1.0 ## when the wire last showed the bolter
var _view := ZombaiView.new() ## the client's read of the wire: it must hear the last one turn tail
var summoned := 0
var whined := 0
var bolted := 0
var gone := 0
var farthest := 0.0
var closest := INF
var bitten := 0
var short_pack := 0
var lost_mate := 0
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
		if b.name in ["gameplay_cowed", "gameplay_tumble"] and int(b._step) != int(b.Step.DONE):
			return false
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
				_step = Step.FELL1
				_send("/gloam fell")
		Step.WATCH:
			var bolter := _bolter()
			if _last_seen_at >= 0.0 and bot.elapsed - _last_seen_at > 1.0:
				gone += 1 # off the wire for a second: gone into the dark
				if whined == 0 and _seen_watching >= 2:
					fail("the last hound %d bolted but the client's view never heard it turn tail" % bolter)
				_rest()
			elif bot.elapsed - _watch_from > Gloam.HOUND_BOLT_SECONDS + GONE_SLACK:
				fail("the last hound %d bolted but was still on the wire %.1f s later" % [bolter, bot.elapsed - _watch_from])
				_rest()
		Step.FELL1, Step.FELL2, Step.REST:
			if _timed_out():
				fail("no answer in step %s" % Step.keys()[_step])
				_release(Step.DONE)


func _timed_out() -> bool:
	return _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT


## The one hound of our pack that hasn't fallen (-1 if not exactly one).
func _bolter() -> int:
	var left := _pack.filter(func(h): return not _fallen.has(h))
	return int(left[0]) if left.size() == 1 else -1


func _ringed() -> bool:
	if _last.size() < _pack.size():
		return false
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	for hid in _last:
		if absf((_last[hid].pos as Vector2).distance_to(me) - Gloam.HOUND_RING) > 1.0:
			return false
	return true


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
				if _pack.size() < 3:
					short_pack += 1
					skipped += 1
					_rest()
					return
				_risen_at = bot.elapsed
				_step = Step.RING
		Step.FELL1, Step.FELL2:
			if text.begins_with("Hound "):
				_fallen.append(int(text.substr(6, text.find(" ", 6) - 6)))
				_last.erase(_fallen[-1])
				if _step == Step.FELL1:
					var standing := backed_off(text)
					if standing >= 0 and standing < _pack.size() - 1:
						# A packmate was already down before our fell (someone else's blow):
						# this fell was the pack's second down, so a bolt is right. Not our rig.
						lost_mate += 1
						skipped += 1
						_rest()
						return
					if text.contains("bolts"):
						fail("one hound down of %d and the rest bolted: %s" % [_pack.size(), text])
						_rest()
						return
					_step = Step.FELL2
					_send("/gloam fell")
					return
				var left := backed_off(text)
				if left == 0 and _pack.size() > 2:
					# Its last packmate went down to someone else between our two fells: none
					# left to bolt. Not our rig.
					lost_mate += 1
					skipped += 1
					_rest()
					return
				if not text.ends_with("The last one bolts."):
					fail("two hounds down of %d but the last didn't bolt: %s" % [_pack.size(), text])
					_rest()
					return
				bolted += 1
				_sent_at = -1.0
				_watch_from = bot.elapsed
				_step = Step.WATCH
			elif text.begins_with("No hound"):
				fail("/gloam fell found no hound of our pack standing")
				_rest()
		Step.REST:
			if text.begins_with("The pack crumbles") or text.begins_with("No walker"):
				rested += 1
				_release(Step.DONE)


## How many packmates "/gloam fell"'s reply says backed off ("Hound 9 falls; 2 of its pack back
## off."): the ones still standing when it fell. -1 if the reply doesn't say.
static func backed_off(text: String) -> int:
	var at := text.find("; ")
	var end := text.find(" of its pack")
	if at < 0 or end < at:
		return -1
	var n := text.substr(at + 2, end - at - 2).strip_edges()
	return int(n) if n.is_valid_int() else -1


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.WATCH and _hp >= 0 and hp < _hp and bot.elapsed - _watch_from > 0.3:
		bitten += 1
		fail("the last hound bit us %.1f s after it bolted" % (bot.elapsed - _watch_from))
		_rest()
	_hp = hp


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _pack.is_empty() or not _step in [Step.RING, Step.FELL1, Step.FELL2, Step.WATCH]:
		return
	# (The wire can show the turn before /gloam fell's reply comes: count it in any step.)
	for e in _view.feed(entries, bot.elapsed):
		if str(e.event) == "bolt" and _pack.has(int(e.id)) and not _fallen.has(int(e.id)):
			whined += 1
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	var bolter := _bolter()
	for w in Gloam.from_wire(entries):
		var hid := int(w.id)
		if not _pack.has(hid) or _fallen.has(hid):
			continue
		var at := Vector2(float(w.x), float(w.z))
		_last[hid] = {"pos": at, "state": str(w.state)}
		if _step == Step.WATCH and hid == bolter:
			_last_seen_at = bot.elapsed
			_seen_watching += 1
			var d := at.distance_to(me)
			farthest = maxf(farthest, d)
			if bot.elapsed - _watch_from > 0.4:
				closest = minf(closest, d)
				if d < Gloam.blow_start("hound") - NEAR_SLACK:
					fail("hound %d bolted but came in to %.1f m %.1f s later" % [hid, d, bot.elapsed - _watch_from])
					_rest()
					return


func on_finish() -> void:
	stat("summoned", summoned)
	stat("bolted", bolted)
	stat("gone", gone)
	stat("whined", whined)
	stat("farthest", snappedf(farthest, 0.1))
	stat("closest", snappedf(closest, 0.1) if is_finite(closest) else -1.0)
	stat("bitten", bitten)
	stat("short_pack", short_pack)
	stat("lost_mate", lost_mate)
	stat("rested", rested)
	stat("skipped", skipped)
