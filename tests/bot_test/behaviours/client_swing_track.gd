extends "res://tests/bot_test/bot_behaviour.gd"
## Client: what you see hit is what hit (SwingTrack, owner 2026-12-17: "we need to make it more
## precise"). Each bot draws the walkers as client.gd does (a ZombaiView fed from s2c_gloam)
## and, for every swing it sends (gameplay_gloam, gameplay_check and others fight walkers),
## checks at the moment its blow lands whether a walker it draws is surely in that swing
## (ImpactPrediction.sure_hits, the check that plays the smack on the client). The server's
## s2c_gloam_hits must then name that walker: a smack on screen on a walker that took nothing
## is the imprecision this fixes. It sends nothing itself.
##
## Fails if, of at least MIN_FELT blows the client felt, fewer than MIN_AGREE_SHARE were struck
## on the server too. Stats: felt, agreed, and blows the server landed that the client didn't feel.

const MIN_FELT := 6
const MIN_AGREE_SHARE := 0.75
const ANSWER_SECONDS := 1.5

var _view := ZombaiView.new()
## The swing in the air: {yaw, kind, at, weapon, blow_at, sure, struck, landed_at}, or {}.
var _sw := {}
var felt := 0
var agreed := 0
var unfelt_hits := 0
var swings := 0


func setup(net: Node) -> void:
	net.gloam_changed.connect(func(entries: PackedFloat32Array) -> void: _view.feed(entries, bot.elapsed))
	net.swing_begun.connect(_on_swing)
	net.gloam_struck.connect(_on_struck)
	net.swing_landed.connect(_on_landed)


func on_login(_reconnect: bool, _character: Dictionary) -> void:
	if not bot.play_sent.is_connected(_on_play_sent):
		bot.play_sent.connect(_on_play_sent)
	_view.clear()
	_sw = {}


func _on_play_sent(method: String, args: Array) -> void:
	if method == "c2s_attack" and args.size() >= 2 and _sw.is_empty():
		_sw = {"kind": str(args[0]), "yaw": float(args[1]), "at": bot.elapsed, "weapon": "", "blow_at": INF,
			"sure": null, "struck": [], "landed_at": INF}
	elif method == "c2s_dodge":
		_sw = {} # a dodge cuts the swing short: no blow


func _on_swing(peer: int, weapon: String, kind: String, _seconds: float) -> void:
	if peer != bot.my_id or _sw.is_empty() or str(_sw.weapon) != "" or kind != str(_sw.kind):
		return
	_sw.weapon = weapon
	_sw.blow_at = float(_sw.at) + Weapons.hit_at(weapon, kind)


func _on_struck(peer: int, _kind: String, walker_ids: Array, _downed: Array) -> void:
	if peer == bot.my_id and not _sw.is_empty():
		_sw.struck = walker_ids.duplicate()
	_view.struck(_kind, walker_ids, _downed, bot.elapsed)


func _on_landed(peer: int, _kind: String, _ids: Array) -> void:
	if peer == bot.my_id and not _sw.is_empty():
		_sw.landed_at = bot.elapsed


func on_play(_delta: float) -> void:
	_view.expire(bot.elapsed)
	if _sw.is_empty():
		return
	if bot.elapsed - float(_sw.at) > 4.0:
		_sw = {} # refused or lost: client_swing judges those
		return
	if _sw.sure == null and bot.elapsed >= float(_sw.blow_at):
		var list := []
		for id in _view.ids():
			var k := _view.kind(int(id))
			list.append({"id": int(id), "pos": _view.position(int(id), bot.elapsed), "radius": float(Gloam.KINDS.get(k, Gloam.KINDS.walker).radius)})
		_sw.sure = ImpactPrediction.sure_hits(bot.my_pos, float(_sw.yaw), str(_sw.weapon), str(_sw.kind), list)
	if _sw.sure != null and bot.elapsed - float(_sw.landed_at) > 0.3:
		_judge()


func _judge() -> void:
	swings += 1
	var sure: Array = _sw.sure
	var struck: Array = _sw.struck
	if not sure.is_empty():
		felt += 1
		if sure.any(func(id): return struck.has(int(id))):
			agreed += 1
	elif not struck.is_empty():
		unfelt_hits += 1
	_sw = {}


func on_finish() -> void:
	stat("swings", swings)
	stat("felt", felt)
	stat("agreed", agreed)
	stat("unfelt_hits", unfelt_hits)
	if felt >= MIN_FELT and float(agreed) / float(felt) < MIN_AGREE_SHARE:
		fail("of %d blows that landed on a walker on screen, the server struck only %d" % [felt, agreed])
