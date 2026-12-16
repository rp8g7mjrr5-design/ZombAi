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
	signal needs_changed(needs: Dictionary)
	signal wildlife_changed(entries: PackedFloat32Array)
	signal swing_landed(peer_id: int, kind: String, creature_ids: Array)
	signal campfires_changed(entries: PackedFloat32Array)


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
	all["fight"] = 1.0
	all.erase("hunt")
	all.erase("cook")
	check_eq(Basics.first_missing(all, {"hunt": "no herd", "cook": "no herd"}), "", "a step skipped for a reason is not missing")


func test_spots_nearest_first() -> void:
	var spots := [{"pos": Vector3(10, 0, 0)}, {"pos": Vector3(2, 0, 0)}, {"pos": Vector3(0, 0, 5)}]
	var sorted: Array = Basics.spots_by_distance(spots, Vector3.ZERO)
	check_eq(sorted[0].pos, Vector3(2, 0, 0))
	check_eq(sorted[2].pos, Vector3(10, 0, 0))
	check_eq(Basics.landing_distance(Vector3(3, 9, 4), [Vector2(100, 100), Vector2(0, 0)]), 5.0, "flat metres to the nearest landing")


func test_the_camp_needs_wood_and_stone_and_the_fire_comes_at_the_bench() -> void:
	var want := {}
	for recipe in Basics.CAMP:
		for item in Crafting.RECIPES[recipe].needs:
			want[item] = int(want.get(item, 0)) + int(Crafting.RECIPES[recipe].needs[item])
	check_eq(Basics.camp_short({}, {}), want, "an empty pack is short the bench and the fire")
	check_eq(Basics.camp_short(want, {}), {}, "enough for both: nothing short")
	check_eq(Basics.camp_short({}, {"workbench": true}), Crafting.RECIPES["campfire"].needs,
		"the bench set down: only the fire's parts")
	check_eq(Basics.camp_short({"campfire": 1}, {"workbench": true}), {}, "both made: nothing short")
	check(not bool(Crafting.RECIPES["workbench"].bench), "the workbench is made in your hands")
	check(bool(Crafting.RECIPES["campfire"].bench), "the campfire is made at a bench")
	check(Benches.PLACE_DISTANCE < Crafting.BENCH_RANGE, "standing where we set the bench down, we craft at it")
	check(Benches.PLACE_DISTANCE + Campfires.PLACE_DISTANCE >= Benches.FIRE_CLEARANCE,
		"turned round, the fire goes down clear of the bench")
	check(Campfires.WARM_RADIUS > Campfires.PLACE_DISTANCE, "and we stand in its warmth (where a cook works)")


func test_gathers_only_what_it_can() -> void:
	var stone := {}
	var scrub := {}
	for n in ResourceNodes.all():
		if stone.is_empty() and n.kind == "stone" and int(n.get("tier", 1)) == 1:
			stone = n
		if scrub.is_empty() and n.kind == "scrub":
			scrub = n
	check(not stone.is_empty() and not scrub.is_empty(), "the test world has stone and scrub")
	check(not Basics.node_gives(stone, {"stone": 2}, {}), "bare hands can't break rock")
	check(Basics.node_gives(stone, {"stone": 2}, {Basics.PICKAXE: 1}), "the wooden pickaxe can")
	check(not Basics.node_gives(stone, {"ash_wood": 2}, {Basics.PICKAXE: 1}), "stone is no use when wood is short")
	check(Basics.node_gives(scrub, {"berries": 1}, {}), "scrub gives berries with its fibre")
	check(not Basics.node_gives({}, {"berries": 1}, {}), "no node, nothing")


func test_eats_whatever_food_it_has() -> void:
	check(not Basics.has_food({}), "an empty pack has nothing to eat")
	check(not Basics.has_food({"plant_fibre": 4, Basics.WEAPON: 1}), "fibre and a club are not food")
	for food in Needs.EAT_ORDER:
		check(Basics.has_food({food: 1}), "%s is food" % food)


func test_eats_and_waits_for_the_hunger_to_go_up() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = 100.0
	b.step = "eat"
	net.needs_changed.emit({"hunger": 60, "thirst": 98})
	net.inventory_changed.emit({"berries": 2})
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["eat"]], "food in the pack: the F key's eat")
	net.place_result.emit("eat", true, "", "You eat berries.")
	check_eq(b.step, "eat", "the yes alone is not the meal")
	net.needs_changed.emit({"hunger": 70, "thirst": 98})
	b.on_play(0.1)
	check(b.times.has("eat"), "hunger went up: the meal is timed")
	check_eq(b.step, "bow", "and the bow and the hunt come next")
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	_free_fakes()


