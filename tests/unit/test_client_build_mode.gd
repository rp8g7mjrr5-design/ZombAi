extends TestCase
## Client: Building 3's build mode (BuildMode) and how built pieces are drawn (BuildPieceProps,
## BuiltPieces): the wheel goes round the pieces, you aim ahead the way you face, the ghost
## stands where the server will put it (or near it, red), the hint names the cost, every piece
## fits the ghost's MultiMesh, and a synced camp is one MultiMesh that publishes the solids.


func test_the_wheel_goes_round_the_pieces() -> void:
	check_eq(BuildMode.first_kind({}), "foundation", "it opens on a foundation")
	check_eq(BuildMode.step("foundation", 1), "wall", "next")
	check_eq(BuildMode.step("foundation", -1), "drum", "back wraps round")
	check_eq(BuildMode.step("drum", 1), "foundation", "forward wraps round")
	check(BuildMode.has_hammer({"hammer": 1}) and not BuildMode.has_hammer({}), "needs a hammer")


func test_you_aim_ahead_the_way_you_face() -> void:
	var a := BuildMode.aim(Vector3(10, 5, 20), 0.0, "foundation")
	check(a.distance_to(Vector2(10, 23.2)) < 0.001, "a foundation a whole cell ahead: %s" % a)
	var w := BuildMode.aim(Vector3(10, 5, 20), PI * 0.5, "wall")
	check(w.distance_to(Vector2(11.7, 20)) < 0.001, "a wall half a cell ahead, turned: %s" % w)


func test_the_ghost_stands_where_the_server_puts_it() -> void:
	WorldGen.reset()
	var p := Vector2(-34.0, 30.0)
	var bench := {"pos": Vector3(p.x + 6.0, 0.0, p.y)}
	var st := BuildPieces.new_state()
	var plan := BuildPieces.plan(st, "me", "foundation", p, 0.3, bench)
	plan.aim = p
	plan.yaw = 0.3
	var g := BuildMode.ghost_piece(plan, "foundation", st)
	if plan.ok:
		check(Vector2(g.pos.x, g.pos.z).distance_to(p) < 0.01, "a first foundation sits at the aim")
		check_near(float(g.turn), 0.3, 0.001, "turned your way")
	# A wall with nothing under it: still shown, on the ground at the aim, for the red ghost.
	var no := BuildPieces.plan(st, "me", "wall", p, 0.0, bench)
	no.aim = p
	no.yaw = 0.0
	check(not no.ok, "a wall needs a foundation")
	var gw := BuildMode.ghost_piece(no, "wall", st)
	check(absf(float(gw.pos.y) - Terrain.height(gw.pos.x, gw.pos.z)) < 0.01, "on the ground")
	check(Vector2(gw.pos.x, gw.pos.z).distance_to(p) <= BuildPieces.CELL, "near the aim")
	WorldGen.reset()


func test_the_hint_names_the_cost_and_why_not() -> void:
	var h := BuildMode.hint_text("roof", "")
	check(h.contains("3 pine wood") and h.contains("2 plant fibre") and h.contains("Left click"), h)
	check(BuildMode.hint_text("wall", "no_support").contains("Nothing to hold it up."), "why not")


func test_every_piece_fits_the_ghost() -> void:
	WorldGen.reset()
	for k in BuildPieces.KINDS:
		var parts := BuildPieceProps.parts({"kind": k, "pos": Vector3(-34, Terrain.height(-34, 30) + 0.3, 30), "turn": 0.5, "legs": 0.3})
		check(parts.size() > 0 and parts.size() <= BuildPieceProps.MAX_PARTS, "%s: %d boxes" % [k, parts.size()])
	# A deep-legged foundation still fits (one post a corner).
	var deep := BuildPieceProps.parts({"kind": "foundation", "pos": Vector3(-34, Terrain.height(-34, 30) + 2.4, 30), "turn": 0.0, "legs": 2.4})
	check(deep.size() <= BuildPieceProps.MAX_PARTS, "deep legs fit")
	WorldGen.reset()


