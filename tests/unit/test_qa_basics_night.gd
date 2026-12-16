extends TestCase
## The bot test's basics run, part 3, the first night (behaviour qa_basics_night,
## run_bot_test.run_basics_night): the day's bot comes back at dusk on the same save, lights a
## campfire at its own bench and lives through round 1's wave by it. Its rules here: where it
## stands and faces to light the fire, when round 1 is over, which walkers count as come to the
## fire, and the whole night played with fakes.

const Night := preload("res://tests/bot_test/behaviours/qa_basics_night.gd")
const Basics := preload("res://tests/bot_test/behaviours/qa_basics_run.gd")

## World seconds at nightfall (WorldClock.day_fraction is NIGHT_START here).
const NIGHTFALL := (WorldClock.NIGHT_START - WorldClock.START_FRACTION) * WorldClock.DAY_SECONDS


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
	var duration := 300.0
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
	signal benches_changed(entries: PackedFloat32Array)
	signal world_time(world_seconds: float)


var _made: Array = []


func _behaviour(args: Dictionary, script: Script = Night) -> Array:
	var b = script.new()
	var bot := FakeBot.new()
	bot.args = args
	b.bot = bot
	b.name = "qa_basics_night"
	var net := FakeNet.new()
	b.setup(net)
	_made.append_array([bot, net])
	return [b, bot, net]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


## One walker on the wire, hunting, at (x, z).
static func _walker_wire(id: int, x: float, z: float) -> PackedFloat32Array:
	var e := PackedFloat32Array([id, x, z, 0.0, Gloam.STATES.find("hunt"), 0.0, 0.0])
	e.resize(Gloam.WIRE_STRIDE)
	return e


func test_quiet_without_the_flag() -> void:
	for args in [{}, {"basics": true}]:
		var made := _behaviour(args)
		var b = made[0]
		b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "look": Basics.LOOK})
		b.on_play(0.1)
		b.on_finish()
		check(made[1].failures.is_empty(), "no --basics-night (%s): nothing is asked of the bot" % [args])
		check(b.stats.is_empty(), "no --basics-night: no stats")
		_free_fakes()
	# ... and the day's behaviour leaves a night bot alone.
	var day := _behaviour({"basics-night": true}, Basics)
	day[0].on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "look": {}})
	day[0].on_play(0.1)
	day[0].on_finish()
	check(day[1].failures.is_empty() and day[1].sent.is_empty(), "the day run doesn't play on the night bot")
	_free_fakes()


func test_the_night_comes_back_to_the_day_save() -> void:
	var made := _behaviour({"basics-night": true})
	made[0].on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": {}})
	check_eq(made[1].failures.size(), 1, "a fresh character at night means the day's save was lost")
	check_eq(made[0].step, "done", "and the night stops there")
	_free_fakes()


func test_the_fire_goes_down_clear_of_the_bench_and_we_can_make_it_there() -> void:
	check(Night.BENCH_STAND < Crafting.BENCH_RANGE, "standing there we craft at the bench")
	check(Night.BENCH_STAND + Campfires.PLACE_DISTANCE >= Benches.FIRE_CLEARANCE + 0.5,
		"facing away, the fire lands clear of the bench")
	check(Night.BENCH_STAND >= Campfires.BENCH_CLEARANCE, "and we stand clear of it too")
	var bench := Vector3(10.0, 2.0, 10.0)
	var stand := Night.bench_stand(bench, Vector3(30.0, 2.0, 10.0))
	check(stand.is_equal_approx(Vector3(10.0 + Night.BENCH_STAND, 2.0, 10.0)), "on our side of the bench: %s" % stand)
	var fire := Campfires.spot_in_front(stand, Night.away_from(bench, stand))
	check(is_equal_approx(Vector2(fire.x - bench.x, fire.z - bench.z).length(), Night.BENCH_STAND + Campfires.PLACE_DISTANCE),
		"facing away from the bench, the fire goes straight out from it: %s" % fire)
	check(Night.bench_stand(bench, bench).distance_to(bench) > Night.BENCH_STAND - 0.01, "standing on the bench: any side will do")
	check(Crafting.RECIPES[Night.FIRE].bench, "the campfire is made at a bench")


