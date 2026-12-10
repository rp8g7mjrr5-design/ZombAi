extends TestCase
## Gameplay: Building 5, walkers bash what is in the way (BuildPieces.damage, blocking,
## between; Gloam's bash; Server.bash_piece, repair_request). A walker that pushes at a wall
## and gets nowhere beats on it, a blow every windup and recovery, BASH_DAMAGE each; a wall
## between it and you takes the blow meant for you; a broken piece goes with what it held;
## the hammer mends a piece to whole for half its cost; hit points survive a restart. On
## Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func _doors() -> TestCase:
	var d: TestCase = Doors.new()
	return d


func test_hit_points_and_mending_cost() -> void:
	check_eq(BuildPieces.max_hp("wall"), 400, "a timber wall: 400")
	check_eq(BuildPieces.max_hp("door"), 250, "a door gives first")
	check_eq(BuildPieces.hp_share({"kind": "wall"}), 1.0, "never hit: whole")
	check_eq(BuildPieces.hp_share({"kind": "wall", "hp": 100.0}), 0.25, "a quarter left")
	check_eq(BuildPieces.repair_cost("wall"), {"pine_wood": 2}, "half of 4 pine")
	check_eq(BuildPieces.repair_cost("doorway"), {"pine_wood": 2}, "half of 3, rounded up")
	check_eq(BuildPieces.repair_cost("foundation"), {"pine_wood": 2, "stone": 1}, "each item halved")
	check(not BuildPieces.needs_mending({"kind": "wall"}), "a whole wall needs nothing")
	check(BuildPieces.needs_mending({"kind": "wall", "hp": 399.0}), "a scratched one does")
	check(BuildPieces.bashable("wall") and BuildPieces.bashable("door"), "walls and doors are bashed")
	check(not BuildPieces.bashable("chest"), "a chest is walked round")
	# A walker takes about 40 s on a wall: a blow every windup plus recovery.
	var cycle := Gloam.windup_seconds("walker") + Gloam.blow_recover("walker")
	var secs := ceilf(BuildPieces.HP / BuildPieces.BASH_DAMAGE) * cycle
	check(secs >= 30.0 and secs <= 50.0, "a wall holds a walker about 40 s (%.0f s)" % secs)


func test_a_broken_wall_takes_what_it_held() -> void:
	WorldGen.reset()
	var d := _doors()
	var at: Vector2 = d._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var h: Dictionary = d._hut(st, at, bench)
	var door: Dictionary = d._build(st, "door", at - BuildPieces.axes(0.0)[1] * 1.3, bench)
	var floor_p: Dictionary = d._build(st, "floor", at, bench)
	var r := BuildPieces.damage(st, int(h.wall.id), 150.0)
	check(not r.broken, "a blow short of breaking")
	check_eq(float(r.hp), 250.0, "400 - 150")
	check_eq(BuildPieces.hp_share(st.pieces[int(h.wall.id)]), 0.625, "on the wire as a share")
	# The doorway still holds the floor when the wall goes.
	r = BuildPieces.damage(st, int(h.wall.id), 300.0)
	check(r.broken, "it breaks")
	check_eq(r.gone.size(), 1, "the floor still rests on the doorway")
	check(st.pieces.has(int(floor_p.id)), "floor stands")
	# Breaking the doorway brings its door and the floor down with it.
	r = BuildPieces.damage(st, int(h.doorway.id), 1000.0)
	var gone: Array = r.gone.map(func(p): return int(p.id))
	check_eq(gone[0], int(h.doorway.id), "the broken one first")
	check(gone.has(int(door.id)) and gone.has(int(floor_p.id)), "the door and the floor fall: %s" % [gone])
	check_eq(st.pieces.size(), 1, "the foundation is left")
	check(BuildPieces.damage(st, 999, 10.0).is_empty(), "no such piece")


