extends TestCase
## Basics 2: a knock-down costs something (Sacks). You drop half of your two biggest stacks,
## never a tool, weapon or workbench, in a sack where you fell. It is yours alone, saved on
## your character (characters.sack, migration 0010), shown to you alone (s2c_sack, protocol
## v17), and you open it like a ruin crate: what your pack has room for comes back.

const ServerScript := preload("res://server/server.gd")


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


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if m[0] == id and m[1] == method:
			out.append(m[2])
	return out


func _run(srv: Node, seconds: float) -> void:
	var n := int(round(seconds / GameConfig.TICK_DT))
	for i in n:
		srv.test_now += GameConfig.TICK_DT
		srv._tick()


func _move_to(srv: Node, id: int, p: Vector3) -> void:
	var ch: Dictionary = srv.sessions[id].character
	ch.x = p.x
	ch.y = p.y
	ch.z = p.z


func test_pick_takes_half_the_two_biggest_stacks_and_never_a_tool() -> void:
	var inv := {"ash_wood": 7, "stone": 4, "berries": 2, "wooden_axe": 1, "stone_spear": 1, "workbench": 1}
	check_eq(Sacks.pick(inv), {"ash_wood": 4, "stone": 2}, "the two biggest stacks, half each rounded up")
	check_eq(inv.ash_wood, 7, "pick doesn't touch the pack")
	check_eq(Sacks.pick({"stone": 3, "plant_fibre": 3, "bandage": 3}), {"stone": 2, "plant_fibre": 2}, "a tie goes to the earlier item")
	check_eq(Sacks.pick({"bandage": 1}), {"bandage": 1}, "a single thing drops whole")
	check_eq(Sacks.pick({"wooden_axe": 1, "wooden_club": 1, "workbench": 1}), {}, "tools, weapons and a bench never drop")
	check_eq(Sacks.pick({}), {}, "an empty pack drops nothing")
	for item in Inventory.ONE_ONLY:
		check(not Sacks.droppable(item), "%s stays in hand" % item)


func test_save_and_wire_round_trip() -> void:
	var sack := {"pos": Vector3(12.5, 3.25, -40.0), "items": {"ash_wood": 4, "stone": 2}}
	var back := Sacks.from_save(Sacks.to_save(sack))
	check_eq(back.items, sack.items, "items survive a save")
	check((back.pos as Vector3).distance_to(sack.pos) < 0.02, "and where it lies")
	check_eq(Sacks.to_save({}), "", "no sack saves as an empty string")
	check_eq(Sacks.to_save({"pos": Vector3.ZERO, "items": {"stone": 0}}), "", "an emptied sack too")
	for bad in ["", "   ", "not json", "[1,2]", "{\"x\": 1}", "{\"x\":1,\"y\":2,\"z\":3,\"items\":{}}"]:
		check_eq(Sacks.from_save(bad), {}, "nothing from %s" % bad)
	var w := Sacks.from_wire(Sacks.to_wire(sack))
	check_eq(int(w.count), 6, "the wire says how much is in it")
	check((w.pos as Vector3).distance_to(sack.pos) < 0.01, "and where")
	check_eq(Sacks.from_wire(Sacks.to_wire({})), {}, "an empty wire is no sack")
	check_eq(Sacks.merge({"stone": 2}, {"stone": 1, "berries": 3, "hide": 0}), {"stone": 3, "berries": 3})


func test_an_old_save_has_no_sack() -> void:
	var ch := CharacterData.normalize({"name": "Old", "bench": ""})
	check_eq(ch.sack, "", "a character saved before migration 0010 has none")
	check_eq(CharacterData.from_pg_row({"id": 1, "name": "Old"}).sack, "", "nor does a row without the column")
	var mig := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../db/migrations/0010_character_sack.sql"))
	check(mig.contains("ADD COLUMN IF NOT EXISTS sack TEXT NOT NULL DEFAULT ''"), "the migration only adds a column")
	for line in mig.split("\n"):
		if not line.strip_edges().begins_with("--"):
			check(not line.to_upper().contains("DROP") and not line.to_upper().contains("RENAME"), "and drops nothing: %s" % line)


