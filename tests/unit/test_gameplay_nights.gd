extends TestCase
## Basics 2: days survived (Nights; roadmap Phase 2). A night counts if you were online for
## part of it and never went down in it; counted at dawn (or your next login), saved on the
## character (migration 0011), sent in s2c_needs. A knock-down ends the run, a wipe starts a new
## one, and the best run is kept for good.

const ServerScript := preload("res://server/server.gd")
const DAY := WorldClock.DAY_SECONDS


## World seconds at `fraction` of day `day` (day 1 starts at world second 0 at sunrise).
static func _at(day: int, fraction: float) -> float:
	return (float(day - 1) + fraction - WorldClock.START_FRACTION) * DAY


func _server(players: Dictionary) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	for id in players:
		var ch := CharacterData.normalize({"name": players[id]})
		ch.x = 40.0
		ch.z = 40.0
		ch.y = Terrain.height(40.0, 40.0)
		srv.sessions[id] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
			"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
			"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


## Sets the server's clock to `fraction` of some day, and returns the offset used.
func _clock_to(srv: Node, fraction: float) -> float:
	srv.clock_offset = fposmod(fraction - WorldClock.day_fraction(WorldClock.now_seconds()), 1.0) * DAY
	return srv.clock_offset


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if m[0] == id and m[1] == method:
			out.append(m[2])
	return out


func _run(srv: Node, ticks: int) -> void:
	for i in ticks:
		srv.test_now += GameConfig.TICK_DT
		srv._tick()


func test_night_ids_name_the_morning_that_ends_them() -> void:
	check_eq(Nights.night_id(_at(4, 0.80)), 5, "the evening of day 4 is the night before day 5")
	check_eq(Nights.night_id(_at(5, 0.10)), 5, "and so is the small hours of day 5")
	check_eq(Nights.last_night_id(_at(5, 0.10)), 4, "during night 5, the last one that ended is 4")
	check_eq(Nights.last_night_id(_at(5, 0.5)), 5, "at noon on day 5, night 5 is over")
	check_eq(Nights.last_night_id(_at(5, 0.74)), 5, "and still at dusk")


func test_a_night_you_were_out_in_counts_at_dawn() -> void:
	var ch := CharacterData.normalize({"name": "Ash"})
	check(not Nights.tick(ch, _at(3, 0.5)), "nothing at noon")
	check_eq(int(ch.night_seen), 0, "and no night is marked by day")
	check(not Nights.tick(ch, _at(3, 0.9)), "nothing yet at night")
	check_eq(int(ch.night_seen), 4, "but the night is marked")
	check(not Nights.tick(ch, _at(4, 0.2)), "still nothing just before dawn")
	check(Nights.tick(ch, _at(4, 0.23)), "counted at dawn")
	check_eq(Nights.days(ch), 1)
	check_eq(Nights.best(ch), 1)
	check_eq(int(ch.night_seen), 0, "and cleared")
	check(not Nights.tick(ch, _at(4, 0.24)), "a night counts once")
	Nights.tick(ch, _at(4, 0.85))
	Nights.tick(ch, _at(5, 0.3))
	check_eq(Nights.to_wire(ch), {"days": 2, "best_days": 2}, "two nights, two days")


func test_logging_out_before_dawn_counts_at_the_next_login() -> void:
	var ch := CharacterData.normalize({"name": "Ash"})
	Nights.tick(ch, _at(2, 0.95)) # online for part of the night, then gone
	check(Nights.tick(ch, _at(6, 0.5)), "back days later: that night counts")
	check_eq(Nights.days(ch), 1, "only the one you were out in")
	ch.night_seen = 99 # a clock that ran backwards
	check(not Nights.tick(ch, _at(6, 0.5)), "a night from the future never counts")
	check_eq(int(ch.night_seen), 0, "and is cleared")


func test_going_down_ends_the_run_and_the_night() -> void:
	var ch := CharacterData.normalize({"name": "Ash", "days_survived": 3, "best_days": 5})
	Nights.tick(ch, _at(7, 0.8))
	Nights.down(ch, _at(7, 0.85))
	check_eq(Nights.days(ch), 0, "the run is over")
	check_eq(Nights.best(ch), 5, "the best stays")
	check_eq(int(ch.night_seen), -8, "this night is spoiled")
	check(not Nights.tick(ch, _at(7, 0.9)), "living on through it doesn't win it back")
	check_eq(int(ch.night_seen), -8, "it stays spoiled until it ends")
	check(not Nights.tick(ch, _at(8, 0.3)), "nothing at its dawn")
	check_eq(int(ch.night_seen), 0)
	Nights.tick(ch, _at(8, 0.8))
	check(Nights.tick(ch, _at(9, 0.25)), "the next night counts again")
	check_eq(Nights.days(ch), 1)
	# A fall by day: the night before it still counted first, and the run then ends.
	var day := CharacterData.normalize({"name": "Bryn", "days_survived": 2, "night_seen": 4})
	Nights.down(day, _at(4, 0.5))
	check_eq(Nights.best(day), 3, "the night that ended before the fall counted toward the best")
	check_eq(Nights.days(day), 0)
	check_eq(int(day.night_seen), 0)


