extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): others see what you hold (s2c_held, protocol v23).
##
## Every bot, every login: by the time the first snapshot names the other travellers already in
## the world (they are in it before us), the server has told us what each of them holds (s2c_held
## goes out with the world state, before any snapshot). Every s2c_held must name someone else,
## hold "" or something a hand can hold (HandBar.holdable), and say "" or "broke". Changes after
## login are counted (gameplay_hand_bar's *_5 presses keys 1 to 4, so the others see its hand
## change; a night bot's weapon breaking is heard as "broke").

const SETTLE := 1.5 ## seconds after the first snapshot for a late s2c_held to have arrived

var _held := {} ## peer id -> what they hold
var _login_at := -1.0
var _first_peers: Array = []
var _checked := true
var told := 0
var changes := 0
var broke := 0
var logins_checked := 0


func setup(net: Node) -> void:
	net.held_changed.connect(_on_held)


func on_login(_reconnect: bool, _character: Dictionary) -> void:
	_held = {}
	_login_at = bot.elapsed
	_first_peers = []
	_checked = false


func _on_held(peer_id: int, item: String, how: String) -> void:
	told += 1
	if peer_id == bot.my_id:
		fail("told what we hold ourselves (s2c_held is for everyone else)")
	if item != "" and not HandBar.holdable(item):
		fail("peer %d holds %s, which no hand holds" % [peer_id, item])
	if not how in ["", "broke"]:
		fail("s2c_held how '%s'" % how)
	if how == "broke":
		broke += 1
	if _held.has(peer_id) and str(_held[peer_id]) != item:
		changes += 1
	_held[peer_id] = item


func on_snapshot(_tick: int, entries: Array) -> void:
	if _checked:
		return
	if _first_peers.is_empty() and _login_at >= 0.0:
		var i := 0
		while i + 4 < entries.size():
			var id := int(entries[i])
			if id != bot.my_id:
				_first_peers.append(id)
			i += 5
		_first_peers.append(-1) # marks "taken", even with nobody else here
		return
	if bot.elapsed - _login_at < SETTLE:
		return
	_checked = true
	for id in _first_peers:
		if id >= 0 and not _held.has(id):
			fail("logged in with peer %d already here but never told what they hold" % id)
	logins_checked += 1


func on_finish() -> void:
	stat("told", told)
	stat("changes", changes)
	stat("broke", broke)
	stat("logins_checked", logins_checked)