func test_a_full_character_cannot_eat_and_says_why() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = 100.0
	b.step = "eat"
	net.needs_changed.emit({"hunger": 100, "thirst": 100})
	net.inventory_changed.emit({"berries": 1})
	b.on_play(0.1)
	net.place_result.emit("eat", false, "full", "You're not hungry.")
	check_eq(b.step, "done", "a refused meal ends the run")
	check(str(b.why).contains("hunger-start"), "and points at the server flag: %s" % b.why)
	_free_fakes()


func test_a_refused_spot_turns_and_tries_again() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = 100.0
	b.step = "camp"
	net.inventory_changed.emit({"workbench": 1, "ash_wood": 2, "pine_wood": 2, "stone": 4})
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["workbench"]], "the bench in the pack: set it down")
	var yaw: float = bot.yaw
	net.place_result.emit("workbench", false, "node", "Not on top of something you could gather.")
	check(absf(angle_difference(yaw, bot.yaw)) > 1.0, "a refused spot turns the bot")
	check(not b.placed.has("workbench"), "and nothing is set down")
	bot.elapsed += Basics.PLACE_SETTLE + 0.1
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["workbench"]], "then it tries again")
	net.place_result.emit("workbench", true, "", "")
	check(b.placed.has("workbench"), "set down")
	net.inventory_changed.emit({"ash_wood": 2, "pine_wood": 2, "stone": 4})
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_craft", ["campfire"]], "then the fire is made at the bench")
	_free_fakes()


func test_a_new_character_can_start_hungry_only_by_flag() -> void:
	var Server := load("res://server/server.gd")
	check_eq(Server.parse_hunger_start({}), -1.0, "unset: new characters start full, as on Railway")
	check_eq(Server.parse_hunger_start({"hunger-start": "60"}), 60.0, "--hunger-start=60")
	check_eq(Server.parse_hunger_start({"hunger-start": "500"}), Needs.MAX, "clamped to full")
	check_eq(Server.parse_hunger_start({"hunger-start": true}), -1.0, "a bare flag is no number")
	check_eq(Server.parse_hunger_start({"hunger-start": "lots"}), -1.0, "junk is off")


func test_the_bow_and_its_arrows() -> void:
	var want := {}
	for recipe in [Basics.BOW, "campfire"]:
		for item in Crafting.RECIPES[recipe].needs:
			want[item] = int(want.get(item, 0)) + int(Crafting.RECIPES[recipe].needs[item])
	var crafts := Basics.arrow_crafts({})
	check_eq(crafts * int(Crafting.RECIPES[Weapons.ARROW].makes), Basics.ARROWS, "ARROWS is whole crafts of arrows")
	for item in Crafting.RECIPES[Weapons.ARROW].needs:
		want[item] = int(want.get(item, 0)) + int(Crafting.RECIPES[Weapons.ARROW].needs[item]) * crafts
	check_eq(Basics.bow_short({}), want, "an empty pack is short the bow and every arrow")
	check_eq(Basics.bow_short(want), {}, "enough for all: nothing short")
	check_eq(Basics.bow_short({Basics.BOW: 1, "campfire": 1, Weapons.ARROW: Basics.ARROWS}), {}, "made: nothing short")
	check_eq(Basics.arrow_crafts({Weapons.ARROW: Basics.ARROWS - 1}), 1, "one short: one more craft")
	check(bool(Crafting.RECIPES[Basics.BOW].bench), "the bow is made at the bench")
	check(not bool(Crafting.RECIPES[Weapons.ARROW].bench), "arrows are made in hand")
	check(Weapons.ranged(Basics.BOW) and HandBar.holdable(Basics.BOW), "the bow shoots and goes on the bar")
	for item in want:
		check(item in ["ash_wood", "pine_wood", "stone", "plant_fibre"], "%s is on the island (trees, rock, scrub)" % item)