func test_round_one_ends_at_its_lull() -> void:
	check(not Night.in_first_lull(NIGHTFALL - 30.0, true), "dusk is not the lull")
	check(not Night.in_first_lull(NIGHTFALL + 10.0, true), "round 1's wave is not the lull")
	check(Night.in_first_lull(NIGHTFALL + Gloam.ROUND_WAVE + 1.0, true), "the lull after it is")
	check(Night.in_first_lull(NIGHTFALL + Gloam.ROUND_WAVE + Gloam.ROUND_LULL + 5.0, true), "and so is any later round")
	check(not Night.in_first_lull(NIGHTFALL + Gloam.ROUND_WAVE + 1.0, false), "a lull without the wave seen fought nothing")
	check(not Night.in_first_lull(NAN, true), "no clock yet: no lull")


func test_the_ring_holds_them_where_the_club_reaches() -> void:
	# The dead stop at FIRE_KEEPAWAY; one there counts as come to the fire, and the bot can
	# stand inside the ring and still reach it.
	check(Night.FIRE_GUARD > Gloam.FIRE_KEEPAWAY + Basics.STRIKE_RANGE, "a walker held at the ring is at our fire")
	check(Night.FIRE_HOLD + Basics.STRIKE_RANGE < Gloam.FIRE_KEEPAWAY, "standing by the fire, nothing at the ring reaches us")


