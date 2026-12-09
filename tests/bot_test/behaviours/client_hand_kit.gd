extends "res://tests/bot_test/bot_behaviour.gd"
## Client: what travellers hold in the world (HandKit) on a real server. Each bot keeps a
## HandKit fed from the same events client.gd uses (s2c_gather_begin/end, s2c_swing, s2c_dodge)
## and its own pack from s2c_inventory. It sends nothing. It checks that:
## - for its own gathers, the tool read from the gather's length (what everyone else sees in
##   your hand) is the tool the server really used (Gathering.tool_for on your pack);
## - for anyone's gather, the tool read is "" or one that works that node kind;
## - every frame, your own hand holds "" or something HeldItems can draw;
## - every blow someone else lands on a walker or a grazer (s2c_gloam_hits, s2c_swing_hits)
##   has a smack to play on their body (HandKit.weapon_of): bare hands or a weapon the game
##   knows, never one we never saw them swing.

var _kit := HandKit.new()
var _pack := {}
var own_gathers := 0
var others_gathers := 0
var swings_seen := 0
var tools_in_hand := 0
var others_blows_heard := 0


func setup(net: Node) -> void:
	net.gather_begun.connect(_on_begun)
	net.gather_ended.connect(func(peer: int, _node: int, _reason: String) -> void: _kit.gather_ended(peer))
	net.swing_begun.connect(_on_swing)
	net.dodged.connect(func(peer: int, _yaw: float, seconds: float, reason: String) -> void:
		if reason == "" and seconds > 0.0:
			_kit.swing_cut(peer))
	net.inventory_changed.connect(func(items: Dictionary) -> void: _pack = items)
	net.gloam_struck.connect(func(peer: int, _kind: String, ids: Array, _downed: Array) -> void: _others_blow(peer, ids))
	net.swing_landed.connect(func(peer: int, _kind: String, ids: Array) -> void: _others_blow(peer, ids))


func on_login(_reconnect: bool, character: Dictionary) -> void:
	_kit = HandKit.new() # peer ids change across reconnects
	var inv = character.get("inventory", {})
	_pack = inv if inv is Dictionary else {}


func _on_begun(peer: int, node_id: int, seconds: float) -> void:
	var seen := HandKit.tool_from_seconds(node_id, seconds)
	var kind := str(ResourceNodes.get_by_id(node_id).get("kind", ""))
	if seen != "" and not (seen in Gathering.TOOLS.get(kind, [])):
		fail("peer %d gathering a %s would hold %s, which doesn't work it" % [peer, kind, seen])
		return
	if peer == bot.my_id:
		own_gathers += 1
		var used := HandKit.own_tool(node_id, _pack)
		if seen != used:
			fail("my %s gather (%.2f s) reads as %s in my hand to others, but the server used %s" % [kind, seconds, seen if seen != "" else "bare hands", used if used != "" else "bare hands"])
			return
		_kit.gather_begun(peer, used)
	else:
		others_gathers += 1
		_kit.gather_begun(peer, seen)
	if seen != "":
		tools_in_hand += 1


func _on_swing(peer: int, weapon: String, _kind: String, seconds: float) -> void:
	swings_seen += 1
	_kit.swung(peer, weapon, bot.elapsed, seconds)


func on_play(_delta: float) -> void:
	var held := _kit.want(bot.my_id, bot.elapsed, _pack)
	if held != "" and HandKit.drawable(held) != held: # art-free: HandKit asks HeldItems for us
		fail("my hand would hold %s, which can't be drawn" % held)


## Someone else's blow landed on `ids`: client.gd plays that weapon's smack on their body
## (by HandKit.weapon_of). Here, art-free: the weapon is bare hands or one the
## game knows (Weapons), never one we never saw them swing.
func _others_blow(peer: int, ids: Array) -> void:
	if peer == bot.my_id or ids.is_empty():
		return
	var weapon := _kit.weapon_of(peer)
	if weapon != "" and not Weapons.WEAPONS.has(weapon):
		fail("peer %d's blow would play the smack of %s, a weapon the game doesn't know" % [peer, weapon])
	others_blows_heard += 1


func on_finish() -> void:
	stat("others_blows_heard", others_blows_heard)
	stat("own_gathers", own_gathers)
	stat("others_gathers", others_gathers)
	stat("swings_seen", swings_seen)
	stat("tools_in_hand", tools_in_hand)
