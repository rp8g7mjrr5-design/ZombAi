extends TestCase
## A workbench you build (Basics 2, Benches): made in your hands, set down with B (c2s_place
## "workbench", protocol v15), works like the spawn bench for everyone, one per player (a new
## one moves yours), saved on the character (characters.bench, migration 0009) and back in the
## world when you log in again; a wipe clears it.

const ServerScript := preload("res://server/server.gd")


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Somewhere a bench can go when you stand there facing yaw 0, away from the spawn bench.
func _open_spot(state: Dictionary = {}, from := Vector3(-30, 0, 30)) -> Vector3:
	var st := state if not state.is_empty() else Benches.new_state()
	for r in range(0, 200, 3):
		for a in 12:
			var ang := TAU * a / 12.0
			var x := from.x + cos(ang) * r
			var z := from.z + sin(ang) * r
			var at := Benches.spot_in_front(Vector3(x, 0, z), 0.0)
			if Benches.check_spot(st, "tester", at) == "":
				return Vector3(x, Terrain.height(x, z), z)
			if r == 0:
				break
	return from


func _server(players: Dictionary) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	for id in players:
		var ch := CharacterData.normalize({"name": "p%d" % id})
		var pos: Vector3 = players[id]
		ch.x = pos.x
		ch.y = pos.y
		ch.z = pos.z
		srv.sessions[id] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
			"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
			"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if m[0] == id and m[1] == method:
			out.append(m[2])
	return out


func test_a_hand_recipe_and_a_real_item() -> void:
	check(Inventory.is_item(Benches.ITEM), "a workbench is a real pack item")
	var r: Dictionary = Crafting.RECIPES[Benches.ITEM]
	check(not bool(r.bench), "made in your hands, anywhere")
	check(Crafting.RECIPE_ORDER.has(Benches.ITEM), "listed with the recipes")
	check_eq(Crafting.parse_recipe("bench"), Benches.ITEM, "/craft bench works")
	var inv := {"ash_wood": 4, "pine_wood": 4, "stone": 2}
	check_eq(Crafting.check(inv, Benches.ITEM, Vector3(900, 0, 900)), "", "far from any bench, it can still be made")
	check(ItemIcons.has_icon(Benches.ITEM), "it has its own icon")
	check_eq(PackGrid.stack_size(Benches.ITEM), 1, "one bench to a stack: it is big")
	check(Benches.PLACE_DISTANCE > Workbench.FOOTPRINT, "you never stand inside the bench you set down")


func test_a_placed_bench_counts_as_a_workbench() -> void:
	var st := Benches.new_state()
	var at := _open_spot(st)
	check(not Crafting.near_bench(at), "no bench here yet")
	var stone := {"wooden_axe": 1, "stone": 3, "plant_fibre": 2}
	check_eq(Crafting.check(stone, "stone_axe", at), "bench")
	var r := Benches.place(st, "Ash", at, 0.4)
	check(r.ok, "placed: %s" % [r])
	check_near(_flat(r.bench.pos, at), Benches.PLACE_DISTANCE, 0.001, "PLACE_DISTANCE in front")
	check_near(r.bench.pos.y, Terrain.height(r.bench.pos.x, r.bench.pos.z), 0.001, "on the ground")
	check_eq(str(r.bench.owner), "ash")
	Benches.publish(Benches.list(st))
	check(Crafting.near_bench(at), "standing where you set it down, you are at a workbench")
	check_eq(Crafting.check(stone, "stone_axe", at), "", "and the stone tier opens there")
	check_eq(Campfires.check_spot(Campfires.new_state(), "a", r.bench.pos), "bench", "no campfire on top of it")
	check(not Crafting.near_bench(at + Vector3(40, 0, 0)), "40 m off is not")
	Benches.publish([])


func test_the_bench_faces_whoever_set_it_down() -> void:
	var yaw := 1.1
	var rot := Benches.rot_for(yaw)
	var face := Basis(Vector3.UP, rot) * Vector3(0, 0, 1) # Workbench local +Z is its working side
	var back_to_you := -Vector3(sin(yaw), 0, cos(yaw))
	check(face.dot(back_to_you) > 0.99, "its working side turns to you")


func test_one_bench_per_player_moves() -> void:
	var st := Benches.new_state()
	var a := _open_spot(st)
	check(Benches.place(st, "Ash", a, 0.0).ok, "first bench")
	var b := _open_spot(st, a + Vector3(60, 0, 0))
	var r := Benches.place(st, "ash", b, 0.0)
	check(r.ok and r.moved, "a second one moves yours: %s" % [r])
	check_eq(Benches.count(st), 1, "still one bench")
	check(_flat(Benches.owned_by(st, "Ash").pos, b) < 3.0, "it stands at the new spot")
	# Moving it a step: your own bench doesn't crowd you.
	var c := Benches.place(st, "Ash", b + Vector3(0.5, 0, 0), 0.0)
	check(c.ok, "your own bench never crowds you: %s" % [c])