func test_shoots_from_outside_the_alert_ring_and_inside_the_flight() -> void:
	check(Basics.SHOOT_FROM > Wildlife.ALERT_RADIUS, "the grazer doesn't look up at us")
	check(Basics.SHOOT_FROM < Weapons.reach(Basics.BOW, Basics.DRAW), "a full draw flies that far")
	check(Weapons.damage(Basics.BOW, Basics.DRAW) >= Wildlife.max_hp("grazer"), "one full draw brings a grazer down")
	check(Wildlife.drops("grazer").any(func(d): return d[0] == "raw_meat"), "a grazer gives raw meat")
	check(Needs.COOKS.get("raw_meat", "") == "cooked_meat" and Needs.EAT_ORDER[0] == "cooked_meat",
		"raw meat cooks, and the cooked meat is eaten first")
	check(Basics.COOK_STOP + Campfires.PLACE_DISTANCE < Campfires.WARM_RADIUS, "back where we set the fire down, we cook at it")
	var at := Basics.lead(Vector3(1, 2, 3), Vector2(2, -1), 0.5)
	check(at.is_equal_approx(Vector3(2, 2, 2.5)), "aims where it will be at the end of the draw")


func test_a_bar_slot_for_the_bow() -> void:
	check_eq(Basics.bar_slot_for(PackedStringArray(["wooden_pickaxe", "wooden_club", "", ""]), [Basics.WEAPON, Basics.BOW]), 2, "an empty slot first")
	check_eq(Basics.bar_slot_for(PackedStringArray(["wooden_pickaxe", "wooden_club", "stone_axe", "torch"]), [Basics.WEAPON, Basics.BOW]), 0, "else one holding nothing we need")
	check_eq(Basics.bar_slot_for(PackedStringArray([]), [Basics.WEAPON]), 0, "no bar yet: the first")


func test_every_herd_has_a_home() -> void:
	var homes := Basics.herd_homes([{"herd": 1, "home": Vector3(5, 0, 5)}, {"herd": 0, "home": Vector3(1, 0, 1)}, {"herd": 1, "home": Vector3(5, 0, 5)}])
	check_eq(homes, [Vector3(1, 0, 1), Vector3(5, 0, 5)], "one home a herd, in herd order")


func test_hunts_cooks_and_eats() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = 200.0
	b.step = "bow"
	b._bench_at = Vector3.ZERO
	b._fire_at = Vector3(0, 0, 2)
	net.needs_changed.emit({"hunger": 66, "thirst": 90})
	net.inventory_changed.emit({Basics.BOW: 1, "campfire": 1, Weapons.ARROW: Basics.ARROWS})
	net.campfires_changed.emit(PackedFloat32Array([1.0, 0.0, 0.0, 3.0, 300.0]))
	net.hands_changed.emit(PackedStringArray(["wooden_pickaxe", "wooden_club", "", ""]), 1)
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_hand_set", [2, Basics.BOW]], "the bow goes on the bar's empty slot")
	net.hands_changed.emit(PackedStringArray(["wooden_pickaxe", "wooden_club", Basics.BOW, ""]), 2)
	b.on_play(0.1)
	check_eq(b.step, "hunt", "bow in hand: the hunt")
	# A grazer grazing 12 m to the north: we stand, settle and loose a full draw at it.
	var g := PackedFloat32Array([4.0, 0.0, 12.0, 0.0, float(Wildlife.STATES.find("graze"))])
	net.wildlife_changed.emit(g)
	b.on_play(0.1)
	check_eq(bot.move, Vector2.ZERO, "inside SHOOT_FROM: we stand")
	bot.elapsed += Basics.SHOT_SETTLE + 0.05
	net.wildlife_changed.emit(g)
	b.on_play(0.1)
	var last: Array = bot.sent.back()
	check_eq(last[0], "c2s_attack", "then shoot")
	check_eq(last[1][0], Basics.DRAW, "a full draw")
	check(absf(angle_difference(float(last[1][1]), 0.0)) < 0.05, "aimed at it")
	net.swing_begun.emit(7, Basics.BOW, Basics.DRAW, 1.3)
	check_eq(b.shots, 1, "the shot is counted")
	net.swing_landed.emit(7, Basics.DRAW, [4])
	net.inventory_changed.emit({Basics.BOW: 1, "campfire": 1, Weapons.ARROW: Basics.ARROWS - 1, "hide": 1, "raw_meat": 2})
	b.on_play(0.1)
	check(b.times.has("hunt") and b.step == "cook", "raw meat in the pack: the hunt is timed")
	b.on_play(0.1)
	check(bot.move != Vector2.ZERO, "walks back to the camp's fire, near and burning")
	check_eq(b.fire_for_cook, "camp")
	bot.my_pos = Vector3(0, 0, 2)
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["cook"]], "at the fire: cook")
	net.place_result.emit("cook", true, "", "You cook 2 meat.")
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["cook"]], "the yes came first: wait for the pack, never cook twice")
	net.inventory_changed.emit({Basics.BOW: 1, "cooked_meat": 2})
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["eat"]], "then eat it")
	net.place_result.emit("eat", true, "", "You eat cooked meat.")
	net.needs_changed.emit({"hunger": 100, "thirst": 90})
	b.on_play(0.1)
	check(b.times.has("cook"), "hunger up: the cooked meal is timed")
	check_eq(b.step, "done", "and the run is over")
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	_free_fakes()


