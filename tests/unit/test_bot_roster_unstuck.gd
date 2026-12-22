extends TestCase
## gameplay_roster_v5's "already in Spawn Meadow" check (image test, PR #722 CI 2026-12-19 and
## once before on 2026-12-15: "told we're in Spawn Meadow 48.7 m from spawn"). The server
## measures from where it has us when the ask lands, the bot from its last snapshot; a death or
## respawn between the two put us home before the bot heard. The bot now judges a far "already"
## on the next snapshot, from WorldGen's spawn point as the server does. Driven with the cloth
## test's fake bot, no server.

const RosterBehaviour := preload("res://tests/bot_test/behaviours/gameplay_roster_v5.gd")
const Fakes := preload("res://tests/unit/test_bot_gloam_cloth_pickup.gd")

var _made: Array = []


## A behaviour whose fake bot stands `far` m out from spawn on +x and has just asked.
func _asked_from(far: float) -> Array:
	var b = RosterBehaviour.new()
	var bot = Fakes.FakeBot.new()
	b.bot = bot
	b.name = "gameplay_roster_v5"
	_made.append(bot)
	var sp := WorldGen.spawn_point()
	bot.my_pos = Vector3(sp.x + far, sp.y, sp.z)
	b._ask()
	return [b, bot]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


func test_the_server_moved_us_home_before_we_heard() -> void:
	var made := _asked_from(48.7)
	var b = made[0]
	var bot = made[1]
	b._on_unstuck(false, "You're already in Spawn Meadow.", 0.0)
	var sp := WorldGen.spawn_point()
	bot.my_pos = Vector3(sp.x + 2.0, sp.y, sp.z) # the snapshot after: home
	b.on_snapshot(1, [])
	check_eq(bot.failures.size(), 0, "a far ask with a home snapshot after is not a wrong answer: %s" % [bot.failures])
	check_eq(b.already, 1, "counted as already")
	_free_fakes()


func test_still_far_on_the_next_snapshot_fails() -> void:
	var made := _asked_from(48.7)
	var b = made[0]
	var bot = made[1]
	b._on_unstuck(false, "You're already in Spawn Meadow.", 0.0)
	b.on_snapshot(1, [])
	check_eq(bot.failures.size(), 1, "still 48.7 m out after the answer: the server was wrong")
	b.on_snapshot(2, [])
	check_eq(bot.failures.size(), 1, "judged once, not on every snapshot")
	_free_fakes()


func test_near_spawn_is_fine_at_once() -> void:
	var made := _asked_from(5.0)
	var b = made[0]
	var bot = made[1]
	b._on_unstuck(false, "You're already in Spawn Meadow.", 0.0)
	bot.my_pos = Vector3(500.0, 0.0, 500.0)
	b.on_snapshot(1, [])
	check_eq(bot.failures.size(), 0, "asked from inside the meadow: nothing to judge later")
	_free_fakes()


func test_already_was_wrong() -> void:
	var far := GameConfig.UNSTUCK_NEAR + 10.0
	check(RosterBehaviour.already_was_wrong(far, far), "far, then far")
	check(not RosterBehaviour.already_was_wrong(far, 1.0), "far, then home")
	check(not RosterBehaviour.already_was_wrong(1.0, far), "asked from home")
