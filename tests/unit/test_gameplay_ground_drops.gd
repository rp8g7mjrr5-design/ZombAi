extends TestCase
## Dropping puts the stack on the ground (GroundDrops, protocol v22): a dropped stack lies at
## your feet for anyone to pick up for a few minutes, keeps a tool's wear, never duplicates and
## never fills the world with litter.

const ServerScript := preload("res://server/server.gd")


func _session(ch_name: String) -> Dictionary:
	return {"logged_in": true, "character": CharacterData.normalize({"name": ch_name}), "move": Vector2.ZERO,
		"yaw": 0.0, "seq": -1, "last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0,
		"last_gather": -1000.0, "channel": {}, "login_attempts": 0, "inv_dirty": false}


func _server() -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.sessions[1] = _session("p1")
	srv.sessions[2] = _session("p2")
	return srv


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if m[0] == id and m[1] == method:
			out.append(m[2])
	return out


func _stand(srv: Node, id: int, at: Vector3) -> void:
	var ch: Dictionary = srv.sessions[id].character
	ch.x = at.x
	ch.y = at.y
	ch.z = at.z


func test_add_take_and_expire() -> void:
	var st := GroundDrops.new_state()
	var id := GroundDrops.add(st, "ash_wood", 12, Vector3(1, 0, 1), 10.0)
	check(id > 0, "a drop gets an id")
	check_eq(GroundDrops.add(st, "ash_wood", 0, Vector3.ZERO, 10.0), -1, "nothing to drop")
	check_eq(GroundDrops.add(st, "no_such_thing", 3, Vector3.ZERO, 10.0), -1, "an unknown item can't lie out")
	check_eq(GroundDrops.take(st, id, 5), 5, "what the pack has room for")
	check_eq(GroundDrops.count(st), 1, "the rest stays down")
	check_eq(GroundDrops.take(st, id, 50), 7, "then the rest")
	check_eq(GroundDrops.count(st), 0, "an empty drop is gone")
	check_eq(GroundDrops.take(st, id, 5), 0, "and can't be taken twice")
	GroundDrops.add(st, "stone", 3, Vector3.ZERO, 10.0)
	check(not GroundDrops.expire(st, 10.0 + GroundDrops.LIFETIME - 1.0), "still there just before its time")
	check(GroundDrops.expire(st, 10.0 + GroundDrops.LIFETIME), "gone when its time is up")
	check_eq(GroundDrops.count(st), 0)


func test_the_oldest_goes_past_the_cap() -> void:
	var st := GroundDrops.new_state()
	var first := GroundDrops.add(st, "stone", 1, Vector3.ZERO, 0.0)
	for i in GroundDrops.MAX_DROPS:
		GroundDrops.add(st, "stone", 1, Vector3(i, 0, 0), 1.0 + i)
	check_eq(GroundDrops.count(st), GroundDrops.MAX_DROPS, "never more than the cap")
	check(not st.drops.has(first), "the oldest made room")


func test_nearest_within_reach() -> void:
	var st := GroundDrops.new_state()
	GroundDrops.add(st, "stone", 1, Vector3(0, 0, 0), 0.0)
	var near := GroundDrops.add(st, "ash_wood", 1, Vector3(5, 0, 0), 0.0)
	check_eq(int(GroundDrops.nearest(GroundDrops.list(st), Vector3(4.5, 0, 0)).id), near)
	check(GroundDrops.nearest(GroundDrops.list(st), Vector3(2.5, 0, 0)).is_empty(), "nothing within a step")


func test_wire_round_trip() -> void:
	var st := GroundDrops.new_state()
	GroundDrops.add(st, "pine_wood", 7, Vector3(1.5, 2.0, -3.25), 0.0)
	GroundDrops.add(st, "wooden_spear", 1, Vector3(4, 0, 4), 0.0, 40)
	var back := GroundDrops.from_wire(GroundDrops.to_wire(st))
	check_eq(back.size(), 2)
	check_eq(str(back[0].item), "pine_wood")
	check_eq(int(back[0].n), 7)
	check_eq(back[0].pos, Vector3(1.5, 2.0, -3.25))
	check_eq(str(back[1].item), "wooden_spear")
	check_eq(GroundDrops.from_wire(PackedFloat32Array([1, 0, 0])), [], "a short payload is nothing")
	check_eq(GroundDrops.from_wire(PackedFloat32Array([1, 0, 0, 0, 9999, 3])), [], "a bad item index is skipped")


