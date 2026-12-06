extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): the hand bar (HandBar, Combat 3, protocol v19).
##
## Every bot, every login: s2c_hands arrives (four slots of holdable ids or "", held in -1..3).
## Whenever s2c_inventory shows a weapon or tool that isn't on the bar, the bar has no room
## (every slot names something still carried): what you make goes on the bar by itself
## (HandBar.gained; qa_island's bots craft a wooden axe). Every s2c_swing of ours, when the
## hand hasn't changed in the last HAND_SETTLE seconds, swings HandBar.weapon_for(bar, pack):
## you fight with what you hold.
## One bot (the one named *_5), once, CHECK_AFTER seconds into its first login: presses keys 1
## to 4 and 4 again (c2s_hand 0..3, then 3: puts it away), each answered by s2c_hands holding
## that slot (or bare hands); asks for food on slot 1 (c2s_hand_set(0, "berries"): refused, the
## bar comes back unchanged); then takes slot 1 in hand. After the reconnect its first s2c_hands
## is the bar it left with (saved in characters.hand_bar).

const MY_SUFFIX := "_5"
const CHECK_AFTER := 6.0
const STEP_GAP := 0.4 ## over Server.PLAY_REQUEST_GAP, so no press is dropped as a flood
const ANSWER_TIMEOUT := 4.0
const HAND_SETTLE := 1.0
const QUIET_BEFORE := 10.0

## Each step: [kind, slot, item]: "hand" sends c2s_hand(slot); "set" sends c2s_hand_set(slot, item).
const STEPS := [["hand", 0, ""], ["hand", 1, ""], ["hand", 2, ""], ["hand", 3, ""], ["hand", 3, ""],
	["set", 0, "berries"], ["hand", 0, ""]]

var _me := false
var _bar := {}
var _pack := {}
var _hand_changed_at := -INF
var _logins := 0
var _login_bars := 0
var _step := -1
var _next_at := 0.0
var _sent_at := -1.0
var _want_held := -2
var _before_set := {}
var _left_with := {}
var _check_reload := false
var bars := 0
var steps_done := 0
var swings_checked := 0
var on_bar_checks := 0
var reloaded := 0
var skipped := 0


func setup(net: Node) -> void:
	net.hands_changed.connect(_on_hands)
	net.inventory_changed.connect(_on_inventory)
	net.swing_begun.connect(_on_swing)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_logins += 1
	_login_bars = 0
	_bar = {}
	if _step >= 0 and _step < STEPS.size():
		skipped += 1
		_step = STEPS.size() # a login too short to finish is counted, not failed
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = 0 if _me else STEPS.size()
		_next_at = bot.elapsed + CHECK_AFTER
	else:
		_check_reload = _me and not _left_with.is_empty()


func _on_hands(slots: PackedStringArray, held: int) -> void:
	bars += 1
	if slots.size() != HandBar.SLOTS or held < HandBar.EMPTY_HANDS or held >= HandBar.SLOTS:
		fail("a malformed hand bar: %s, held %d" % [slots, held])
		return
	for item in slots:
		if item != "" and not HandBar.holdable(item):
			fail("%s on the hand bar" % item)
	var bar := HandBar.normalize({"slots": Array(slots), "held": held})
	if _bar.is_empty() or int(_bar.held) != held or _bar.slots != bar.slots:
		_hand_changed_at = bot.elapsed
	_bar = bar
	_login_bars += 1
	if _check_reload and _login_bars == 1:
		_check_reload = false
		if bar != _left_with:
			fail("the hand bar didn't come back after the reconnect: %s, left with %s" % [bar, _left_with])
		else:
			reloaded += 1
	if _sent_at >= 0.0 and _step >= 0 and _step < STEPS.size():
		var st: Array = STEPS[_step]
		if str(st[0]) == "hand" and held != _want_held:
			fail("key %d: held %d, wanted %d" % [int(st[1]) + 1, held, _want_held])
		elif str(st[0]) == "set" and bar != _before_set:
			fail("food went on the hand bar: %s" % [bar])
		steps_done += 1
		_step += 1
		_sent_at = -1.0
		_next_at = bot.elapsed + STEP_GAP
		if _step >= STEPS.size():
			_left_with = _bar.duplicate(true)


func _on_inventory(items: Dictionary) -> void:
	_pack = items
	if _bar.is_empty():
		return
	for item in items:
		if not HandBar.holdable(str(item)) or int(items[item]) <= 0 or str(item) in _bar.slots:
			continue
		on_bar_checks += 1
		for s in _bar.slots:
			if s == "" or Inventory.count(items, str(s)) <= 0:
				fail("%s was gained but not put on the hand bar, which had room: %s" % [item, _bar.slots])
				return


func _on_swing(peer: int, weapon: String, _kind: String, _secs: float) -> void:
	if peer != bot.my_id or _bar.is_empty() or bot.elapsed - _hand_changed_at < HAND_SETTLE:
		return
	var want := HandBar.weapon_for(_bar, _pack)
	if weapon != want:
		fail("swung %s, but the hand holds %s" % [weapon, want])
	swings_checked += 1


func on_play(_delta: float) -> void:
	if not _me or _step < 0 or _step >= STEPS.size() or bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no s2c_hands within %.0f s for step %s" % [ANSWER_TIMEOUT, STEPS[_step]])
			_step = STEPS.size()
		return
	if _bar.is_empty():
		return # not told the bar yet
	if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
		skipped += 1
		_step = STEPS.size()
		return
	var st: Array = STEPS[_step]
	if str(st[0]) == "hand":
		var probe := _bar.duplicate(true)
		HandBar.select(probe, int(st[1]))
		_want_held = int(probe.held)
		bot.send_play("c2s_hand", [int(st[1])])
	else:
		_before_set = _bar.duplicate(true)
		bot.send_play("c2s_hand_set", [int(st[1]), str(st[2])])
	_sent_at = bot.elapsed


func on_finish() -> void:
	stat("bars", bars)
	stat("steps_done", steps_done)
	stat("swings_checked", swings_checked)
	stat("on_bar_checks", on_bar_checks)
	stat("reloaded", reloaded)
	stat("skipped", skipped)
	if _logins > 0 and bars == 0:
		fail("never told the hand bar")
	if _me and _logins >= 2 and steps_done == STEPS.size() and reloaded == 0 and skipped == 0:
		fail("the hand bar wasn't checked after the reconnect")
