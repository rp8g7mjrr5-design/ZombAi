extends TestCase
## The bot test's basics run (behaviour qa_basics_run, run_bot_test.run_basics): one fresh bot
## plays the first hour on the live island with only what a player presses. Its rules here:
## the wood it gathers, the look it picks, the reach it fights and searches from, and that it
## stays quiet on every other bot.

const Basics := preload("res://tests/bot_test/behaviours/qa_basics_run.gd")


class FakeBot:
	extends Node
	var args := {}
	var failures: Array = []
	var bot_name := "botx_basics"
	var elapsed := 0.0
	var my_id := 7
	var my_pos := Vector3.ZERO
	var move := Vector2.ZERO
	var yaw := 0.0
	var phase := "playing_1"
	var duration := 170.0
	var sent: Array = []

	func _fail(msg: String) -> void:
		failures.append(msg)

	func send_play(method: String, call_args: Array = []) -> bool:
		sent.append([method, call_args])
		return true


class FakeNet:
	extends Node
	signal look_changed(peer_id: int, look: Dictionary)
	signal gather_begun(peer_id: int, node_id: int, seconds: float)
	signal gather_ended(peer_id: int, node_id: int, reason: String)
	signal inventory_changed(items: Dictionary)
	signal craft_result(recipe_id: String, ok: bool, text: String)
	signal hands_changed(slots: PackedStringArray, held: int)
	signal gloam_changed(entries: PackedFloat32Array)
	signal gloam_struck(peer_id: int, kind: String, walker_ids: Array, downed: Array)
	signal swing_begun(peer_id: int, weapon: String, kind: String, seconds: float)
	signal attack_refused(kind: String, reason: String)
	signal place_result(item: String, ok: bool, reason: String, text: String)
	signal system_message(text: String)


var _made: Array = []


func _behaviour(args: Dictionary) -> Array:
	var b = Basics.new()
	var bot := FakeBot.new()
	bot.args = args
	b.bot = bot
	b.name = "qa_basics_run"
	var net := FakeNet.new()
	b.setup(net)
	_made.append_array([bot, net])
	return [b, bot, net]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


func test_quiet_on_a_normal_run() -> void:
	var made := _behaviour({})
	var b = made[0]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0})
	b.on_play(0.1)
	b.on_finish()
	check(made[1].failures.is_empty(), "no --basics: nothing is asked of the bot")
	check(b.stats.is_empty(), "no --basics: no stats")
	check(made[1].sent.is_empty(), "no --basics: nothing pressed")
	_free_fakes()


func test_wood_for_a_pickaxe_and_a_club() -> void:
	var both := Basics.wood_short({})
	var want := {}
	for recipe in [Basics.PICKAXE, Basics.WEAPON]:
		for item in Crafting.RECIPES[recipe].needs:
			want[item] = int(want.get(item, 0)) + int(Crafting.RECIPES[recipe].needs[item])
	check_eq(both, want, "an empty pack is short both recipes' wood")
	check_eq(Basics.wood_short(want), {}, "enough for both: nothing short")
	var after_pickaxe := Basics.wood_short({Basics.PICKAXE: 1})
	check_eq(after_pickaxe, Crafting.RECIPES[Basics.WEAPON].needs, "the pickaxe made: only the club's wood")
	for item in want:
		check(item in ["ash_wood", "pine_wood"], "%s comes off the beach by hand (driftwood, a washed-up crate)" % item)


func test_both_are_made_by_hand_and_the_club_is_a_weapon() -> void:
	for recipe in [Basics.PICKAXE, Basics.WEAPON]:
		check(not bool(Crafting.RECIPES[recipe].bench), "%s needs no bench" % recipe)
	check(HandBar.holdable(Basics.WEAPON), "the club goes on the hand bar")
	check(Basics.STRIKE_RANGE <= Weapons.reach(Basics.WEAPON, "light") + Gloam.radius("walker"),
		"the bot swings only once the walker is in the club's reach")
	check(Basics.SEARCH_STOP < Loot.REACH, "the bot searches from inside a loot spot's reach")


func test_the_look_is_one_the_server_keeps() -> void:
	check_eq(Appearance.check(Basics.LOOK), "", "the creation window's look passes the server's check")
	check(Appearance.is_chosen(Basics.LOOK), "and counts as chosen")


func test_a_character_with_a_look_is_not_fresh() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": Basics.LOOK})
	check_eq(made[1].failures.size(), 1, "the basics run starts from a new character")
	check_eq(b.step, "done", "and stops there")
	_free_fakes()


func test_picks_a_look_first_and_needs_the_echo() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = Basics.SETTLE + 0.1
	b.on_play(0.1)
	check_eq(bot.sent, [["c2s_set_look", [Basics.LOOK]]], "the first press is the look")
	made[2].look_changed.emit(99, {})
	check_eq(b.step, "look", "someone else's look is not ours")
	made[2].look_changed.emit(7, Basics.LOOK.duplicate())
	check_eq(b.step, "ashore", "the echo moves on to washing up")
	check(b.times.has("look"), "and times the look")
	_free_fakes()


func test_walks_round_what_blocks_it() -> void:
	var ahead := Vector2(0.0, 10.0)
	check(Basics.walk_dir(ahead, 0.0).is_equal_approx(Vector2(0.0, 1.0)), "straight at the goal")
	var left := Basics.walk_dir(ahead, 1.0)
	var right := Basics.walk_dir(ahead, -1.0)
	check(left.dot(Vector2(0.0, 1.0)) > 0.0 and right.dot(Vector2(0.0, 1.0)) > 0.0, "a detour still gains ground")
	check(left.x * right.x < 0.0, "the two detours go round opposite sides")
	check_eq(Basics.walk_dir(Vector2.ZERO, 1.0), Vector2.ZERO, "at the goal: stand")


func test_first_missing_step() -> void:
	check_eq(Basics.first_missing({}), "look")
	var all := {}
	for s in Basics.STEPS:
		all[s] = 1.0
	check_eq(Basics.first_missing(all), "", "every step played")
	all.erase("fight")
	check_eq(Basics.first_missing(all), "fight")


func test_spots_nearest_first() -> void:
	var spots := [{"pos": Vector3(10, 0, 0)}, {"pos": Vector3(2, 0, 0)}, {"pos": Vector3(0, 0, 5)}]
	var sorted: Array = Basics.spots_by_distance(spots, Vector3.ZERO)
	check_eq(sorted[0].pos, Vector3(2, 0, 0))
	check_eq(sorted[2].pos, Vector3(10, 0, 0))
	check_eq(Basics.landing_distance(Vector3(3, 9, 4), [Vector2(100, 100), Vector2(0, 0)]), 5.0, "flat metres to the nearest landing")