func test_a_best_run_outlives_a_wipe() -> void:
	var ch := CharacterData.normalize({"name": "Ash", "days_survived": 9, "best_days": 4, "night_seen": 12})
	Nights.new_world(ch)
	check_eq(Nights.to_wire(ch), {"days": 0, "best_days": 9}, "a new island, a new run, the best kept")
	check_eq(int(ch.night_seen), 0)


func test_an_old_save_starts_at_zero_and_the_migration_only_adds() -> void:
	var ch := CharacterData.normalize({"name": "Old", "sack": ""})
	check_eq([ch.days_survived, ch.best_days, ch.night_seen], [0, 0, 0], "a save from before migration 0011")
	var row := CharacterData.from_pg_row({"id": 1, "name": "Old"})
	check_eq([row.days_survived, row.best_days, row.night_seen], [0, 0, 0], "a row without the columns")
	var now := CharacterData.from_pg_row({"id": 1, "name": "New", "days_survived": "3", "best_days_survived": 7, "night_seen": -12})
	check_eq([now.days_survived, now.best_days, now.night_seen], [3, 7, -12], "a row with them")
	var mig := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../db/migrations/0011_character_days_survived.sql"))
	for col in ["days_survived", "best_days_survived", "night_seen"]:
		check(mig.contains("ADD COLUMN IF NOT EXISTS %s INTEGER NOT NULL DEFAULT 0" % col), "the migration adds %s" % col)
	for line in mig.split("\n"):
		if not line.strip_edges().begins_with("--"):
			check(not line.to_upper().contains("DROP") and not line.to_upper().contains("RENAME"), "and drops nothing: %s" % line)
	var store := JsonStore.new()
	store.path = OS.get_cache_dir().path_join("aimmo_nights_test_%d.json" % Time.get_ticks_usec())
	check(store.open(), "a json store opens")
	var acc := store.create_account("Keeper", "keeper", "x")
	var saved := store.load_or_create_character(acc)
	saved.days_survived = 4
	saved.best_days = 6
	saved.night_seen = 10
	check(store.save_character(saved), "saved")
	var back := JsonStore.new()
	back.path = store.path
	back.open()
	var again := back.load_or_create_character(acc)
	check_eq([again.days_survived, again.best_days, again.night_seen], [4, 6, 10], "the json store keeps all three")
	DirAccess.remove_absolute(store.path)


func test_the_server_counts_at_dawn_and_says_so_in_needs() -> void:
	var srv := _server({1: "Ash", 2: "Bryn"})
	var off := _clock_to(srv, 0.21)
	_run(srv, 2)
	var night: int = int(srv.sessions[1].character.night_seen)
	check(night > 0, "out at night: the night is marked")
	srv.test_outbox.clear()
	srv.clock_offset = off + 0.02 * DAY # dawn
	_run(srv, 2)
	check_eq(Nights.days(srv.sessions[1].character), 1, "dawn counts it")
	var wires := _sent(srv, 1, "s2c_needs")
	check_eq(wires.size(), 1, "and the count goes out once")
	check_eq(int(wires[0][0].days), 1)
	check_eq(int(wires[0][0].best_days), 1)
	check(wires[0][0].has("hunger") and wires[0][0].has("thirst"), "alongside the needs")
	check_eq(srv.needs_wire(srv.sessions[2].character).days, 1, "Bryn was out too")
	srv.free()


func test_a_knock_down_at_night_spoils_it_on_the_server() -> void:
	var srv := _server({1: "Ash"})
	srv.sessions[1].character.days_survived = 2
	srv.sessions[1].character.best_days = 2
	var off := _clock_to(srv, 0.1)
	_run(srv, 1)
	srv.test_outbox.clear()
	srv.hurt(1, 500.0)
	var ch: Dictionary = srv.sessions[1].character
	check_eq(Nights.days(ch), 0, "the run ends")
	check(int(ch.night_seen) < 0, "and this night is spoiled")
	var wires := _sent(srv, 1, "s2c_needs")
	check(not wires.is_empty() and int(wires[-1][0].days) == 0 and int(wires[-1][0].best_days) == 2, "told at once, best kept")
	srv.clock_offset = off + 0.2 * DAY # well past dawn
	_run(srv, 2)
	check_eq(Nights.days(ch), 0, "dawn doesn't count a night you went down in")
	srv.free()


func test_the_dev_hook_counts_the_last_night() -> void:
	var srv := _server({1: "Ash"})
	_clock_to(srv, 0.5)
	check_eq(srv.vitals_command(1, "/vitals days"), "Days survived 0 (best 0).")
	check_eq(srv.vitals_command(1, "/vitals days night"), "Days survived 1 (best 1).", "a bot can live through a night at once")
	check_eq(int(_sent(srv, 1, "s2c_needs")[-1][0].days), 1, "and hears it in s2c_needs")
	srv.free()