func test_a_whole_first_night() -> void:
	var made := _behaviour({"basics-night": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	var camp := Vector3(40.0, 3.0, 30.0)
	var bench := Vector3(40.0, 3.0, 43.0)
	bot.my_pos = camp
	b.on_login(false, {"x": camp.x, "y": camp.y, "z": camp.z, "inventory": {}, "look": Basics.LOOK})
	check_eq(b.step, "fire", "back by its camp, the fire first")
	net.benches_changed.emit(PackedFloat32Array([3.0, bench.x, bench.y, bench.z, 0.0]))
	net.hands_changed.emit(PackedStringArray([Basics.WEAPON, Basics.BOW, "", ""]), 1)
	net.inventory_changed.emit(Crafting.RECIPES[Night.FIRE].needs.duplicate())
	net.world_time.emit(NIGHTFALL - 40.0)
	bot.elapsed = Basics.SETTLE + 0.1
	b.on_play(0.1)
	check(bot.move != Vector2.ZERO, "walks to its stand by the bench")
	bot.my_pos = Night.bench_stand(bench, camp)
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_craft", [Night.FIRE]], "at the bench: makes the campfire")
	net.craft_result.emit(Night.FIRE, true, "")
	net.inventory_changed.emit({Night.FIRE: 1})
	bot.elapsed += 0.1
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_craft", [Night.FIRE]], "turned away from the bench, it lets the turn reach the server")
	bot.elapsed += Basics.PLACE_SETTLE
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_place", [Night.FIRE]], "then sets it down")
	check(is_equal_approx(angle_difference(bot.yaw, Night.away_from(bench, bot.my_pos)), 0.0), "facing away from the bench")
	net.place_result.emit(Night.FIRE, true, "", "You set down a campfire.")
	check_eq(b.step, "night", "the fire caught: the night")
	check(b.times.has("fire") and b.fire_before_wave, "timed, and lit before the wave")
	var fire: Vector3 = b._fire
	# Round 1's wave: one walker comes to the ring, one stays out past it.
	net.world_time.emit(NIGHTFALL + 10.0)
	var at_ring := fire + Vector3(Gloam.FIRE_KEEPAWAY, 0.0, 0.0)
	var wire := _walker_wire(11, at_ring.x, at_ring.z)
	wire.append_array(_walker_wire(12, fire.x + 25.0, fire.z))
	net.gloam_changed.emit(wire)
	bot.elapsed += 0.5
	b.on_play(0.1)
	check(bot.move.x > 0.5, "steps out toward the walker at the ring")
	bot.my_pos = at_ring - Vector3(1.2, 0.0, 0.0)
	b.on_play(0.1)
	check_eq(bot.sent.back(), ["c2s_hand", [0]], "the day left the bow in hand: the club first")
	net.hands_changed.emit(PackedStringArray([Basics.WEAPON, Basics.BOW, "", ""]), 0)
	b.on_play(0.1)
	check_eq(bot.sent.back()[0], "c2s_attack", "and swings at it")
	net.gloam_struck.emit(7, "light", [11], [11])
	net.gloam_changed.emit(_walker_wire(12, fire.x + 25.0, fire.z))
	b.on_play(0.1)
	check(bot.move.x < -0.5, "then back to its fire")
	bot.my_pos = fire
	for i in 20:
		bot.elapsed += 0.5
		b.on_play(0.1)
	check_eq(b.calls, 0, "one has come: it holds its fire and calls no more")
	check_eq(b.step, "night", "the wave isn't over")
	# The lull.
	net.world_time.emit(NIGHTFALL + Gloam.ROUND_WAVE + 2.0)
	bot.elapsed += 0.5
	b.on_play(0.1)
	check(b.times.has("night"), "the lull with nothing at the fire: the night is played")
	check_eq(b.step, "done", "and the run is over")
	b.on_finish()
	check(bot.failures.is_empty(), "no failures: %s" % [bot.failures])
	check_eq(b.stats.came, 1, "one walker came to the fire")
	check_eq(b.stats.downs, 1, "and it went down")
	_free_fakes()


func test_a_call_goes_out_far_enough_to_be_heard() -> void:
	check_eq(Night.call_out(10.0), Night.CALL_OUT, "one near the ring: a step out")
	check(is_equal_approx(Night.call_out(35.0), 35.0 - Night.CALL_REACH), "one risen 35 m off: out till the swing's noise reaches it")
	check(35.0 - Night.call_out(35.0) < Gloam.NOISE_RADIUS, "inside the noise of a swing")
	check(Night.CALL_OUT_MAX + Gloam.NOISE_RADIUS >= Gloam.RISE_MAX, "a call from the furthest out reaches one risen as far as they rise")
	check_eq(Night.call_out(200.0), Night.CALL_OUT_MAX, "never further than CALL_OUT_MAX from the fire")
	check(47.2 - Night.call_out(47.2) < Gloam.NOISE_RADIUS, "one 47 m off (CI, 2026-12-14: 30 calls, none came) hears the call")
	for m in [54.2, 58.5, 62.0]: # CI, 2026-12-15: the nearest of the four seen, 30 calls, none came
		check(m - Night.call_out(m) < Gloam.NOISE_RADIUS, "one %.1f m off hears the call" % m)
	check(Night.CALL_OUT_MAX + Night.CALL_REACH < Gloam.CRUMBLE_RADIUS, "and it is called before it would crumble")
	check(Night.TOW_GAP < Gloam.SIGHT_NIGHT and Night.TOW_GAP > Gloam.GRAB_REACH + 2.0, "led home inside its sight, out of its grab")
	check(Night.CALL_BACK > Gloam.SIGHT_NIGHT and Night.CALL_BACK < Night.CALL_REACH, "back to the fire once it can see us, before it is on us")


func test_a_far_call_and_back_to_the_fire() -> void:
	var made := _behaviour({"basics-night": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	var fire := Vector3(40.0, 3.0, 30.0)
	bot.my_pos = fire
	b.on_login(false, {"x": fire.x, "y": fire.y, "z": fire.z, "inventory": {}, "look": Basics.LOOK})
	b._fire = fire
	b.step = "night"
	b.saw_wave = true
	bot.elapsed = Basics.SETTLE + 0.1
	net.hands_changed.emit(PackedStringArray([Basics.WEAPON, Basics.BOW, "", ""]), 0)
	net.world_time.emit(NIGHTFALL + 10.0)
	net.gloam_changed.emit(_walker_wire(21, fire.x + 50.0, fire.z))
	b.on_play(0.1)
	check(bot.move.x > 0.5, "one 50 m off: out toward it")
	bot.my_pos = fire + Vector3(Night.call_out(50.0), 0.0, 0.0)
	b.on_play(0.1)
	check_eq(bot.sent.back()[0], "c2s_attack", "and calls it from where the noise reaches")
	check_eq(b.calls, 1, "one call")
	net.gloam_changed.emit(_walker_wire(21, bot.my_pos.x + Night.CALL_BACK - 1.0, fire.z))
	bot.elapsed += 0.5
	b.on_play(0.1)
	check_eq(bot.move, Vector2.ZERO, "it heard and comes: wait for it, or it loses us on the way back")
	check(absf(bot.yaw - PI / 2.0) < 0.01, "facing it")
	net.gloam_changed.emit(_walker_wire(21, bot.my_pos.x + Night.TOW_GAP - 1.0, fire.z))
	bot.elapsed += 0.5
	b.on_play(0.1)
	check(bot.move.x < -0.5, "it is close behind: lead it back to the fire")
	_free_fakes()


func test_a_lull_with_walkers_still_at_the_fire() -> void:
	var made := _behaviour({"basics-night": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": Basics.LOOK})
	b.step = "night"
	b._fire = Vector3.ZERO
	b.saw_wave = true
	net.world_time.emit(NIGHTFALL + Gloam.ROUND_WAVE + 2.0)
	bot.elapsed = 50.0
	net.gloam_changed.emit(_walker_wire(21, Gloam.FIRE_KEEPAWAY, 0.0))
	b.on_play(0.1)
	check(not b.times.has("night"), "a walker still at the fire: not yet")
	bot.elapsed += Night.LULL_CLEAR + 1.0
	net.gloam_changed.emit(_walker_wire(21, Gloam.FIRE_KEEPAWAY, 0.0))
	b.on_play(0.1)
	check_eq(b.step, "done", "too long into the lull: the night is lost")
	check(str(b.why).contains("still at the fire"), "and says why: %s" % b.why)
	_free_fakes()


func test_knocked_down_loses_the_night() -> void:
	var made := _behaviour({"basics-night": true})
	var b = made[0]
	b.on_login(false, {"x": 0.0, "y": 0.0, "z": 0.0, "inventory": {}, "look": Basics.LOOK})
	b.step = "night"
	made[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	check_eq(b.step, "done", "knocked down: over")
	check(str(b.why).contains("night"), "during the night step: %s" % b.why)
	_free_fakes()


func test_a_bench_far_off_means_a_new_camp_here() -> void:
	var made := _behaviour({"basics-night": true})
	var b = made[0]
	var bot = made[1]
	var net = made[2]
	var camp := Vector3(0.0, 3.0, 0.0)
	bot.my_pos = camp
	b.on_login(false, {"x": camp.x, "y": camp.y, "z": camp.z, "inventory": {}, "look": Basics.LOOK})
	net.benches_changed.emit(PackedFloat32Array([3.0, Night.BENCH_WALK + 50.0, 3.0, 0.0, 0.0]))
	var pack := {}
	for item in Basics.CAMP:
		for need in Crafting.RECIPES[item].needs:
			pack[need] = int(pack.get(need, 0)) + int(Crafting.RECIPES[item].needs[need])
	net.inventory_changed.emit(pack)
	bot.elapsed = Basics.SETTLE + 0.1
	b.on_play(0.1)
	check(b.new_camp, "the day's bench is past BENCH_WALK: camp again here")
	check_eq(bot.sent.back(), ["c2s_craft", ["workbench"]], "a new workbench in hand first")
	check_eq(bot.move, Vector2.ZERO, "without walking off to the old one")
	_free_fakes()
