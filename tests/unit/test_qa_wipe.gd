extends TestCase
## The bot test's wipe in the middle (run_bot_test.run_wipe): the server's test clock
## (--wipe-in), the lines the wipe bots listen for, how a bot judges the island it washes up on,
## and how wipe_snapshot.gd names the two islands.

const ServerScript := preload("res://server/server.gd")
const BotScript := preload("res://tests/bot_test/bot.gd")
const Behaviour := preload("res://tests/bot_test/behaviours/qa_wipe.gd")
const Snapshot := preload("res://tests/bot_test/wipe_snapshot.gd")


func test_the_wipe_test_clock_is_read_from_the_command_line_only() -> void:
	check_eq(ServerScript.parse_wipe_in({}), -1, "unset: the real date")
	check_eq(ServerScript.parse_wipe_in({"wipe-in": "95"}), 95)
	check_eq(ServerScript.parse_wipe_in({"wipe-in": " 7 "}), 7)
	check_eq(ServerScript.parse_wipe_in({"wipe-in": "-5"}), 0, "never in the past")
	check_eq(ServerScript.parse_wipe_in({"wipe-in": "soon"}), -1, "not a number: the real date")


func test_the_test_clock_puts_the_wipe_that_far_ahead() -> void:
	var real := int(Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 16, "hour": 5, "minute": 0, "second": 0}))
	var wipes_at := WipeSchedule.next_after(real)
	var srv: Node = ServerScript.new()
	srv.unix_offset = ServerScript.wipe_test_offset(wipes_at, real, 95)
	check_eq(real + srv.unix_offset, wipes_at - 95, "95 s before the wipe")
	check(srv.unix_offset > 0, "the date moves forward to the wipe")
	srv.test_unix = real
	check_eq(srv.now_unix(), real, "a unit test's own date still wins")
	srv.free()


func test_the_bot_listens_for_the_servers_own_lines() -> void:
	check_eq(BotScript.WIPE_TEXT, ServerScript.WIPE_TEXT, "the line the wipe sends everyone off with")
	check_eq(Behaviour.WASHED_UP_TEXT, ServerScript.WASHED_UP_TEXT, "the line a wiped player comes back to")
	check(BotScript.WIPE_OFFLINE_BACK > 65.0, "the offline bot comes back after the wipe (at most 65 s after the warning)")


func test_a_new_island_has_a_new_seed_on_the_newest_generator() -> void:
	var old := {"seed": 1126, "size_m": 1500.0, "gen_version": 4}
	var new := {"seed": 77, "size_m": 1500.0, "gen_version": WorldGen.LATEST}
	check_eq(Behaviour.new_world_problem(old, new), "")
	check(Behaviour.new_world_problem({}, new) != "", "the old island was never seen")
	var same := new.duplicate()
	same.seed = 1126
	check(Behaviour.new_world_problem(old, same).contains("old seed"), "the old seed")
	var older := new.duplicate()
	older.gen_version = WorldGen.LATEST - 1
	check(Behaviour.new_world_problem(old, older).contains("generator"), "an older generator")
	var bigger := new.duplicate()
	bigger.size_m = 3000.0
	check(Behaviour.new_world_problem(old, bigger).contains("across"), "another size")


func test_a_pack_is_the_items_with_a_count() -> void:
	check_eq(Behaviour.held({"arrow": 10, "stone": 0, "short_bow": 1}), {"arrow": 10, "short_bow": 1})
	check_eq(Behaviour.held({"stone": 0}), {}, "rows kept at 0 are an empty pack")
	check_eq(Snapshot.held({"arrow": 3, "torch": 0}), {"arrow": 3})


func test_the_landing_is_the_one_a_wipe_gives_that_name() -> void:
	var was := WorldGen.config()
	WorldGen.apply({"seed": 31, "size_m": 1500.0, "gen_version": WorldGen.LATEST})
	var ch := {"name": "bot1_wipeOn", "inventory": {}, "x": 0.0, "y": 0.0, "z": 0.0, "world_id": 1}
	var key := hash(str(ch.name).to_lower()) & 0x7FFFFFFF
	var p := Terrain.clamp_to_world(WorldGen.landing_for(key))
	check(Behaviour.landing_off("bot1_wipeOn", p) < 0.01, "at its landing")
	check(Behaviour.landing_off("bot1_wipeOn", p + Vector3(10.0, 0.0, 0.0)) > 9.9, "10 m off it")
	WorldGen.apply(was)


func test_the_snapshot_reads_the_islands_as_the_log_names_them() -> void:
	check_eq(Snapshot.parse_world("1:1126:4:1500"), {"id": 1, "spec": "1126:4:1500"})
	check_eq(Snapshot.parse_world("7:847668310:4:1500"), {"id": 7, "spec": "847668310:4:1500"})
	check_eq(Snapshot.parse_world("1126:4:1500"), {}, "no world id")
	check_eq(Snapshot.parse_world("x:1:4:1500"), {}, "not a number")
