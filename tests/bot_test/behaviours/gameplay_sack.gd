extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): a knock-down costs something (Sacks, protocol v17's s2c_sack).
##
## Every bot, after gameplay_vitals' /hurt 1000 knocks it down: a couple of things it carried
## lie in a sack where it fell. It must hear s2c_sack (its own sack, with how much is in it)
## right after the knock-down line whenever the pack held anything that can drop, never a
## tool. It then walks back to the sack (holding the shared "wildlife_stalking" steering claim
## like gameplay_benches, so nobody else steers meanwhile), opens it with c2s_place("search")
## like a ruin crate, must be answered "You take back ...", see the pack grow by what came back,
## and hear s2c_sack empty. A login or run too short for the walk is counted, not failed.

const WALK_AFTER := 1.5 ## let gameplay_vitals see us home first (its HOME check)
const REACH := 1.4 ## stop this close (Loot.REACH is 2.5)
## After a "none" (ReachSight, #676: a trunk, a wall or someone's built piece stands between us
## and the sack, so the server can't see our hand reach it) walk right up onto the sack, the
## way a player steps round the tree, and open it from there.
const CLOSE := 0.35
const WALK_TIMEOUT := 25.0
const ANSWER_TIMEOUT := 6.0 ## the search itself takes Loot.SEARCH_SECONDS
const MAX_OPENS := 3
const QUIET_BEFORE := 12.0
## Don't open the sack this close to the bot's own mid-run hang-up: the take-back lands on the
## server, but the pack's update can be cut off by the close, so this check and
## qa_gather_ledger's reconnect check would both see a pack that "changed" (CI flake on #303).
const QUIET_BEFORE_HANGUP := 4.0

enum Step { WAIT, WALK, OPEN, DONE }

var _step := Step.WAIT
var _sack := {} ## Sacks.from_wire of the last s2c_sack
var _seen_at := 0.0
var _walk_from := 0.0
var _sent_at := -1.0
var _opens := 0
var _stop_at := REACH ## REACH, or CLOSE once the server said "none" from where we stood
var stepped_close := 0
var _holding := false
var _pack := {}
var _pack_before := 0
var _down_pending := false
var _droppable_before := false
var dropped := 0
var fetched := 0
var cut_short := 0
var leftover := 0


func setup(net: Node) -> void:
	net.sack_changed.connect(_on_sack)
	net.place_result.connect(_on_place_result)
	net.system_message.connect(_on_system)
	net.inventory_changed.connect(func(items: Dictionary): _pack = items)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if _step == Step.WALK or _step == Step.OPEN:
		cut_short += 1
	_release(Step.WAIT)
	_sack = {}
	_pack = character.get("inventory", {})


func _total(items: Dictionary) -> int:
	var n := 0
	for k in items:
		n += int(items[k])
	return n


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT:
		_down_pending = true
		_droppable_before = not Sacks.pick(_pack).is_empty()
		_seen_at = bot.elapsed


func _on_sack(entries: PackedFloat32Array) -> void:
	var was_down := _down_pending
	_down_pending = false
	_sack = Sacks.from_wire(entries)
	if _step == Step.OPEN:
		return # s2c_sack comes just before the search's answer; _on_place_result reads _sack
	if was_down:
		if _sack.is_empty():
			if _droppable_before:
				fail("knocked down with droppable things in the pack, but no sack")
			return
		dropped += 1
		_step = Step.WALK
		_walk_from = bot.elapsed + WALK_AFTER
		_opens = 0
		_stop_at = REACH


func on_play(_delta: float) -> void:
	if _down_pending and bot.elapsed - _seen_at > ANSWER_TIMEOUT:
		_down_pending = false
		if _droppable_before:
			fail("no s2c_sack after a knock-down with droppable things in the pack")
	if _step != Step.WALK and _step != Step.OPEN:
		return
	if bot.elapsed < _walk_from or not bot.have_pos:
		return
	if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
		cut_short += 1
		_release(Step.DONE)
		return
	if not _holding:
		if bot.get_meta("wildlife_stalking", false):
			return # someone else is steering; wait our turn
		bot.set_meta("wildlife_stalking", true)
		_holding = true
	if _step == Step.OPEN:
		bot.move = Vector2.ZERO
		if _sent_at >= 0.0 and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to opening the sack")
			_release(Step.DONE)
		return
	if bot.elapsed - _walk_from > WALK_TIMEOUT:
		cut_short += 1
		_release(Step.DONE)
		return
	var p: Vector3 = _sack.pos
	var d := Vector2(p.x - bot.my_pos.x, p.z - bot.my_pos.z)
	if d.length() <= _stop_at:
		bot.move = Vector2.ZERO
		if bot.phase == "playing_1" and bot.disconnect_at - bot.elapsed < QUIET_BEFORE_HANGUP:
			return # wait at the sack; after the reconnect on_login counts this walk as cut short
		_opens += 1
		_pack_before = _total(_pack)
		_step = Step.OPEN
		_sent_at = bot.elapsed
		bot.send_play("c2s_place", ["search"])
		return
	bot.move = d.normalized()
	bot.yaw = atan2(bot.move.x, bot.move.y)


func _on_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	if item != "search" or _step != Step.OPEN:
		return
	_sent_at = -1.0
	if not ok:
		if reason == "moved" or reason == "none":
			if _opens >= MAX_OPENS:
				fail("couldn't open our sack: %s" % reason)
				_release(Step.DONE)
			else:
				_step = Step.WALK # nudged off it: walk up again
				if reason == "none" and _stop_at > CLOSE:
					_stop_at = CLOSE # something stands between: step onto the sack
					stepped_close += 1
			return
		fail("opening our sack was refused: %s %s" % [reason, text])
		_release(Step.DONE)
		return
	if not text.begins_with("You take back"):
		fail("opening our sack said: %s" % text)
		_release(Step.DONE)
		return
	# The sack's update came just before this answer; the pack's follows at the end of the tick.
	_step = Step.DONE
	await bot.get_tree().create_timer(0.5).timeout
	if _total(_pack) <= _pack_before:
		fail("took back our things but the pack didn't grow (%d before, %d now)" % [_pack_before, _total(_pack)])
	else:
		fetched += 1
		if not _sack.is_empty():
			leftover += 1 # the pack had no room for all of it: the rest waits in the sack, rightly
	_release(Step.WAIT)


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	if _holding:
		bot.set_meta("wildlife_stalking", false)
		bot.move = Vector2.ZERO
	_holding = false


func on_finish() -> void:
	stat("sacks_dropped", dropped)
	stat("sacks_fetched", fetched)
	stat("sack_walks_cut", cut_short)
	stat("sack_leftovers", leftover)
	stat("sack_stepped_close", stepped_close)