func test_spot_ahead_lands_in_front_on_the_ground() -> void:
	var flat := func(_x: float, _z: float) -> float: return 1.0
	var p := GroundDrops.spot_ahead(Vector3(0, 1, 0), 0.0, flat)
	check(is_equal_approx(p.z, GroundDrops.AHEAD) and is_equal_approx(p.x, 0.0), "along (sin yaw, cos yaw): %s" % p)
	check_eq(p.y, 1.0)
	var cliff := func(_x: float, _z: float) -> float: return -20.0
	check_eq(GroundDrops.spot_ahead(Vector3(0, 3, 0), 0.0, cliff).y, 3.0, "off a ledge it stays at your feet")


func test_prompt() -> void:
	check(GroundDrops.prompt("ash_wood", 12).begins_with("[E] Pick up 12 "), GroundDrops.prompt("ash_wood", 12))
	check(GroundDrops.prompt("wooden_spear", 1).begins_with("[E] Pick up the "), GroundDrops.prompt("wooden_spear", 1))


func test_drop_lays_it_down_and_anyone_picks_it_up() -> void:
	var srv := _server()
	_stand(srv, 1, Vector3(0, 0, 0))
	_stand(srv, 2, Vector3(0, 0, 1))
	srv.give_item(1, "ash_wood", 12)
	check_eq(srv.pack_drop(1, "ash_wood", 0), 12, "the whole stack leaves the pack")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "ash_wood"), 0)
	check_eq(GroundDrops.count(srv.drops), 1, "and lies on the ground")
	var told := _sent(srv, 2, "s2c_drops")
	check_eq(told.size(), 1, "everyone online is told")
	check_eq(GroundDrops.from_wire(told[0][0]).size(), 1)
	var r: Dictionary = srv.place_request(2, "pickup")
	check(r.ok, "a friend standing there picks it up: %s" % [r])
	check_eq(Inventory.count(srv.sessions[2].character.inventory, "ash_wood"), 12, "all of it")
	check_eq(GroundDrops.count(srv.drops), 0, "nothing left lying")
	check_eq(_sent(srv, 2, "s2c_gather_result").back(), ["ash_wood", 12], "with the haul toast")
	check_eq(str(srv.place_request(2, "pickup").reason), "none", "nothing more to pick up")
	srv.free()


func test_out_of_reach_and_a_full_pack() -> void:
	var srv := _server()
	_stand(srv, 1, Vector3(0, 0, 0))
	_stand(srv, 2, Vector3(30, 0, 0))
	srv.give_item(1, "stone", 10)
	srv.pack_drop(1, "stone", 0)
	check_eq(str(srv.place_request(2, "pickup").reason), "none", "too far away")
	_stand(srv, 2, Vector3(0, 0, 0.5))
	var cells := PackGrid.COLS * PackGrid.ROWS
	srv.give_item(2, "ash_wood", 20 * cells)
	check_eq(PackGrid.room_for(srv.sessions[2].character.inventory, srv.s_pack(2), "stone"), 0, "a full pack")
	check_eq(str(srv.place_request(2, "pickup").reason), "full")
	check_eq(GroundDrops.count(srv.drops), 1, "a refused pickup leaves it down")
	check(srv.place_request(1, "pickup").ok, "the dropper can take it back")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "stone"), 10, "nothing lost, nothing doubled")
	srv.free()


func test_a_worn_tool_keeps_its_wear_and_one_only_stays_one() -> void:
	var srv := _server()
	_stand(srv, 1, Vector3(0, 0, 0))
	_stand(srv, 2, Vector3(0, 0, 0.5))
	srv.give_item(1, "wooden_spear", 1)
	srv._set_wear(1, {"wooden_spear": 140})
	srv.pack_drop(1, "wooden_spear", 0)
	check_eq(Wear.used(srv.wear_of(1), "wooden_spear"), 0, "its wear left the dropper with it")
	srv.give_item(2, "wooden_spear", 1)
	check_eq(str(srv.place_request(2, "pickup").reason), "have", "you only ever carry one")
	check_eq(GroundDrops.count(srv.drops), 1)
	check(srv.place_request(1, "pickup").ok, "the dropper takes it back")
	check_eq(Wear.used(srv.wear_of(1), "wooden_spear"), 140, "dropping a cracked spear never mends it")
	srv.free()


func test_drops_run_out_for_everyone() -> void:
	var srv := _server()
	srv.give_item(1, "stone", 4)
	srv.pack_drop(1, "stone", 0)
	srv.test_outbox.clear()
	srv.test_now = 100.0 + GroundDrops.LIFETIME + 1.0
	for i in GameConfig.TICK_RATE:
		srv._tick()
	check_eq(GroundDrops.count(srv.drops), 0, "gone when its time is up")
	var told := _sent(srv, 2, "s2c_drops")
	check(told.size() >= 1 and (told.back()[0] as PackedFloat32Array).is_empty(), "and everyone is told: %s" % [told])
	srv.free()
