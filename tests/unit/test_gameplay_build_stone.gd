extends TestCase
## Gameplay: the stone tier (base building milestone 2). R on a whole timber piece builds it
## up in stone with the hammer (BuildPieces.STONE_COST): STONE_HP, and only a brute can hurt
## it; walkers stand at a stone wall and can't reach you through it. Saved with its row, sent
## as the wire's tenth value, drawn as courses of stone. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_stone_rules() -> void:
	check(BuildPieces.can_upgrade({"kind": "wall"}), "a timber wall can be built up")
	check(not BuildPieces.can_upgrade({"kind": "wall", "tier": 1}), "not twice")
	check(not BuildPieces.can_upgrade({"kind": "door"}), "a door stays timber")
	check(not BuildPieces.can_upgrade({"kind": "chest"}) and not BuildPieces.can_upgrade({"kind": "claim"}), "free pieces stay as they are")
	check_eq(BuildPieces.full_hp({"kind": "wall", "tier": 1}), 1500, "stone: 1,500")
	check_eq(BuildPieces.bash_damage("walker", {"kind": "wall", "tier": 1}), 0.0, "a walker can't hurt stone")
	check_eq(BuildPieces.bash_damage("hound", {"kind": "wall", "tier": 1}), 0.0, "nor a hound")
	check(BuildPieces.bash_damage("brute", {"kind": "wall", "tier": 1}) > 0.0, "a brute can")
	check(BuildPieces.bash_damage("brute", {"kind": "wall"}) > BuildPieces.bash_damage("walker", {"kind": "wall"}), "and hits timber harder")
	check_eq(BuildPieces.repair_cost("wall", 1), {"stone": 4}, "mending stone: half its stone")
	check_eq(BuildPieces.refund("wall", INF, 1), {"pine_wood": 2, "stone": 4}, "taken down: half the timber and half the stone")
	var secs := ceilf(BuildPieces.STONE_HP / BuildPieces.BRUTE_BASH) * (Gloam.windup_seconds("brute") + Gloam.blow_recover("brute"))
	check(secs > 30.0, "a stone wall holds a brute a good while (%.0f s)" % secs)
	# The wire carries the tier, and the client's own state keeps it.
	var st := BuildPieces.new_state()
	var f := BuildPieces.restore(st, "fern", "foundation", Vector3(0, 1, 0), 0.0)
	f.tier = 1
	f.hp = 750.0
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern"))
	check_eq(int(back[0].tier), 1, "tier on the wire")
	check_eq(float(back[0].hp), 0.5, "half its stone hit points")
	check_eq(BuildPieces.hp_of(BuildPieces.mine_state(back).pieces.values()[0]), 750.0, "kept in the ghost's state")
	# Drawn in stone: the boards change colour, the beams stay timber.
	var timber := BuildPieceProps.parts({"kind": "wall", "pos": Vector3.ZERO, "turn": 0.0, "legs": 0.0})
	var stone := BuildPieceProps.parts({"kind": "wall", "pos": Vector3.ZERO, "turn": 0.0, "legs": 0.0, "tier": 1})
	check_eq(timber.size(), stone.size(), "same shapes")
	var changed := 0
	for i in timber.size():
		if not (timber[i].color as Color).is_equal_approx(stone[i].color):
			changed += 1
	check(changed > 0 and changed < timber.size(), "boards to stone, posts kept (%d of %d)" % [changed, timber.size()])


func test_walkers_stand_at_a_stone_wall() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = d._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var h: Dictionary = d._hut(st, at, bench)
	st.pieces[int(h.wall.id)].tier = 1
	BuildPieces.publish(BuildPieces.list(st))
	var ax: Array = BuildPieces.axes(0.0)
	var wall_at: Vector2 = at + (ax[1] as Vector2) * 1.5
	var outside := wall_at + (ax[1] as Vector2) * 1.5
	var inside := wall_at - (ax[1] as Vector2) * 0.5
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, Vector3(outside.x, 0, outside.y), 0.0, 0.0)
	w.pos = Vector3(outside.x, Terrain.height(outside.x, outside.y), outside.y)
	var players := [{"id": 1, "pos": Vector3(inside.x, float(h.f.y), inside.y)}]
	var bashes := 0
	var grabs := 0
	var t := 0.0
	while t < 10.0:
		var r := Gloam.step(g, players, [], t, 0.05, false)
		bashes += r.bashes.size()
		grabs += r.grabs.size()
		t += 0.05
	check_eq(bashes, 0, "a walker never beats on stone")
	check_eq(grabs, 0, "nor reaches you through it")
	_clear()


func test_the_server_builds_it_up_and_keeps_it() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_build_stone_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	for k in ["foundation", "doorway"]:
		check(srv.raise_command(1, k).begins_with("You raise a %s" % k), "raised a %s" % k)
	var doorway: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "doorway")[0]
	var m := BuildPieces.middle(srv.pieces, doorway)
	ch.x = m.x + 1.0
	ch.z = m.z - BuildPieces.CELL * 0.6
	ch.y = Terrain.height(ch.x, ch.z)
	srv.give_item(1, BuildPieces.HAMMER, 1)
	check_eq(srv.upgrade_request(1).reason, "stone_cost", "needs the stone")
	srv.give_item(1, "stone", 6)
	srv.bash_piece(int(doorway.id), 40.0, "walker 1")
	check_eq(srv.upgrade_request(1).reason, "mend_first", "mend it first")
	srv.give_item(1, "pine_wood", 2)
	check(srv.mend_request(1).ok, "mended")
	var r: Dictionary = srv.upgrade_request(1)
	check(r.ok, "built up: %s" % r.text)
	check_eq(r.text, "You build the doorway up in stone.", "the line")
	check_eq(Inventory.count(ch.inventory, "stone"), 0, "6 stone paid")
	check_eq(int(doorway.tier), 1, "stone now")
	check_eq(BuildPieces.hp_of(doorway), 1500.0, "1,500 hit points")
	check_eq(srv.upgrade_request(1).reason, "no_stone", "not twice")
	check_eq(int(BuildPieces.placed.filter(func(p): return p.kind == "doorway")[0].tier), 1, "published")
	# A walker's blow does nothing; a brute's does.
	var struck: Dictionary = srv.pieces.pieces[int(doorway.id)]
	check_eq(BuildPieces.bash_damage("walker", struck), 0.0, "walkers can't")
	srv.bash_piece(int(doorway.id), BuildPieces.bash_damage("brute", struck), "brute 1")
	srv._save_piece_hp()
	# A restart: still stone, still battered.
	var srv2: Node = ServerScript.new()
	srv2.test_now = 100.0
	srv2.store = store
	srv2.use_world(WorldGen.parse(""))
	srv2.load_structures()
	var back: Array = srv2.pieces.pieces.values().filter(func(p): return p.kind == "doorway")
	check_eq(back.size(), 1, "the doorway is back")
	if back.size() == 1:
		check_eq(int(back[0].get("tier", 0)), 1, "in stone")
		check_eq(BuildPieces.hp_of(back[0]), 1500.0 - BuildPieces.BRUTE_BASH, "with the brute's blow in it")
	srv.free()
	srv2.free()
	_clear()
