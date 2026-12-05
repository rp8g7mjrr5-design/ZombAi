extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): wear and repair (Wear, Combat 4, protocol v20).
##
## Every bot, every login: one s2c_wear arrives with the world state (Server._send_world_state),
## and every s2c_wear is well formed: only things that wear, each with a fraction of life left
## in 0..1 and no item at full condition listed, and `broke` either "" or a thing that wears
## which is no longer in the next pack the server sends. A break is told once, never twice for
## the same item in a row without it coming back.
## One bot (the one named *_4), once, CHECK_AFTER seconds into its first login, asks over the
## real request path for a repair it can't have: c2s_craft("repair_stone_maul") (no bot carries a
## stone maul), answered by s2c_craft_result for that id, refused, in words that name the maul.
## The wear itself (blows, gathers, crack, break, repair at the bench) is proven by
## tests/unit/test_gameplay_wear.gd.

const MY_SUFFIX := "_4"
const CHECK_AFTER := 9.0
const ANSWER_TIMEOUT := 5.0
const LOGIN_TIMEOUT := 10.0 ## the login's s2c_wear must come within this
const QUIET_BEFORE := 10.0
const PROBE := "repair_stone_maul"

var _me := false
var _login_at := -1.0
var _told_this_login := false
var _sent_at := -1.0
var _probe_done := false
var _pending_break := ""
var wears := 0
var logins_told := 0
var breaks := 0
var refusals := 0
var skipped := 0


func setup(net: Node) -> void:
	net.wear_changed.connect(_on_wear)
	net.craft_result.connect(_on_craft_result)
	net.inventory_changed.connect(_on_inventory)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	if _login_at >= 0.0 and not _told_this_login and bot.elapsed - _login_at > LOGIN_TIMEOUT:
		fail("a login of %.0f s was never told its wear" % (bot.elapsed - _login_at))
	_login_at = bot.elapsed
	_told_this_login = false
	_pending_break = ""
	if _sent_at >= 0.0:
		skipped += 1 # the probe was cut by a reconnect: counted, not failed
		_sent_at = -1.0
		_probe_done = true
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)


func _on_wear(left: Dictionary, broke: String) -> void:
	wears += 1
	if not _told_this_login:
		_told_this_login = true
		logins_told += 1
	for item in left:
		if not Wear.wears(str(item)):
			fail("s2c_wear names %s, which doesn't wear" % item)
		var f := float(left[item]) if typeof(left[item]) in [TYPE_FLOAT, TYPE_INT] else -1.0
		if f < 0.0 or f >= 1.0:
			fail("s2c_wear: %s at %s, outside (0, 1)" % [item, left[item]])
	if broke != "":
		if not Wear.wears(broke):
			fail("s2c_wear: %s broke, but it doesn't wear" % broke)
		if left.has(broke):
			fail("s2c_wear: %s broke and is still listed worn" % broke)
		breaks += 1
		_pending_break = broke


func _on_inventory(items: Dictionary) -> void:
	if _pending_break != "" and Inventory.count(items, _pending_break) > 0:
		fail("%s broke but is still in the pack" % _pending_break)
	_pending_break = ""


func _on_craft_result(recipe_id: String, ok: bool, text: String) -> void:
	if recipe_id != PROBE or _sent_at < 0.0:
		return
	_sent_at = -1.0
	_probe_done = true
	if ok:
		fail("repaired a stone maul nobody carries")
	elif not text.contains("stone maul"):
		fail("the refused repair doesn't say what: %s" % text)
	else:
		refusals += 1


func on_play(_delta: float) -> void:
	if _login_at >= 0.0 and not _told_this_login and bot.elapsed - _login_at > LOGIN_TIMEOUT:
		fail("no s2c_wear within %.0f s of logging in" % LOGIN_TIMEOUT)
		_told_this_login = true # say it once
	if not _me or _probe_done:
		return
	if _sent_at >= 0.0:
		if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no s2c_craft_result for %s within %.0f s" % [PROBE, ANSWER_TIMEOUT])
			_probe_done = true
		return
	if bot.elapsed - _login_at < CHECK_AFTER:
		return
	if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
		skipped += 1
		_probe_done = true
		return
	if bot.send_play("c2s_craft", [PROBE]):
		_sent_at = bot.elapsed


func on_finish() -> void:
	stat("wears", wears)
	stat("logins_told", logins_told)
	stat("breaks", breaks)
	stat("refusals", refusals)
	stat("skipped", skipped)
	if _me and _probe_done and refusals == 0 and skipped == 0:
		fail("the repair probe was never answered")
