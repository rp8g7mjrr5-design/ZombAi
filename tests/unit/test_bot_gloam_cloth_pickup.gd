extends TestCase
## gameplay_gloam's cloth check (main went red on #705, 2026-12-17, run 50107632351: "walker 13
## went down and left no cloth", with one press of E and no toast). The bot now presses E again
## every PICKUP_GAP until the cloth's toast comes, and its verdict tells a cloth that never fell
## from one that lay in reach and was never taken. Driven with a fake bot, no server.

const GloamBehaviour := preload("res://tests/bot_test/behaviours/gameplay_gloam.gd")


class FakeBot:
	extends Node
	var failures: Array = []
	var bot_name := "botx_3"
	var duration := 300.0
	var elapsed := 0.0
	var my_id := 7
	var my_pos := Vector3(10.0, 0.0, 10.0)
	var move := Vector2.ZERO
	var yaw := 0.0
	var sent: Array = []

	func _fail(msg: String) -> void:
		failures.append(msg)

	func send_play(method: String, call_args: Array = []) -> bool:
		sent.append([method, call_args])
		return true

	func send_command(text: String) -> bool:
		sent.append(["command", [text]])
		return true

	func pickups() -> int:
		return sent.filter(func(s): return s[0] == "c2s_place" and s[1] == ["pickup"]).size()


class FakeNet:
	extends Node
	signal system_message(text: String)
	signal vitals_changed(hp: int, hunger: int, thirst: int)
	signal swing_landed(a, b, c, d)
	signal attack_refused(a, b)
	signal gloam_changed(a)
	signal gloam_struck(a, b, c, d)
	signal dodged(a, b)
	signal block_changed(a, b)
	signal gather_result(item_id: String, count: int)
	signal inventory_changed(items: Dictionary)
	signal drops_changed(entries: PackedFloat32Array)
	signal place_result(item: String, ok: bool, reason: String, text: String)


var _made: Array = []


## A behaviour whose walker 13 was just put down, at elapsed 0, after the first press of E.
func _downed() -> Array:
	var b = GloamBehaviour.new()
	var bot := FakeBot.new()
	b.bot = bot
	b.name = "gameplay_gloam"
	var net := FakeNet.new()
	b.setup(net)
	_made.append_array([bot, net])
	b._walker = 13
	b._step = GloamBehaviour.Step.DONE
	b._cloth_before = 0
	b._down_at = 0.0
	b._press_pickup()
	return [b, bot]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


func _cloth_at(p: Vector3, item: String = Gloam.CLOTH_ITEM) -> PackedFloat32Array:
	var st := GroundDrops.new_state()
	GroundDrops.add(st, item, 1, p, 0.0)
	return GroundDrops.to_wire(st)


func _play_until(b, bot: FakeBot, t: float) -> void:
	while bot.elapsed < t:
		bot.elapsed += 0.05
		b.on_play(0.05)


func test_e_is_pressed_again_until_the_toast() -> void:
	var made := _downed()
	var b = made[0]
	var bot: FakeBot = made[1]
	check(bot.pickups() == 1, "the put-down presses E once")
	b._on_place_result("pickup", false, "none", "Nothing here to pick up.") # e.g. another stack's E
	_play_until(b, bot, GloamBehaviour.PICKUP_GAP + 0.1)
	check(bot.pickups() == 2, "E again after PICKUP_GAP (%d presses)" % bot.pickups())
	b._on_gather_result(Gloam.CLOTH_ITEM, 1)
	b._on_inventory({Gloam.CLOTH_ITEM: 1})
	_play_until(b, bot, GloamBehaviour.CLOTH_WITHIN + 0.5)
	check(bot.pickups() == 2, "no more presses once the cloth came (%d)" % bot.pickups())
	check(bot.failures.is_empty(), "a cloth on the second press passes: %s" % [bot.failures])
	check(GloamBehaviour.PICKUP_GAP * 3.0 < GloamBehaviour.CLOTH_WITHIN, "at least three presses fit the window")
	_free_fakes()


func test_no_cloth_ever_on_the_ground_fails_as_the_rule() -> void:
	var made := _downed()
	var b = made[0]
	var bot: FakeBot = made[1]
	b._on_drops(_cloth_at(bot.my_pos + Vector3(1.0, 0, 0), "ash_wood"))
	_play_until(b, bot, GloamBehaviour.CLOTH_WITHIN + 0.2)
	check(bot.failures.size() == 1 and str(bot.failures[0]).contains("left no cloth"), "the rule's failure: %s" % [bot.failures])
	check(not b.cloth_on_ground, "no cloth seen")
	_free_fakes()


func test_cloth_in_reach_never_taken_says_why() -> void:
	var made := _downed()
	var b = made[0]
	var bot: FakeBot = made[1]
	b._on_drops(_cloth_at(bot.my_pos + Vector3(1.2, 0, 0.3)))
	b._on_place_result("pickup", false, "full", "")
	_play_until(b, bot, GloamBehaviour.CLOTH_WITHIN + 0.2)
	check(bot.failures.size() == 1 and str(bot.failures[0]).contains("lay in reach") and str(bot.failures[0]).contains("full"),
		"the pickup's failure, with the refusals: %s" % [bot.failures])
	check(b.cloth_on_ground, "the cloth was seen")
	_free_fakes()


func test_cloth_near() -> void:
	var me := Vector3(5.0, 2.0, -3.0)
	check(GloamBehaviour.cloth_near(GroundDrops.from_wire(_cloth_at(me + Vector3(2.0, 0, 0))), me), "a step away counts")
	check(not GloamBehaviour.cloth_near(GroundDrops.from_wire(_cloth_at(me + Vector3(4.0, 0, 0))), me), "4 m off does not")
	check(not GloamBehaviour.cloth_near(GroundDrops.from_wire(_cloth_at(me, "ash_wood")), me), "only cloth counts")
	check(not GloamBehaviour.cloth_near([], me), "nothing lying out")