## CI, 2026-12-15 (two runs, one landing): 200 s walking at one grazer, 46 detours, no shot.
func test_a_stalk_that_gets_nowhere_shoots_long_or_gives_the_grazer_up() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	b.step = "hunt"
	b._hunt_from = 0.0
	b._meat_before = 0
	b._hands = PackedStringArray([Basics.BOW])
	b._held = 0
	b._pack = {Basics.BOW: 1, Weapons.ARROW: 4}
	bot.elapsed = 10.0
	# Grazer 4 grazes 40 m north and we never get nearer (something in the way).
	var far := PackedFloat32Array([4.0, 0.0, 40.0, 0.0, float(Wildlife.STATES.find("graze"))])
	net.wildlife_changed.emit(far)
	b.on_play(0.1)
	check(bot.move.y > 0.5, "stalks it")
	bot.elapsed += Basics.QUARRY_STUCK + 1.0
	net.wildlife_changed.emit(far)
	b.on_play(0.1)
	check(b._given_up.has(4) and b.quarries_given_up == 1, "no nearer in QUARRY_STUCK and too far to shoot: given up")
	check_eq(b._quarry, -1, "not stalked any more")
	net.wildlife_changed.emit(far)
	b.on_play(0.1)
	check(b._home_goal >= 0 and not b._homes_tried.has(b._home_goal), "with only it in view: on to a herd not tried")
	# Grazer 5, 22 m off, the same: within SHOOT_FAR the bot shoots from where it stalled.
	var near := PackedFloat32Array([5.0, 0.0, 22.0, 0.0, float(Wildlife.STATES.find("graze"))])
	net.wildlife_changed.emit(near)
	b.on_play(0.1)
	check_eq(b._quarry, 5, "the next one")
	bot.elapsed += Basics.QUARRY_STUCK + 1.0
	net.wildlife_changed.emit(near)
	b.on_play(0.1)
	check(b._far_shot, "stalled within SHOOT_FAR: a long shot")
	check_eq(bot.move, Vector2.ZERO, "standing for it")
	bot.elapsed += Basics.SHOT_SETTLE + 0.05
	net.wildlife_changed.emit(near)
	b.on_play(0.1)
	check_eq(bot.sent.back()[0], "c2s_attack", "and loosed")
	check(Basics.SHOOT_FAR < Weapons.reach(Basics.BOW, Basics.DRAW), "a long shot is still inside a full draw's flight")
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	_free_fakes()


func test_nothing_in_view_walks_to_a_herd() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	b.step = "hunt"
	b._hunt_from = 0.0
	b._meat_before = 0
	b._hands = PackedStringArray([Basics.BOW])
	b._held = 0
	b._pack = {Basics.BOW: 1, Weapons.ARROW: 4}
	bot.elapsed = 10.0
	check_eq(b.shots, 0)
	b.on_play(0.1)
	check(not bot.sent.any(func(m): return m[0] == "c2s_attack"), "nothing in view: no shot")
	check(bot.move != Vector2.ZERO and b._home_goal >= 0, "but a walk to the nearest herd's home")
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	_free_fakes()


func test_a_camp_fire_far_off_or_burning_out_sets_the_carried_one_down() -> void:
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	bot.elapsed = 300.0
	b.step = "cook"
	b._fire_at = Vector3(0, 0, 200)
	net.campfires_changed.emit(PackedFloat32Array([1.0, 0.0, 0.0, 201.0, 300.0]))
	net.inventory_changed.emit({"campfire": 1, "raw_meat": 2})
	b.on_play(0.1)
	check_eq(b.fire_for_cook, "carried", "200 m off: set the carried fire down here")
	bot.elapsed += 1.0
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["campfire"]], "the B key's set down")
	bot.my_pos = Vector3(50, 0, 50)
	net.place_result.emit("campfire", true, "", "")
	check(b.placed.has("carried") and b._fire_at == Vector3(50, 0, 50), "down where we stand")
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", ["cook"]], "and we cook at it")
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	_free_fakes()


