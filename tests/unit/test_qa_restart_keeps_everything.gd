extends TestCase
## Hard rules 1 and 6 (qa backlog, "a restart and a wipe in the middle"): a server stopped and
## started again on the same store gives every character back exactly as it was: pack and its
## layout, look, hand bar, wear, a knock-down sack, a placed workbench, needs, nights survived
## and old XP (kept untouched, never read). The wipe half is test_world_wipes.gd's end to end.

const ServerScript := preload("res://server/server.gd")
const KEPT := ["name", "appearance_seed", "inventory", "skills", "look", "hunger", "thirst", "pack",
	"bench", "sack", "days_survived", "best_days", "night_seen", "hands", "wear"]


func _store(path: String) -> JsonStore:
	var st := JsonStore.new()
	st.path = path
	st.open()
	return st


func _server(st: PlayerStore) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = st
	srv.use_world(WorldGen.parse(""))
	srv.load_structures() # what start() does once the store is open (Building 2)
	return srv


func _login(srv: Node, id: int, name: String) -> Dictionary:
	srv._on_peer_connected(id)
	srv._on_login(id, GameConfig.PROTOCOL_VERSION, name, "hunter22pass")
	check(srv.sessions.has(id) and srv.sessions[id].logged_in, "%s logged in" % name)
	return srv.sessions[id].character


func test_a_restart_gives_everything_back() -> void:
	var path := "user://test_restart_%d/players.json" % Time.get_ticks_usec()
	var srv := _server(_store(path))
	var ch := _login(srv, 1, "Fern")
	# A real evening's worth of state, through the server's own paths.
	ch.skills = {"woodcutting": 340} # old XP from before 2026-11-26: kept, never read
	srv.give_item(1, "wooden_spear", 1) # on the bar and in hand
	srv.give_item(1, "ash_wood", 27)
	srv.give_item(1, "stone", 9)
	srv.give_item(1, "berries", 4)
	srv.wear_use(1, "wooden_spear")
	srv.wear_use(1, "wooden_spear")
	srv.pack_move(1, "stone", 0, PackGrid.COLS - 1, PackGrid.ROWS - 1, false)
	var look := Appearance.DEFAULT.duplicate()
	look.hair = 2
	check_eq(srv.set_look(1, look), "", "a look saved")
	srv.give_item(1, "workbench", 1)
	var bench: Dictionary = srv.bench_request(1)
	check(bench.ok, "a workbench set down: %s" % [bench])
	srv.knock_down(1) # half the two biggest stacks go in a sack where Fern fell
	check(not srv.sack_of(1).is_empty(), "a sack lies out")
	ch.hunger = 61.0
	ch.thirst = 47.0
	ch.days_survived = 3
	ch.best_days = 5
	var before := CharacterData.normalize(ch.duplicate(true))
	var pos_before := CharacterData.position(ch)

	srv._save_all() # what shutdown() does before it quits
	srv.store.close()
	srv.free()

	var again := _server(_store(path))
	check_eq(Benches.count(again.benches), 1, "the workbench stands again before its owner is back (Building 2)")
	var back := _login(again, 1, "Fern")
	var after := CharacterData.normalize(back.duplicate(true))
	for k in KEPT:
		check_eq(after[k], before[k], "%s survives the restart" % k)
	check(CharacterData.position(back).distance_to(pos_before) < 0.05, "where Fern stood: %s vs %s" % [CharacterData.position(back), pos_before])
	check(not again.sack_of(1).is_empty(), "the sack still lies out")
	check_eq(Benches.count(again.benches), 1, "the workbench stands again when its owner is back")
	check_eq(again.held_of(1), "wooden_spear", "the spear still in hand")
	check_eq(Wear.used(again.wear_of(1), "wooden_spear"), 2, "and still as worn")
	again.use_world(WorldGen.parse(""))
	again.free()
