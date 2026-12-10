extends TestCase
## The bot spaces out the Net/Play requests the server rate-limits and drops without a word
## (Server.PLAY_REQUEST_GAP): two behaviours on one bot crafting inside 0.1 s lost the second
## (CI 2026-12-09, "no s2c_craft_result", "craft torch was never answered").

const BotScript := preload("res://tests/bot_test/bot.gd")
const ServerScript := preload("res://server/server.gd")


func test_the_gap_is_wider_than_the_servers() -> void:
	check(BotScript.SPACED_GAP > ServerScript.PLAY_REQUEST_GAP, "held past the server's gap")
	check(BotScript.SPACED_PLAY.has("c2s_craft"), "crafts are spaced")
	check(BotScript.SPACED_PLAY.has("c2s_place"), "places are spaced")


func test_a_held_request_waits_while_disconnected() -> void:
	var bot: Node = BotScript.new()
	check(not bot.send_play("c2s_craft", ["torch"]), "nothing goes out with no connection")
	check(bot._spaced_queue.is_empty(), "and nothing is held for later")
	bot.free()
