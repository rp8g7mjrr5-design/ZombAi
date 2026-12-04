extends TestCase
## The gameplay_pack_grid bot behaviour checks that a pack move survives a reconnect. On
## #319's first CI run it failed a bot whose moved pine wood had been crafted away and
## gathered again: the server rightly forgot the place of a stack that stopped existing, and
## the new stack went top-left. These pin down that the bot lets such a move go, and that a
## stack that lived through the reconnect is still checked.

const Behaviour := preload("res://tests/bot_test/behaviours/gameplay_pack_grid.gd")
const BotScript := preload("res://tests/bot_test/bot.gd")


func _rig() -> Array:
	var bot: Node = BotScript.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "gameplay_pack_grid"
	bot.duration = 180.0
	bot.elapsed = 30.0
	return [bot, b]


## Logs in with `wood` pine wood, moves stack 0 to (9, 4) and sees the server confirm it.
func _moved(b, wood: int) -> void:
	var inv := {"pine_wood": wood}
	var start := PackGrid.places_of(PackGrid.layout(inv, []))
	b.on_login(false, {"inventory": inv, "pack": start})
	var places := PackGrid.move(inv, start, "pine_wood", 0, 9, 4, false)
	check(not places.is_empty(), "(9, 4) is free in a pack of %d pine wood" % wood)
	b._moved = ["pine_wood", 0, 9, 4, false]
	b._sent_at = 25.0
	b._on_pack(places)
	check_eq(b.moves_ok, 1)
	b._on_inventory(inv)


func test_has_stack() -> void:
	var cap := PackGrid.stack_size("pine_wood")
	check(not Behaviour.has_stack({}, "pine_wood", 0), "no wood, no stack")
	check(Behaviour.has_stack({"pine_wood": 1}, "pine_wood", 0), "one log makes stack 0")
	check(not Behaviour.has_stack({"pine_wood": cap}, "pine_wood", 1), "a full stack is only stack 0")
	check(Behaviour.has_stack({"pine_wood": cap + 1}, "pine_wood", 1), "one more makes stack 1")


func test_a_stack_used_up_and_gathered_again_is_let_go() -> void:
	var r := _rig()
	var bot: Node = r[0]
	var b = r[1]
	_moved(b, 3)
	# Crafted away (a wooden spear takes all 3), then gathered again: the server lays the
	# new stack out top-left, because the old place went with the old stack.
	b._on_pack([])
	b._on_inventory({})
	check_eq(b.kept_gone, 1)
	var regrown := {"pine_wood": 2}
	var laid := PackGrid.places_of(PackGrid.layout(regrown, []))
	b._on_pack(laid)
	b._on_inventory(regrown)
	b.on_login(true, {"inventory": regrown, "pack": laid})
	check(bot.failures.is_empty(), "no failure for a stack that was used up: %s" % [bot.failures])
	check_eq(b.moves_kept, 0)
	bot.free()


func test_a_kept_stack_is_still_checked() -> void:
	var r := _rig()
	var bot: Node = r[0]
	var b = r[1]
	_moved(b, 3)
	var places: Array = b._places
	b.on_login(true, {"inventory": {"pine_wood": 3}, "pack": places})
	check_eq(b.moves_kept, 1)
	check(bot.failures.is_empty(), "the move was kept: %s" % [bot.failures])
	# The same stack back somewhere else after a reconnect is a lost move.
	b.on_login(true, {"inventory": {"pine_wood": 3}, "pack": [["pine_wood", 0, 0, 0, false]]})
	check_eq(bot.failures.size(), 1)
	bot.free()
