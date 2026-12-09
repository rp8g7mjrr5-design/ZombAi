extends TestCase
## The bot test's client_swing shows the weapon in hand on the press, read off the bot's copy of
## its hand bar (s2c_hands, and its own c2s_hand presses) the way client.gd does, so a bot with
## a spear in hand and a club in its pack isn't failed for the server swinging the spear.

const SwingBehaviour := preload("res://tests/bot_test/behaviours/client_swing.gd")


class FakeBot:
	extends Node
	signal play_sent(method: String, args: Array)
	var failures: Array = []
	var bot_name := "botx_1"
	var elapsed := 10.0
	var my_id := 7

	func _fail(msg: String) -> void:
		failures.append(msg)


class FakeNet:
	extends Node
	signal inventory_changed(items: Dictionary)
	signal vitals_changed(hp: int, max_hp: int, stamina: int, max_stamina: int)
	signal swing_begun(peer_id: int, weapon: String, kind: String, seconds: float)
	signal attack_refused(kind: String, reason: String)
	signal gather_begun(peer_id: int, node_id: int, seconds: float)
	signal gather_ended(peer_id: int, node_id: int, reason: String)
	signal hands_changed(slots: PackedStringArray, held: int)


func _pressed(hands: Variant, press_slot: int = -2) -> String:
	var b = SwingBehaviour.new()
	var bot := FakeBot.new()
	var net := FakeNet.new()
	b.bot = bot
	b.name = "client_swing"
	b.setup(net)
	b.on_login(true, {"inventory": {"wooden_spear": 1, "wooden_club": 1}})
	net.vitals_changed.emit(100, 100, 100, 100)
	if hands is Dictionary:
		net.hands_changed.emit(PackedStringArray(hands.slots), int(hands.held))
	if press_slot != -2:
		b._on_play_sent("c2s_hand", [press_slot])
	b._on_play_sent("c2s_attack", ["heavy", 0.0])
	var shown := str(b._pred.pending.get("weapon", ""))
	bot.free()
	net.free()
	return shown


func test_the_press_shows_the_weapon_in_hand() -> void:
	check_eq(_pressed({"slots": ["wooden_spear", "wooden_club", "", ""], "held": 0}), "wooden_spear",
		"spear in hand, club in the pack: the spear is shown, as the server swings it")
	check_eq(_pressed({"slots": ["wooden_spear", "wooden_club", "", ""], "held": 1}), "wooden_club", "club in hand")
	check_eq(_pressed({"slots": ["wooden_spear", "wooden_club", "", ""], "held": HandBar.EMPTY_HANDS}), Weapons.FISTS,
		"hands empty: fists")


func test_a_hand_press_changes_the_copy_at_once() -> void:
	check_eq(_pressed({"slots": ["wooden_spear", "wooden_club", "", ""], "held": 1}, 0), "wooden_spear",
		"key 1 pressed just before the swing: the spear, as client.gd shows it")


func test_before_any_hand_bar_the_pack_decides() -> void:
	check_eq(_pressed(null), "wooden_club", "no s2c_hands yet: client.gd's fallback, the best in the pack")