func test_a_walker_beats_on_the_wall_in_its_way() -> void:
	WorldGen.reset()
	var d := _doors()
	var at: Vector2 = d._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var h: Dictionary = d._hut(st, at, bench)
	BuildPieces.publish(BuildPieces.list(st))
	var ax: Array = BuildPieces.axes(0.0)
	var wall_at: Vector2 = at + (ax[1] as Vector2) * 1.5
	# Straight at the wall from outside: the probe finds it; along it, nothing.
	var outside := wall_at + (ax[1] as Vector2) * 0.5
	var feet := Vector3(outside.x, Terrain.height(outside.x, outside.y), outside.y)
	check_eq(BuildPieces.blocking(feet, -(ax[1] as Vector2), MoveSolids.WALKER_RADIUS), int(h.wall.id), "the wall is in its way")
	check_eq(BuildPieces.blocking(feet, (ax[1] as Vector2), MoveSolids.WALKER_RADIUS), -1, "nothing behind it")
	# Someone inside, just past the wall: a blow can't reach through it.
	var inside := wall_at - (ax[1] as Vector2) * 0.5
	var you := Vector3(inside.x, float(h.f.y), inside.y)
	check_eq(BuildPieces.between(feet, you), int(h.wall.id), "the wall stands between")
	check_eq(BuildPieces.between(feet, feet + Vector3(0, 0, 0.0) + Vector3((ax[1] as Vector2).x, 0, (ax[1] as Vector2).y)), -1, "nothing between it and someone outside")
	# A walker hunting you there walks into the wall, raises its arms at it and lands the blow
	# on the wall, not on you.
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, feet, 0.0, 0.0)
	w.pos = feet + Vector3((ax[1] as Vector2).x, 0, (ax[1] as Vector2).y) * 1.5
	var players := [{"id": 1, "pos": you}]
	var bashes: Array = []
	var grabs := 0
	var t := 0.0
	while t < 12.0:
		var r := Gloam.step(g, players, [], t, 0.05, false)
		bashes.append_array(r.bashes)
		grabs += r.grabs.size()
		t += 0.05
	check(bashes.size() >= 3, "it beat on something %d times in 12 s" % bashes.size())
	check(bashes.all(func(b): return int(b.piece) == int(h.wall.id)), "every blow on the wall")
	check_eq(grabs, 0, "never through it to you")
	_clear()


func _server(st: PlayerStore) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = st
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	return srv


func test_the_server_breaks_mends_and_keeps_hit_points() -> void:
	WorldGen.reset()
	var d := _doors()
	var store := JsonStore.new()
	store.path = "user://test_build_bash_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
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
	# Facing a post of the doorway from outside.
	ch.x = m.x + 1.0
	ch.z = m.z - BuildPieces.CELL * 0.6
	ch.y = Terrain.height(ch.x, ch.z)
	check_eq(srv.mend_request(1).reason, "no_hammer", "mending needs the hammer")
	srv.give_item(1, BuildPieces.HAMMER, 1)
	check_eq(srv.mend_request(1).reason, "whole", "nothing to mend yet")
	var r: Dictionary = srv.bash_piece(int(doorway.id), BuildPieces.BASH_DAMAGE * 5.0, "walker 1")
	check_eq(float(r.hp), 300.0, "five blows off 400")
	check(BuildPieces.placed.filter(func(p): return p.kind == "doorway")[0].hp < 0.8, "published below whole")
	check_eq(srv.mend_request(1).reason, "mend_cost", "mending costs pine")
	srv.give_item(1, "pine_wood", 2)
	var m2: Dictionary = srv.mend_request(1)
	check(m2.ok, "mended: %s" % m2.text)
	check_eq(m2.text, "You mend the doorway.", "the line")
	check_eq(Inventory.count(ch.inventory, "pine_wood"), 0, "half of 3 pine, rounded up, paid")
	check_eq(BuildPieces.hp_of(doorway), 400.0, "whole again")
	# Blows that don't break are saved; a restart brings the hit points back.
	srv.bash_piece(int(doorway.id), 100.0, "walker 1")
	srv._save_piece_hp()
	var srv2 := _server(store)
	var back: Array = srv2.pieces.pieces.values().filter(func(p): return p.kind == "doorway")
	check_eq(back.size(), 1, "the doorway is back")
	if back.size() == 1:
		check_eq(BuildPieces.hp_of(back[0]), 300.0, "with its 300 hit points")
	# Broken: its row is gone from the world for good.
	var r2: Dictionary = srv2.bash_piece(int(back[0].id), 1000.0, "walker 2")
	check(r2.broken, "it breaks")
	var srv3 := _server(store)
	check_eq(srv3.pieces.pieces.size(), 1, "only the foundation after another restart")
	check(srv.batter_command(1) != "", "batter answers")
	srv.free()
	srv2.free()
	srv3.free()
	_clear()


