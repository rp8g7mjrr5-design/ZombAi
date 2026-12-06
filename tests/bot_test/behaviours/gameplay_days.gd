extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): days survived (Nights; Basics 2, roadmap Phase 2).
##
## Every bot: every s2c_needs carries "days" and "best_days", whole numbers with
## 0 <= days <= best_days, and the best never goes down, not across a knock-down and not across
## a reconnect (it comes back from the save).
## One bot (the one named *_4), once, FIRST_DELAY seconds into its first login, types
## "/vitals days night" (counts it as out in the last night that ended, as dawn would): the
## answer reads "Days survived N (best M)." with N >= 1, and s2c_needs follows with days >= 1.
## After its reconnect its best is still at least M. A login too short to finish is counted,
## not failed.

const MY_SUFFIX := "_4"
const FIRST_DELAY := 10.0
const QUIET_BEFORE := 15.0
const ANSWER_TIMEOUT := 5.0

var _me := false
var _pending := false
var _done := false
var _next_at := 0.0
var _sent_at := -1.0
var _logins := 0
var _best_seen := 0
var _counted_best := -1
var counted := 0
var needs_with_days := 0
var reloaded := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.needs_changed.connect(_on_needs)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_logins += 1
	if _pending:
		skipped += 1
		_pending = false
		_done = true
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_pending = _me
		_done = not _me
		_next_at = bot.elapsed + FIRST_DELAY


func _on_needs(needs: Dictionary) -> void:
	if not needs.has("days") or not needs.has("best_days"):
		fail("s2c_needs without days survived: %s" % str(needs))
		return
	needs_with_days += 1
	var d := int(needs.days)
	var b := int(needs.best_days)
	if d < 0 or b < d:
		fail("days survived out of order: days %d, best %d" % [d, b])
	if b < _best_seen:
		fail("the best run went down: %d after %d" % [b, _best_seen])
	_best_seen = maxi(_best_seen, b)
	if _me and _logins >= 2 and _counted_best > 0 and b >= _counted_best:
		reloaded += 1
		_counted_best = 0 # once


func on_play(_delta: float) -> void:
	if not _pending or bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		if _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to /vitals days night")
			_pending = false
			_done = true
		return
	if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
		skipped += 1
		_pending = false
		_done = true
		return
	_sent_at = bot.elapsed + 30.0 # until it actually goes out of the queue
	bot.send_command("/vitals days night", func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if not _pending or _sent_at < 0.0 or _sent_at > bot.elapsed or not text.begins_with("Days survived "):
		return
	var parts := text.trim_prefix("Days survived ").trim_suffix(").").split(" (best ", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		fail("/vitals days night answered: %s" % text)
	elif int(parts[0]) < 1 or int(parts[1]) < int(parts[0]):
		fail("a night lived through didn't count: %s" % text)
	else:
		counted += 1
		_counted_best = int(parts[1])
	_sent_at = -1.0
	_pending = false
	_done = true


func on_finish() -> void:
	stat("counted", counted)
	stat("needs_with_days", needs_with_days)
	stat("reloaded", reloaded)
	stat("skipped", skipped)
	stat("best_seen", _best_seen)
	if needs_with_days == 0:
		fail("never got days survived in s2c_needs")
	if _me and counted > 0 and _logins >= 2 and reloaded == 0 and _counted_best > 0:
		fail("best run %d didn't come back after the reconnect" % _counted_best)