func test_no_herd_in_reach_fails_the_run_and_says_why() -> void:
	check_eq(Basics.nearest_herd_m(Vector3(0, 5, 0), [Vector3(300, 0, 400), Vector3(0, 0, 900)]), 500.0, "flat metres to the nearest home")
	check_eq(Basics.nearest_herd_m(Vector3.ZERO, []), INF, "no herds: none in reach")
	var made := _behaviour({"basics": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	for s in Basics.STEPS:
		if s not in ["bow", "hunt", "cook"]:
			b.times[s] = 1.0
	b.pack_grew = true
	b.step = "bow"
	bot.elapsed = 200.0
	bot.my_pos = Vector3(1.0e6, 0.0, 1.0e6) # far past every herd
	b._bench_at = bot.my_pos
	net.inventory_changed.emit({Basics.BOW: 1, "campfire": 1, Weapons.ARROW: Basics.ARROWS})
	net.hands_changed.emit(PackedStringArray([Basics.BOW]), 0)
	b.on_play(0.1)
	check(b.times.has("bow"), "the bow is made and timed")
	check_eq(b.step, "done", "but with no herd in reach the run ends there")
	check(b.skipped.is_empty(), "nothing is skipped: %s" % b.skipped)
	check(bot.failures.size() == 1 and str(bot.failures[0]).contains("no herd within"), "a failure, saying why: %s" % [bot.failures])
	check(not b.times.has("hunt") and not b.times.has("cook"), "the hunt and the cook never played")
	_free_fakes()


## The basics run plays generator v4 (run_bot_test.BASICS_WORLD, seed 1126): from every landing,
## the camp at the nearest ruin has a herd's home within HUNT_REACH, so the hunt can fail when it
## doesn't play rather than be skipped. Seeds 7 and 42 too, so a move off 1126 stays safe.
func test_every_landing_has_a_herd_in_reach() -> void:
	for s in [1126, 7, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var homes := Basics.herd_homes(Wildlife.spawns())
		for l in WorldGen.landings():
			var camp: Dictionary = Ruins.nearest(Vector3(l.x, 0.0, l.y))
			check(not camp.is_empty(), "seed %d: a ruin near landing %s" % [s, l])
			if camp.is_empty():
				continue
			var herd := Basics.nearest_herd_m(camp.pos, homes)
			check(herd <= Basics.HUNT_REACH, "seed %d: from %s (nearest ruin to landing %s) a herd within %.0f m (nearest %.0f m)"
				% [s, Ruins.title(camp), l, Basics.HUNT_REACH, herd])
	WorldGen.reset()


## The bow and its arrows want plant fibre after the camp's gathering has stripped the scrub
## close by: a run that washed up on seed 1126's east beach found nothing left within 140 m
## and stopped short of the bow (PR #671's bot test). From every landing's camp, enough dry
## scrub lies within the bot's widest search for the bow and arrows (two fibre a gather).
func test_every_camp_has_scrub_for_the_bow_in_reach() -> void:
	var reach: float = Basics.SEARCH_RADII[Basics.SEARCH_RADII.size() - 1]
	for s in [1126, 7, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for l in WorldGen.landings():
			var camp: Dictionary = Ruins.nearest(Vector3(l.x, 0.0, l.y))
			if camp.is_empty():
				continue
			var scrub := 0
			for n in ResourceNodes.near(camp.pos, reach):
				if str(n.kind) == "scrub" and Basics._dry(n.pos):
					scrub += 1
			check(scrub >= 4, "seed %d: dry scrub within %.0f m of the camp for landing %s (%d)" % [s, reach, l, scrub])
	WorldGen.reset()


## A far node gets the time to walk there; a near one still gets the old floor.
func test_a_far_node_gets_time_to_walk_to() -> void:
	check_eq(Basics.walk_allowance(Vector3.ZERO, Vector3(10.0, 0.0, 0.0)), Basics.NODE_WALK_TIMEOUT, "a near node: the floor")
	var far := Basics.walk_allowance(Vector3.ZERO, Vector3(0.0, 5.0, 320.0))
	check(far >= 320.0 / GameConfig.WALK_SPEED * 1.5, "320 m away: time for the walk and its detours (%.0f s)" % far)