## Walkers' blows (bash_piece's `soon`) send the pieces list at most every PIECE_SEND_GAP: the
## first blow at once, the next ones owed and sent when the gap is up, a break at once.
func test_walker_blows_share_a_pieces_list() -> void:
	WorldGen.reset()
	var d := _doors()
	var store := JsonStore.new()
	store.path = "user://test_build_bash_gap_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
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
	var lists := func() -> int: return srv.test_outbox.filter(func(m): return m[0] == 1 and m[1] == "s2c_pieces").size()
	srv.test_now = 1000.0
	var before: int = lists.call()
	srv.bash_piece(int(doorway.id), 10.0, "walker 1", true)
	check_eq(lists.call(), before + 1, "the first blow goes out at once")
	srv.test_now = 1000.1
	srv.bash_piece(int(doorway.id), 10.0, "walker 2", true)
	srv.bash_piece(int(doorway.id), 10.0, "walker 3", true)
	check_eq(lists.call(), before + 1, "the next two are owed")
	srv._send_owed_pieces(1000.2)
	check_eq(lists.call(), before + 1, "not before the gap is up")
	srv._send_owed_pieces(1000.0 + srv.PIECE_SEND_GAP)
	check_eq(lists.call(), before + 2, "then one list carries both")
	srv._send_owed_pieces(1001.0)
	check_eq(lists.call(), before + 2, "and nothing more is owed")
	check_eq(BuildPieces.hp_of(doorway), BuildPieces.full_hp(doorway) - 30.0, "every blow counted")
	srv.test_now = 1000.0 + srv.PIECE_SEND_GAP + 0.05
	var r: Dictionary = srv.bash_piece(int(doorway.id), 10000.0, "walker 4", true)
	check(r.broken, "it breaks")
	check_eq(lists.call(), before + 3, "a break goes out at once, whatever the gap")
	srv.free()
	_clear()


## A chest on a foundation that breaks drops to the ground with its stack (a lit brazier
## would take its fire down with it (Server._settle_loose); after a restart it stands there again.
func test_what_stood_on_a_broken_floor_drops() -> void:
	WorldGen.reset()
	var d := _doors()
	var store := JsonStore.new()
	store.path = "user://test_build_bash_drop_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	check(srv.raise_command(1, "foundation").begins_with("You raise a foundation"), "a foundation")
	var found: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "foundation")[0]
	var mid := BuildPieces.middle(srv.pieces, found)
	var top := MoveSolids.floor_at(Vector3(mid.x, mid.y + 2.0, mid.z), mid.y + 2.0)
	var spot := Vector2(mid.x, mid.z)
	var ground := Terrain.height(spot.x, spot.y)
	check(top > ground + 0.1, "the deck stands over the ground (%.2f over %.2f)" % [top, ground])
	var plan := BuildPieces.plan(srv.pieces, "Fern", "chest", spot, 0.0, Benches.owned_by(srv.benches, "Fern"), [], top)
	check(plan.ok, "a chest on the deck: %s" % plan.get("reason", ""))
	if not plan.ok:
		srv.free()
		_clear()
		return
	var chest := BuildPieces.add(srv.pieces, plan)
	chest.items = {"stone": 7}
	var w: Array = srv.structures_world()
	chest.sid = store.add_structure(int(w[0]), str(w[1]), {"owner": "fern", "kind": "chest", "tier": 0, "pos": Vector3(spot.x, float(chest.y), spot.y), "turn": 0.0, "hp": 0})
	srv._pieces_changed()
	check(absf(float(chest.y) - top) < 0.01, "it stands on the deck")
	srv.bash_piece(int(found.id), 100000.0, "walker 1")
	check(not srv.pieces.pieces.has(int(found.id)), "the foundation broke")
	check(srv.pieces.pieces.has(int(chest.id)), "the chest is still there")
	check(absf(float(chest.y) - ground) < 0.06, "on the ground now (%.2f, ground %.2f)" % [float(chest.y), ground])
	check_eq(chest.items, {"stone": 7}, "nothing lost")
	var drawn: Array = BuildPieces.placed.filter(func(p): return int(p.id) == int(chest.id))
	check(drawn.size() == 1 and absf(float(drawn[0].pos.y) - ground) < 0.3, "and published there")
	var srv2 := _server(store) # its row still says the deck's height: loading settles it again
	var back: Array = srv2.pieces.pieces.values().filter(func(p): return p.kind == "chest")
	check_eq(back.size(), 1, "the chest is back after a restart")
	if back.size() == 1:
		check(absf(float(back[0].y) - ground) < 0.06, "on the ground (%.2f)" % float(back[0].y))
	srv.free()
	srv2.free()
	_clear()