func test_a_camp_is_one_multimesh_and_publishes_the_solids() -> void:
	var node := BuiltPieces.new()
	node.setup()
	var pieces := [
		{"id": 1, "kind": "foundation", "pos": Vector3(0, 1, 0), "turn": 0.0, "legs": 0.3, "mine": true},
		{"id": 2, "kind": "wall", "pos": Vector3(0, 1, 1.5), "turn": 0.0, "legs": 0.0, "mine": true},
	]
	var boxes := node.sync(pieces)
	check(boxes > 2, "drawn as boxes")
	check_eq(BuildPieces.placed.size(), 2, "published")
	check_eq(node.count(), 2, "counted")
	var mmis := node.find_children("*", "MultiMeshInstance3D", false, false)
	check_eq(mmis.size(), 3, "the camp, the ghost and the splinters, nothing else")
	check_eq(mmis.filter(func(m): return m.visible).size(), 1, "only the camp draws while nothing is hit or aimed")
	node.show_ghost(pieces[1], false)
	check(node.ghost_visible(), "the ghost shows")
	node.hide_ghost()
	check(not node.ghost_visible(), "and goes")
	node.sync([])
	check(BuildPieces.placed.is_empty(), "cleared")
	node.free()


func test_your_own_pieces_make_your_grid() -> void:
	WorldGen.reset()
	var p := Vector2(-34.0, 30.0)
	var bench := {"pos": Vector3(p.x + 6.0, 0.0, p.y)}
	var st := BuildPieces.new_state()
	var r := BuildPieces.plan(st, "Fern", "foundation", p, 0.4, bench)
	if not r.ok:
		WorldGen.reset()
		return # not a spot for one on this map; the server test covers the round trip
	BuildPieces.add(st, r)
	var mine := BuildPieces.mine_state(BuildPieces.from_wire(BuildPieces.to_wire(st, "fern")))
	var base := BuildPieces.base_of(mine, "me")
	check(not base.is_empty() and (base.origin as Vector2).distance_to(p) < 0.01, "your base, from the wire")
	check(BuildPieces.mine_state(BuildPieces.from_wire(BuildPieces.to_wire(st, "ash"))).pieces.is_empty(), "nobody else's")
	WorldGen.reset()


## A door or gate that opens or shuts in a new list creaks there (Sfx.door_swing): short,
## quiet, faded; the list remembers which stood open.
func test_a_door_creaks_when_it_swings() -> void:
	for opening in [true, false]:
		var w := Sfx.door_swing(opening)
		var n := w.data.size() / 2
		check(float(n) / Sfx.RATE <= Sfx.DOOR_LENGTH + 0.01, "short (opening %s)" % opening)
		var peak := 0
		for i in n:
			peak = maxi(peak, absi(w.data.decode_s16(i * 2)))
		check(peak > 1500 and peak <= int(0.4 * 32767.0), "heard, but soft (opening %s, peak %d)" % [opening, peak])
		check(absi(w.data.decode_s16((n - 1) * 2)) < 200, "faded at the end")
	var node := BuiltPieces.new()
	node.setup()
	var door := {"id": 3, "kind": "door", "pos": Vector3(0, 1, 1.5), "turn": 0.0, "legs": 0.0, "mine": true, "open": false}
	node.sync([door])
	check_eq(node.doors_heard(), 1, "the door is heard")
	var open := door.duplicate()
	open.open = true
	node.sync([open]) # out of the tree: nothing plays, nothing breaks
	node.sync([])
	check_eq(node.doors_heard(), 0, "gone with the list")
	node.free()
	BuildPieces.publish([])


## A chest whose floor went comes down in the next list lower: it lands with a thud there. A
## gate's creak is the lower, heavier one.
func test_a_dropped_chest_lands_and_a_gate_creaks_low() -> void:
	var node := BuiltPieces.new()
	node.setup()
	var chest := {"id": 5, "kind": "chest", "pos": Vector3(0, 2.0, 0), "turn": 0.0, "legs": 0.0, "mine": true}
	node.sync([chest])
	check_eq(node.landed, 0, "the first list: nothing fell")
	var down := chest.duplicate()
	down.pos = Vector3(0, 1.0, 0)
	node.sync([down])
	check_eq(node.landed, 1, "a metre lower: it came down")
	var nudge := down.duplicate()
	nudge.pos = Vector3(0, 0.9, 0)
	node.sync([nudge])
	check_eq(node.landed, 0, "a hair lower is no fall")
	node.free()
	BuildPieces.publish([])
	var door := Sfx.door_swing(true)
	var gate := Sfx.door_swing(true, true)
	check_eq(gate.data.size(), door.data.size(), "as long as a door's")
	check(gate.data != door.data, "but its own sound")