func test_come_to_spot_prefers_a_near_landing_then_a_short_walk() -> void:
	var always := func(_p: Vector3) -> bool: return true
	var flat := func(_x: float, _z: float) -> float: return 1.0
	var fall := Vector3(100, 0, 100)
	var near := Sacks.come_to_spot(fall, [Vector2(250, 100), Vector2(-900, 0)], always, flat)
	check_eq(near, Vector3(250, 1, 100), "a landing 150 m off is where you come to")
	var far := Sacks.come_to_spot(fall, [Vector2(900, 100)], always, flat)
	check(absf(Vector2(far.x - fall.x, far.z - fall.z).length() - Sacks.COME_TO_DISTANCE) < 0.01, "otherwise a short walk off")
	check(far.x > fall.x, "toward the coast")
	check(Sacks.COME_TO_DISTANCE > Gloam.LOSE_RADIUS, "past where the walker that put you down loses you")
	var only_west := func(p: Vector3) -> bool: return p.x < fall.x - 30.0
	var west := Sacks.come_to_spot(fall, [Vector2(900, 100)], only_west, flat)
	check(west != Vector3.INF and west.x < fall.x - 30.0, "round the circle until the ground fits")
	var never := func(_p: Vector3) -> bool: return false
	check_eq(Sacks.come_to_spot(fall, [], never, flat), Vector3.INF, "nothing fits: the caller uses spawn")


func test_deep_in_a_big_ruin_you_wake_just_outside_it() -> void:
	# A ruin 70 m across its middle (a market town): the 60 m ring is all ruin, so the next
	# ring out is where you come to, never the spawn beach.
	var flat := func(_x: float, _z: float) -> float: return 1.0
	var fall := Vector3(100, 0, 100)
	var outside := func(p: Vector3) -> bool: return Vector2(p.x - fall.x, p.z - fall.z).length() > 70.0
	var at := Sacks.come_to_spot(fall, [Vector2(900, 100)], outside, flat)
	check(at != Vector3.INF, "a wider ring fits")
	var d := Vector2(at.x - fall.x, at.z - fall.z).length()
	check_near(d, Sacks.COME_TO_DISTANCE + Sacks.COME_TO_STEP, 0.01, "the first ring past the ruin's edge")
	check(at.x > fall.x, "still toward the coast first")
	check(Sacks.COME_TO_FARTHEST >= 70.0 + Sacks.COME_TO_STEP, "the rings reach past the biggest ruin")
	check(Sacks.COME_TO_FARTHEST / GameConfig.WALK_SPEED < 30.0, "and stay under half a minute's walk back")
	var beyond := func(p: Vector3) -> bool: return Vector2(p.x - fall.x, p.z - fall.z).length() > Sacks.COME_TO_FARTHEST + 1.0
	check_eq(Sacks.come_to_spot(fall, [], beyond, flat), Vector3.INF, "past the farthest ring: the caller uses spawn")


func test_a_knock_down_drops_a_sack_only_you_see() -> void:
	var srv := _server({1: "Ash", 2: "Bryn"})
	srv.give_item(1, "ash_wood", 7)
	srv.give_item(1, "stone", 4)
	srv.give_item(1, "berries", 2)
	srv.give_item(1, "stone_axe", 1)
	var fell := CharacterData.position(srv.sessions[1].character)
	srv.hurt(1, 500.0)
	var ch: Dictionary = srv.sessions[1].character
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 3)
	check_eq(Inventory.count(ch.inventory, "stone"), 2)
	check_eq(Inventory.count(ch.inventory, "berries"), 2, "the third stack is untouched")
	check_eq(Inventory.count(ch.inventory, "stone_axe"), 1, "the axe stays in hand")
	var sack: Dictionary = srv.sack_of(1)
	check_eq(sack.items, {"ash_wood": 4, "stone": 2}, "the drop lies in the sack")
	check((sack.pos as Vector3).distance_to(fell) < 0.05, "where you fell")
	check_eq(Sacks.from_save(str(ch.sack)).items, sack.items, "saved on the character")
	var wires := _sent(srv, 1, "s2c_sack")
	check_eq(wires.size(), 1, "you are told where it lies")
	check_eq(int(Sacks.from_wire(wires[0][0]).count), 6)
	check_eq(_sent(srv, 2, "s2c_sack"), [], "nobody else is")
	check_eq(_sent(srv, 1, "s2c_system"), [[Vitals.KNOCKED_DOWN_TEXT]], "the one line the client fades on")
	# A second fall before fetching it: the old sack's things come along, none lost.
	srv.test_now += 10.0
	srv.hurt(1, 500.0)
	check_eq(srv.sack_of(1).items, {"ash_wood": 6, "stone": 3}, "both falls in one sack")
	check_eq(Inventory.count(ch.inventory, "stone"), 1, "this time the stone, tied with the berries, paid")
	check_eq(Inventory.count(ch.inventory, "berries"), 2, "the berries are untouched still")
	srv.free()


func test_an_empty_handed_fall_drops_nothing() -> void:
	var srv := _server({1: "Ash"})
	srv.give_item(1, "wooden_club", 1)
	srv.hurt(1, 500.0)
	check_eq(srv.sack_of(1), {}, "nothing that can drop: no sack")
	check_eq(srv.sessions[1].character.sack, "")
	check_eq(_sent(srv, 1, "s2c_sack"), [[PackedFloat32Array()]], "told there's none")
	srv.free()