func test_the_breaking_look_and_the_mend_prompt() -> void:
	var c := Palette.BUILD_BOARD
	check_eq(BuiltPieces.damaged_colour(c, 1.0), c, "whole: as built")
	check(BuiltPieces.damaged_colour(c, 0.1).get_luminance() < BuiltPieces.damaged_colour(c, 0.6).get_luminance(), "darker the nearer it gives")
	check_eq(BuildMode.mend_text({}), "", "nothing aimed at")
	check_eq(BuildMode.mend_text({"kind": "wall"}), "[R] Build the wall up in stone (8 stone)", "a whole timber wall: build it up")
	check_eq(BuildMode.mend_text({"kind": "wall", "tier": 1}), "", "a whole stone wall: nothing")
	check_eq(BuildMode.mend_text({"kind": "door"}), "", "a whole door: nothing")
	check_eq(BuildMode.mend_text({"kind": "wall", "hp": 120.0}), "[R] Mend the wall (2 pine wood)", "a battered one")
	# The wire carries the share and the client's own state keeps it, so the prompt shows.
	var st := BuildPieces.new_state()
	var f := BuildPieces.restore(st, "fern", "foundation", Vector3(0, 1, 0), 0.0)
	f.hp = 100.0
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern"))
	check_eq(float(back[0].hp), 0.25, "a quarter on the wire")
	var mine := BuildPieces.mine_state(back)
	check_eq(BuildPieces.hp_of(mine.pieces.values()[0]), 100.0, "and in the ghost's state")
	var bp := BuiltPieces.new()
	check(bp.sync(back) > 0, "drawn")
	f.hp = 60.0
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.shaking(), 1, "a blow shakes it")
	check_eq(bp.flying(), BuiltPieces.SPLINTERS, "and knocks splinters off it")
	var chips := bp.get_node("Splinters") as MultiMeshInstance3D
	check(chips.visible, "drawn while they fly")
	bp._process(0.3)
	check_eq(bp.flying(), BuiltPieces.SPLINTERS, "still in the air at 0.3 s")
	bp._process(0.7)
	check_eq(bp.shaking(), 0, "and it settles")
	check_eq(bp.flying(), 0, "the splinters are down and gone within a second")
	check(not chips.visible, "and nothing is drawn for them")
	bp.sync(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check_eq(bp.flying(), 0, "no blow, no splinters")
	bp.sync([])
	check_eq(bp.flying(), BuiltPieces.BREAK_SPLINTERS, "it gives way: a bigger burst")
	bp._process(1.0)
	check_eq(bp.flying(), 0, "down and gone within a second too")
	bp.free()
	# A burst: small, short, of the piece's own colour, from its middle, landing at its foot.
	var at := Vector3(4.0, 2.0, -3.0)
	var bits := BuiltPieces.splinters(at, Palette.PLANK, 11)
	check_eq(bits.size(), BuiltPieces.SPLINTERS)
	for b in bits:
		check(float(b.life) < 1.0, "gone in under a second")
		check((b.size as Vector3).length() < 0.25, "a chip, not a plank")
		check(absf((b.color as Color).h - Palette.PLANK.h) < 0.05 or Palette.PLANK.s < 0.05, "the board's own colour")
		var end := NodeFx.bit_xform(b, float(b.life) - 0.01)
		check_near(end.origin.y, at.y + 0.02, 0.05, "down at the piece's foot")
	check_eq(BuiltPieces.splinters(at, Palette.PLANK, 11)[0].p0, bits[0].p0, "seeded")
	BuildPieces.publish([])


## Found by the bot test: a hut on a rise (its foundation's top 1.4 m over the ground by the
## doorway). Standing outside its door and facing it, E and R aim at the door, not at the
## foundation's raised side.
func test_aiming_at_a_door_up_a_rise() -> void:
	WorldGen.reset()
	var st := BuildPieces.new_state()
	var c := Vector2(53.1, 16.0)
	var t := atan2(1.5, 0.1)
	var ax: Array = BuildPieces.axes(t)
	for k in ["foundation", "wall", "doorway", "floor", "door"]:
		var aim: Vector2 = c
		if k == "wall":
			aim = c + (ax[1] as Vector2) * 1.35
		elif k in ["doorway", "door"]:
			aim = c - (ax[1] as Vector2) * 1.35
		var r := BuildPieces.plan(st, "b", k, aim, t, {"pos": Vector3(55, 0, 22.1)})
		check(r.ok, "%s: %s" % [k, r.reason])
		if r.ok:
			BuildPieces.add(st, r)
	var door: Dictionary = BuildPieces.list(st).filter(func(p): return p.kind == "door")[0]
	var spot := Vector2(door.pos.x, door.pos.z) - Vector2(sin(float(door.turn)), cos(float(door.turn)))
	var feet := Vector3(spot.x, Terrain.height(spot.x, spot.y), spot.y)
	check(float(door.pos.y) - feet.y > 1.0, "the door stands well above your feet")
	var tg := BuildPieces.target(st, "b", feet, atan2(door.pos.x - feet.x, door.pos.z - feet.z))
	check_eq(str(tg.get("kind", "")), "door", "the door, not the foundation")


## Found by CI: a door whose foot stands nearly a foundation's full legs (2.75 m) above you.
## Looking up from the ground outside, E still finds the door; inside, a floor overhead is
## never taken for the wall in front of you.
func test_aiming_up_at_a_high_door_and_not_at_the_floor() -> void:
	var st := BuildPieces.new_state()
	var top := 10.0
	BuildPieces.restore(st, "fern", "foundation", Vector3(0, top, 0), 0.0, 2.5)
	var ax := BuildPieces.axes(0.0)
	var edge: Vector2 = -(ax[1] as Vector2) * 1.5
	BuildPieces.restore(st, "fern", "doorway", Vector3(edge.x, top, edge.y), 0.0)
	var door := BuildPieces.restore(st, "fern", "door", Vector3(edge.x, top, edge.y), 0.0)
	var far_wall: Vector2 = (ax[1] as Vector2) * 1.5
	var wall := BuildPieces.restore(st, "fern", "wall", Vector3(far_wall.x, top, far_wall.y), 0.0)
	BuildPieces.restore(st, "fern", "floor", Vector3(0, top + BuildPieces.WALL_H, 0), 0.0)
	var out: Vector2 = edge - (ax[1] as Vector2) * 1.0
	var feet := Vector3(out.x, top - 2.7, out.y)
	var to_door := atan2(edge.x - out.x, edge.y - out.y)
	check_eq(int(BuildPieces.target(st, "fern", feet, to_door).get("id", -1)), int(door.id), "the door from below")
	var inside := Vector3(far_wall.x, top, far_wall.y) - Vector3((ax[1] as Vector2).x, 0, (ax[1] as Vector2).y) * 1.0
	var to_wall := atan2(far_wall.x - inside.x, far_wall.y - inside.z)
	check_eq(int(BuildPieces.target(st, "fern", inside, to_wall).get("id", -1)), int(wall.id), "the wall inside, not the floor")


## Building 6: /raise siege, the bot test's breach. A walker bound to you rises outside your
## battered wall, walks into it on its way to you, beats it down and crumbles.
func test_a_siege_walker_breaks_through() -> void:
	WorldGen.reset()
	var d := _doors()
	var store := JsonStore.new()
	store.path = "user://test_build_siege_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	check_eq(srv.siege_command(1), "No wall of yours to lay siege to.", "nothing to besiege yet")
	for k in ["foundation", "wall", "doorway"]:
		check(srv.raise_command(1, k).begins_with("You raise a %s" % k), "raised a %s" % k)
	# Stand outside the doorway, the hut between you and the wall.
	var doorway: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "doorway")[0]
	var m := BuildPieces.middle(srv.pieces, doorway)
	var f: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "foundation")[0]
	var fc := BuildPieces.centre(BuildPieces.base_of(srv.pieces, "Fern"), f)
	var away := (Vector2(m.x, m.z) - fc).normalized()
	ch.x = m.x + away.x * 1.0
	ch.z = m.z + away.y * 1.0
	ch.y = Terrain.height(ch.x, ch.z)
	var reply: String = srv.siege_command(1)
	check(reply.begins_with("A Zombai rises outside your wall"), reply)
	var wall: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "wall")[0]
	check_eq(BuildPieces.hp_of(wall), BuildPieces.BASH_DAMAGE * 3.0, "three blows from breaking")
	var t := 100.0
	while t < 125.0 and srv.pieces.pieces.has(int(wall.id)):
		srv.test_now = t
		srv._tick_gloam(t)
		t += GameConfig.TICK_DT
	check(not srv.pieces.pieces.has(int(wall.id)), "the wall is broken (after %.1f s)" % (t - 100.0))
	check(t - 100.0 < 15.0, "in seconds")
	check_eq(srv.gloam.walkers.size(), 0, "and the siege walker crumbled")
	srv.free()
	_clear()


