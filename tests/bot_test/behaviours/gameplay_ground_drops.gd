extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): dropping puts the stack on the ground (GroundDrops, protocol v22).
##
## One bot per run (the one named *_1), once, FIRST_DELAY seconds into its first login, borrows
## itself the way gameplay_benches does (bot meta "wildlife_stalking"), stands still and:
##   1. drops the last stack of something it may drop (not a tool, weapon or workbench) with
##      c2s_pack_drop: the pack loses exactly that stack, and an s2c_drops comes with a drop
##      of that item and count lying within a couple of metres of the bot;
##   2. picks it up again with c2s_place("pickup"): s2c_place_result("pickup", true), the pack
##      is back to what it held before, and the next s2c_drops no longer holds that drop.
## A bot with nothing it may drop waits and tries again; a login too short to finish is
## counted, not failed; one cut short by the bot's reconnect starts again after it. Every bot checks every s2c_drops it hears is well formed.

const MY_SUFFIX := "_1"
const FIRST_DELAY := 25.0
const QUIET_BEFORE := 20.0
const SETTLE := 0.6
const ANSWER_TIMEOUT := 4.0
const RETRY := 5.0

enum Step { WAIT, DROP, AWAIT_DROP, PICKUP, AWAIT_PICKUP, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _holding := false
var _pack := {}
var _item := ""
var _n := 0
var _had := 0
var _drop_id := -1
var _drops: Array = []
var _await_back := false ## picked up: the next s2c_inventory must show the stack back
var lists := 0
var dropped := 0
var seen := 0
var picked := 0
var gone_after := 0
var nothing_to_drop := 0
var skipped := 0
var interrupted := 0


func setup(net: Node) -> void:
	net.inventory_changed.connect(_on_inventory)
	net.drops_changed.connect(_on_drops)
	net.place_result.connect(_on_place_result)


func on_login(reconnect: bool, character: Dictionary) -> void:
	_pack = Inventory.normalize(character.get("inventory", {}))
	if _step != Step.WAIT and _step != Step.DONE:
		interrupted += 1 # the reconnect cut it short: start again (a stack left lying is fine)
		_release(Step.DROP)
		_next_at = bot.elapsed + RETRY
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = Step.DROP if _me else Step.DONE
		_next_at = bot.elapsed + FIRST_DELAY


func _on_inventory(items: Dictionary) -> void:
	_pack = Inventory.normalize(items)
	if _await_back and Inventory.count(_pack, _item) == _had:
		picked += 1
		_await_back = false


func _on_drops(entries: PackedFloat32Array) -> void:
	lists += 1
	_drops = GroundDrops.from_wire(entries)
	if _drops.size() * GroundDrops.WIRE_STRIDE != entries.size():
		fail("s2c_drops held %d floats, %d good drops" % [entries.size(), _drops.size()])
	if _drops.size() > GroundDrops.MAX_DROPS:
		fail("%d drops lying out, more than the cap %d" % [_drops.size(), GroundDrops.MAX_DROPS])
	if _step == Step.AWAIT_DROP:
		for d in _drops:
			if str(d.item) != _item or int(d.n) != _n:
				continue
			var dist := Vector2(d.pos.x - bot.my_pos.x, d.pos.z - bot.my_pos.z).length()
			if dist <= GroundDrops.AHEAD + 1.5:
				_drop_id = int(d.id)
				seen += 1
				_sent_at = -1.0
				_step = Step.PICKUP
				_next_at = bot.elapsed + SETTLE
				return
	elif _step == Step.DONE and _drop_id >= 0 and gone_after == 0 and picked > 0:
		if not _drops.any(func(d): return int(d.id) == _drop_id):
			gone_after += 1


func _on_place_result(item: String, ok: bool, reason: String, _text: String) -> void:
	if item != "pickup" or _step != Step.AWAIT_PICKUP:
		return
	if not ok:
		fail("picking up our own %d %s was refused: %s" % [_n, _item, reason])
	_await_back = ok # the pack (s2c_inventory) follows at the end of the server's tick
	_release(Step.DONE)
	if not _drops.any(func(d): return int(d.id) == _drop_id):
		gone_after += 1 # the s2c_drops without it came first


func _lend_ok() -> bool:
	if bot.get_meta("wildlife_stalking", false):
		return false
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3":
			return b.ready_to_lend()
	return true


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	if _holding:
		bot.set_meta("wildlife_stalking", false)
	_holding = false


## The last stack of the first thing in the pack that may be dropped: [item, index, n], or [].
func _pick_stack() -> Array:
	var best: Array = []
	for st in PackGrid.stacks(_pack):
		var item := str(st.item)
		if item in Inventory.ONE_ONLY or item == Benches.ITEM:
			continue
		if best.is_empty() or str(best[0]) == item:
			best = [item, int(st.index), int(st.n)]
	return best


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _holding:
		bot.move = Vector2.ZERO
	if bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer while %s (%d %s)" % [Step.keys()[_step].to_lower(), _n, _item])
			_release(Step.DONE)
		return
	if not _holding:
		if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
			skipped += 1
			_release(Step.DONE)
			return
		if not _lend_ok():
			_next_at = bot.elapsed + 0.5
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		bot.move = Vector2.ZERO
		_next_at = bot.elapsed + SETTLE # stand still so the server's spot is ours
		return
	match _step:
		Step.DROP:
			var st := _pick_stack()
			if st.is_empty():
				nothing_to_drop += 1
				_release(Step.DROP)
				_next_at = bot.elapsed + RETRY
				return
			_item = str(st[0])
			_n = int(st[2])
			_had = Inventory.count(_pack, _item)
			bot.send_play("c2s_pack_drop", [_item, int(st[1])])
			dropped += 1
			_step = Step.AWAIT_DROP
			_sent_at = bot.elapsed
		Step.PICKUP:
			if Inventory.count(_pack, _item) != _had - _n:
				fail("dropped %d %s but the pack holds %d (had %d)" % [_n, _item, Inventory.count(_pack, _item), _had])
			bot.send_play("c2s_place", ["pickup"])
			_step = Step.AWAIT_PICKUP
			_sent_at = bot.elapsed


func on_finish() -> void:
	stat("lists", lists)
	stat("dropped", dropped)
	stat("seen", seen)
	stat("picked", picked)
	stat("gone_after", gone_after)
	stat("nothing_to_drop", nothing_to_drop)
	stat("skipped", skipped)
	stat("interrupted", interrupted)
	if _me and skipped == 0 and nothing_to_drop == 0 and seen == 0:
		fail("never saw our dropped stack on the ground (step %s)" % Step.keys()[_step])
	if _me and seen > 0 and skipped == 0 and picked == 0:
		fail("saw our %d %s on the ground but never got it back" % [_n, _item])