func test_refusals() -> void:
	var st := Benches.new_state()
	var a := _open_spot(st)
	check(Benches.place(st, "a", a, 0.0).ok, "a's bench")
	var r := Benches.place(st, "b", a, 0.0)
	check_eq(r.reason, "crowded", "not on someone else's bench")
	check_eq(Benches.count(st), 1)
	check_eq(int(st.next_id), 2, "a refusal doesn't use up an id")
	var spawn := Crafting.workbench_pos()
	check_eq(Benches.check_spot(Benches.new_state(), "c", spawn), "crowded", "not on the spawn bench")
	var lim := WorldGen.half_size()
	check_eq(Benches.check_spot(Benches.new_state(), "c", Vector3(lim - 1.0, 0, 0)), "edge")
	var fire := _open_spot(Benches.new_state(), Vector3(60, 0, -60))
	var at := Benches.spot_in_front(fire, 0.0)
	check_eq(Benches.check_spot(Benches.new_state(), "c", at, [at]), "fire", "not on a lit campfire")
	for reason in Benches.REFUSALS:
		check(Benches.refusal_text(reason) != "", "%s has a line" % reason)


func test_save_and_wire_round_trip() -> void:
	var st := Benches.new_state()
	var a := _open_spot(st)
	var bench: Dictionary = Benches.place(st, "Ash", a, 2.0).bench
	var text := Benches.to_save(bench)
	var back := Benches.from_save(text)
	check(back.pos.distance_to(bench.pos) < 0.01, "position survives the save")
	check_near(float(back.rot), float(bench.rot), 0.001, "and the turn")
	check(Benches.from_save("").is_empty(), "none saved")
	check(Benches.from_save("1,2,nan,4").is_empty() and Benches.from_save("garbage").is_empty(), "junk reads as none")
	var wire := Benches.from_wire(Benches.to_wire(st))
	check_eq(wire.size(), 1)
	check_eq(int(wire[0].id), int(bench.id))
	check(wire[0].pos.distance_to(bench.pos) < 0.01, "position over the wire")
	check(Benches.from_wire(PackedFloat32Array()).is_empty(), "an empty list is none")
	# A save from before migration 0009 has no bench and loads with none.
	check_eq(CharacterData.normalize({"name": "old"}).bench, "", "old saves load without a bench")
	# Back at login, in a fresh world state.
	var fresh := Benches.new_state()
	var r := Benches.restore(fresh, "ASH", text)
	check(not r.is_empty(), "restored")
	check_eq(Benches.count(fresh), 1)
	check(Benches.restore(fresh, "ash", text) == r, "restoring twice keeps the one bench")
	check(Benches.restore(fresh, "bo", "").is_empty(), "nothing saved, nothing restored")


func test_server_sets_down_saves_and_brings_it_back() -> void:
	var here := _open_spot()
	var srv := _server({1: here, 2: here + Vector3(4, 0, 0)})
	var refused: Dictionary = srv.place_request(1, "workbench")
	check(not refused.ok and refused.reason == "no_item", "no bench in the pack: %s" % [refused])
	srv.sessions[1].character.inventory[Benches.ITEM] = 1
	var r: Dictionary = srv.place_request(1, "workbench")
	check(r.ok, "set down: %s" % [r])
	check_eq(Inventory.count(srv.sessions[1].character.inventory, Benches.ITEM), 0, "it left the pack")
	check(str(srv.sessions[1].character.bench) != "", "saved on the character")
	check_eq(_sent(srv, 2, "s2c_benches").size(), 1, "everyone online sees it")
	check(Crafting.near_bench(here), "the server counts it as a workbench")
	# A restart: the world forgets, the save remembers.
	var saved: String = srv.sessions[1].character.bench
	srv.use_world(WorldGen.config())
	check(not Crafting.near_bench(here), "a new world state starts with no placed benches")
	srv.sessions[1].character.bench = saved
	srv._restore_bench(srv.sessions[1].character)
	check(Crafting.near_bench(here), "back as soon as its owner logs in")
	srv.free()
	Benches.publish([])


func test_a_wipe_clears_the_bench() -> void:
	var ch := CharacterData.normalize({"name": "w", "world_id": 1, "bench": "1,2,3,0"})
	var store := JsonStore.new()
	store.path = "user://test_benches_wipe.json"
	if store.open():
		WorldWipe.on_login(store, ch, {"id": 2})
		check_eq(ch.bench, "", "a new island, no bench yet")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_benches_wipe.json"))


func test_the_bench_bot_faces_a_new_way_at_spawn() -> void:
	var Bot := preload("res://tests/bot_test/behaviours/gameplay_benches.gd")
	var east := Bot.home_facing(Vector2(1.0, 0.0))
	var south := Bot.home_facing(Vector2(0.0, 1.0))
	check(is_equal_approx(Vector2(sin(east), cos(east)).x, 1.0), "faces the try's heading")
	check(not is_equal_approx(east, south), "a new heading, a new facing: a claim past spawn isn't tried twice the same way")
