extends "res://tests/bot_test/bot_behaviour.gd"
## Client: the fight answers at once, part 2 (HitFeel). Each bot keeps a HitFeel fed from the
## same events client.gd uses: its own landed blows (s2c_swing_hits on creatures,
## s2c_gloam_hits on walkers) and its health from s2c_vitals. It sends nothing itself; the
## night and hunt behaviours do the fighting.
##
## Fails if a landed blow of yours doesn't start a kick and a hit-stop, if another player's
## blow or a whiff moves your camera, if a kick or the red edge is still showing a second after
## the last trigger, or if a grazer your blow struck isn't held for the same hit-stop as your
## swing (GrazerFigures.bolt's hold, as client.gd passes it). Stats count blows felt, grazers
## held, jolts and health losses (hunger's slow wear is pinned quiet by test_client_hit_feel.gd).

const SETTLED_AFTER := 1.0

var _feel := HitFeel.new()
var _hp := -1
var _last_trigger := -INF
var felt := 0
var grazers_held := 0
var whiffs := 0
var others := 0
var jolted := 0
var losses := 0


func setup(net: Node) -> void:
	net.swing_landed.connect(func(peer: int, kind: String, ids: Array) -> void: _on_landed(peer, kind, ids, true))
	net.gloam_struck.connect(func(peer: int, kind: String, ids: Array, _downed: Array) -> void: _on_landed(peer, kind, ids, false))
	net.vitals_changed.connect(_on_vitals)


func on_login(_reconnect: bool, _character: Dictionary) -> void:
	_feel.reset()
	_hp = -1


func _on_landed(peer: int, kind: String, ids: Array, grazers: bool) -> void:
	if peer != bot.my_id:
		others += 1
		if _feel.camera_tilt(bot.elapsed) != Vector3.ZERO and bot.elapsed - _last_trigger > SETTLED_AFTER:
			fail("another player's blow moved this bot's camera")
		return
	if ids.is_empty():
		whiffs += 1 # a whiff: client.gd feels nothing
		return
	var stop := _feel.blow_landed(kind, bot.elapsed)
	_last_trigger = bot.elapsed
	felt += 1
	if stop <= 0.0 or not _feel.holding(bot.elapsed):
		fail("a landed %s blow held nothing" % kind)
	if _feel.camera_tilt(bot.elapsed) == Vector3.ZERO:
		fail("a landed %s blow didn't kick the camera" % kind)
	if grazers:
		# client.gd holds each grazer struck for HitFeel.stop_seconds(kind): both ends catch.
		var hold := HitFeel.stop_seconds(kind)
		if not is_equal_approx(hold, stop):
			fail("a struck grazer would hold %.3f s, your swing %.3f s" % [hold, stop])
		grazers_held += ids.size()


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _hp >= 0 and hp < _hp:
		losses += 1
		if _feel.hurt(_hp - hp, bot.elapsed):
			jolted += 1
			_last_trigger = bot.elapsed
	_hp = hp


func on_play(_delta: float) -> void:
	if bot.elapsed - _last_trigger > SETTLED_AFTER:
		if _feel.camera_tilt(bot.elapsed) != Vector3.ZERO or _feel.edge(bot.elapsed) > 0.0:
			fail("the kick or the red edge never settled")
			_feel.reset()


func on_finish() -> void:
	stat("blows_felt", felt)
	stat("grazers_held", grazers_held)
	stat("whiffs", whiffs)
	stat("others_blows", others)
	stat("jolts", jolted)
	stat("health_losses", losses)