## Building 6's render budget: a camp at its cap (BuildPieces.MAX_PIECES, every piece a walled
## one) is one MultiMesh (one draw call, plus its shadow) and stays well inside the art bible's
## 600,000 triangles a frame (here: under a fifth of it, leaving the world the rest).
func test_a_full_camp_fits_the_render_budget() -> void:
	var pieces: Array = []
	var kinds := ["foundation", "wall", "doorway", "floor", "roof", "door", "wall", "wall"]
	for i in BuildPieces.MAX_PIECES:
		var k: String = kinds[i % kinds.size()]
		pieces.append({"id": i, "kind": k, "pos": Vector3(float(i % 20) * 3.0, 0.0, float(i / 20) * 3.0),
			"turn": 0.0, "legs": 1.0 if k == "foundation" else 0.0, "mine": false, "open": false, "hp": 0.5})
	var bp := BuiltPieces.new()
	var parts := bp.sync(pieces)
	var mesh := BuildPieceProps.mesh()
	var arrays := mesh.surface_get_arrays(0)
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tris := (idx.size() if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	var total := parts * tris
	check(parts <= BuildPieces.MAX_PIECES * BuildPieceProps.MAX_PARTS, "parts within the cap (%d)" % parts)
	check(total < 120000, "%d pieces draw %d triangles (budget a fifth of 600,000)" % [BuildPieces.MAX_PIECES, total])
	var drawn := bp.get_children().filter(func(c): return c is MultiMeshInstance3D and c.visible)
	check_eq(drawn.size(), 1, "one MultiMesh draws the whole camp")
	bp.free()
	BuildPieces.publish([])


## Found by the bot test: a walker broke the foundation a player stood on, and that tick's
## snapshot still showed them up on it while s2c_pieces had already taken it away. The tick a
## piece goes, everyone standing is settled again before the snapshot.
func test_the_snapshot_drops_you_when_your_floor_breaks() -> void:
	WorldGen.reset()
	var d := _doors()
	var store := JsonStore.new()
	store.path = "user://test_build_drop_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	check(srv.raise_command(1, "foundation").begins_with("You raise a foundation"), "a foundation")
	var f: Dictionary = srv.pieces.pieces.values()[0]
	var c := BuildPieces.centre(BuildPieces.base_of(srv.pieces, "Fern"), f)
	ch.x = c.x
	ch.z = c.y
	ch.y = float(f.y)
	srv._tick()
	check(absf(float(ch.y) - float(f.y)) < 0.01, "standing on it")
	# The tick's walkers break it after everyone has moved (a blow lands mid-tick).
	srv.bash_piece(int(f.id), 10000.0, "walker")
	check(not srv.pieces.pieces.has(int(f.id)), "broken")
	var e: Array = srv.snapshot_entries()
	check_eq(e.size(), 5, "one player in the snapshot")
	if e.size() == 5:
		check(absf(float(e[2]) - Terrain.height(float(e[1]), float(e[3]))) < 0.01, "on the ground in it (%.2f)" % float(e[2]))
	srv.free()
	_clear()
