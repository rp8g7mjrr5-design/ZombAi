extends "res://tests/bot_test/bot_behaviour.gd"
## Client: days survived at dawn (DawnTally) on the real server's s2c_needs. Each bot feeds
## every s2c_needs into the card the client shows and steps it every frame (never fighting:
## bots have no hurt clock). Checks: the first s2c_needs after each login never brings up a
## card (logging in is not a dawn); whenever days goes up within a login, exactly one card comes
## up and its headline names the server's count; a card's "Your best yet" only shows when the
## count is the best; a knock-down (days back to 0) never brings up a card. Bot *_4 counts a
## night with gameplay_days' "/vitals days night", so at least that bot really sees one.

const DawnTallyScript := preload("res://client/dawn_tally.gd")

var _tally: DawnTally
var _fresh := true ## the next s2c_needs is the first of this login
var _expect := 0 ## cards owed by a rise in days, not yet seen come up
var _last := {}
var cards := 0
var rises := 0
var logins := 0


func setup(net: Node) -> void:
	_tally = DawnTallyScript.new()
	net.needs_changed.connect(_on_needs)


func on_login(_reconnect: bool, _character: Dictionary) -> void:
	logins += 1
	_tally.hide_all()
	_fresh = true
	_expect = 0


func _on_needs(needs: Dictionary) -> void:
	if not needs.has("days"):
		return
	var before := _tally.days
	_tally.on_needs(needs)
	var d := int(needs.days)
	if _fresh:
		_fresh = false
		if _tally.waiting():
			fail("a login brought up a dawn card: %s" % str(needs))
		return
	if before >= 0 and d > before:
		rises += 1
		_expect = 1
		_last = needs.duplicate()
		if not _tally.waiting():
			fail("days went up %d -> %d but no card is waiting" % [before, d])
	elif d < before and _tally.waiting():
		fail("a knock-down left a dawn card waiting")


func on_play(delta: float) -> void:
	if _tally == null:
		return
	if _tally.step(delta, false):
		cards += 1
		var c: Dictionary = _tally.shown
		var d := int(_last.get("days", -1))
		if _expect == 0:
			fail("a card came up with no rise in days: %s" % str(c))
		elif str(c.get("headline", "")) != "%d %s survived" % [d, "day" if d == 1 else "days"]:
			fail("card says '%s' for days %d" % [c.get("headline", ""), d])
		if bool(c.get("new_best", false)) and d < int(_last.get("best_days", 0)):
			fail("'Your best yet' at %d with best %d" % [d, int(_last.best_days)])
		_expect = 0


func on_finish() -> void:
	stat("rises", rises)
	stat("cards", cards)
	if _tally != null:
		_tally.free()
		_tally = null
	if logins > 0 and cards < rises - 1:
		fail("%d rises in days survived but only %d dawn cards" % [rises, cards])