func test_walking_back_and_opening_it_gives_everything_back() -> void:
	var srv := _server({1: "Ash", 2: "Bryn"})
	srv.give_item(1, "ash_wood", 7)
	srv.give_item(1, "stone", 4)
	var fell := CharacterData.position(srv.sessions[1].character)
	srv.hurt(1, 500.0)
	srv.test_outbox.clear()
	# Bryn can't open Ash's sack: it isn't there for him.
	_move_to(srv, 2, fell)
	check_eq(str(srv.search_start(2).reason), "none", "another player finds nothing to search")
	# Searching away from it finds nothing either.
	check_eq(str(srv.search_start(1).reason), "none", "you have to walk back")
	_move_to(srv, 1, fell + Vector3(1.0, 0, 0))
	var r: Dictionary = srv.search_start(1)
	check(r.ok, "at the sack the search begins: %s" % str(r))
	check_eq(str(r.text), "Searching the sack you dropped...")
	_run(srv, Loot.SEARCH_SECONDS + 0.2)
	var ch: Dictionary = srv.sessions[1].character
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 7, "all the wood back")
	check_eq(Inventory.count(ch.inventory, "stone"), 4, "and the stone")
	check_eq(srv.sack_of(1), {}, "the sack is gone")
	check_eq(ch.sack, "", "and the save says so")
	check_eq(_sent(srv, 1, "s2c_sack").back(), [PackedFloat32Array()], "told it's gone")
	var res: Array = _sent(srv, 1, "s2c_place_result").back()
	check_eq(res[0], "search")
	check(res[1], "a search that went")
	check_eq(res[3], "You take back 4 ash wood and 2 stone.")
	check_eq(_sent(srv, 1, "s2c_gather_result").size(), 2, "a haul toast per thing")
	srv.free()


func test_a_full_pack_leaves_the_rest_in_the_sack() -> void:
	var srv := _server({1: "Ash"})
	srv.give_item(1, "ash_wood", 7)
	var fell := CharacterData.position(srv.sessions[1].character)
	srv.hurt(1, 500.0)
	var ch: Dictionary = srv.sessions[1].character
	# Fill every free cell of the grid pack with stone.
	srv.give_item(1, "stone", Inventory.MAX_STACK)
	for item in ["pine_wood", "plant_fibre", "hide", "raw_meat", "berries", "bandage", "torch", "cooked_meat"]:
		srv.give_item(1, item, Inventory.MAX_STACK)
	var room := PackGrid.room_for(ch.inventory, ch.get("pack", []), "ash_wood")
	_move_to(srv, 1, fell)
	check(srv.search_start(1).ok, "the search begins")
	_run(srv, Loot.SEARCH_SECONDS + 0.2)
	var left := int(srv.sack_of(1).get("items", {}).get("ash_wood", 0))
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 3 + mini(room, 4), "what fits comes back")
	check_eq(left, 4 - mini(room, 4), "the rest waits in the sack")
	srv.free()


func test_a_wipe_clears_the_sack_with_the_pack() -> void:
	var src := FileAccess.get_file_as_string("res://server/world_wipe.gd")
	check(src.contains("ch.sack = \"\""), "WorldWipe.on_login empties the sack: it lay on the old island")


func test_the_client_draws_your_sack_and_offers_to_search_it() -> void:
	var node := DroppedSack.new()
	check(not node.visible, "nothing lies out at first")
	check_eq(node.spot(), {}, "and nothing to search")
	var at := Vector3(5, 2, -7)
	node.sync(Sacks.to_wire({"pos": at, "items": {"stone": 3}}))
	check(node.visible, "s2c_sack puts it on the ground")
	check_eq(node.position, at, "where you fell")
	check_eq(node.get_child_count(), 1, "one sack drawn")
	var sp := node.spot()
	check_eq(str(sp.kind), Sacks.KIND)
	check_eq(Loot.prompt(str(sp.kind)), "[E] Search the sack you dropped")
	check(not Loot.nearest([sp], at + Vector3(1.5, 0, 0)).is_empty(), "found from arm's length, like a crate")
	node.sync(Sacks.to_wire({"pos": at + Vector3(10, 0, 0), "items": {"stone": 1}}))
	check_eq(node.get_child_count(), 1, "a new fall moves it, never draws a second")
	node.sync(PackedFloat32Array())
	check(not node.visible, "taken back: gone")
	check_eq(node.spot(), {})
	node.free()
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	check(src.contains("net.sack_changed.connect(_on_sack)"), "the client listens for s2c_sack")
	check(src.contains("Sacks.SPOT_KEY"), "and never marks your own sack searched for a day")
