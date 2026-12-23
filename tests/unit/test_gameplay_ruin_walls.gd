extends TestCase
## Gameplay: the ruins' walls are solid (playtest, 2026-12-11: "i can walk through this little
## town"). MoveSolids makes every ruin part that stands in the way a solid, from the very parts
## the client draws (RuinParts, shared, so the server and the client's prediction agree): you
## stop at a cottage's wall, go in by its door, an arrow stops at it, and every loot spot in a
## ruin can still be reached on foot. Puts the world back to Ashgrove.

const SEED := 1126
const GEN := 4
const LootWalk := preload("res://tests/unit/loot_walk.gd")
const BEACH_OUT := 25.0 ## metres from a beach spot that count as away from its wreck or shack


func _island() -> void:
	WorldGen.configure(SEED, 3000.0, GEN)


func _walk(from: Vector3, dir: Vector2, seconds: float) -> Vector3:
	var p := from
	for i in int(seconds / GameConfig.TICK_DT):
		p = Movement.step(p, dir, GameConfig.TICK_DT)
	return p


## [ruin, cottage piece] for the first whole-roofed cottage in a village (its walls stand full).
func _cottage() -> Array:
	for r in Ruins.all():
		if r.kind != "abandoned_village":
			continue
		for piece in RuinLayout.plan(r).pieces:
			if piece.piece == "cottage" and piece.roof == "whole":
				return [r, piece]
	return []


## A point in the cottage's own frame (x along its front, z out of its front) on the ground.
func _at(c: Array, x: float, z: float) -> Vector3:
	var piece: Dictionary = c[1]
	return RuinLayout.to_world(c[0], (piece.pos as Vector2) + Vector2(x, z).rotated(-float(piece.rot)))


## The flat world direction of the cottage's own `local` direction.
func _dir(c: Array, local: Vector2) -> Vector2:
	var r: Dictionary = c[0]
	return local.rotated(-float(c[1].rot)).rotated(-float(r.get("rot", 0.0))).normalized()


## How far in front of the cottage's front wall (its local z) a world point is.
func _local_z(c: Array, p: Vector3) -> float:
	var o := _at(c, 0.0, 0.0)
	return Vector2(p.x - o.x, p.z - o.z).dot(_dir(c, Vector2(0.0, 1.0)))


func test_only_an_island_with_ruins_has_ruin_walls() -> void:
	WorldGen.reset()
	check(MoveSolids.ruin_solids().is_empty(), "Ashgrove has no ruins, so no ruin walls")
	_island()
	var n := MoveSolids.ruin_solids().size()
	check(n > 1000, "an island's ruins stand thousands of walls, posts and crates (%d)" % n)
	check(MoveSolids.all().size() >= n + 1, "and they are in the solids every body walks round")
	WorldGen.reset()
	check(MoveSolids.ruin_solids().is_empty(), "back on Ashgrove they are gone")


func test_the_walls_are_the_parts_the_client_draws() -> void:
	_island()
	var r: Dictionary = _cottage()[0]
	var drawn := RuinKit.parts(r) # the client's, in its colours
	var laid := RuinParts.parts(r) # the server's
	check_eq(laid.size(), drawn.size(), "as many parts")
	var same := true
	for i in mini(laid.size(), drawn.size()):
		if laid[i].name != drawn[i].name or laid[i].xform != drawn[i].xform:
			same = false
	check(same, "each in the same place, the same shape")
	var kept := 0
	for part in drawn:
		if not MoveSolids.ruin_part_box(part).is_empty():
			kept += 1
	check(kept > 20, "a village's cottages, well and chapel stand in the way (%d)" % kept)
	for part in drawn:
		if str(part.name) in RuinParts.FLAT_PARTS or str(part.name).begins_with("body_"):
			check(MoveSolids.ruin_part_box(part).is_empty(), "%s lies on the ground: stepped over" % part.name)
	WorldGen.reset()


func test_you_stop_at_a_cottage_wall_and_go_in_by_its_door() -> void:
	_island()
	var c := _cottage()
	check(not c.is_empty(), "the island has a village with a roofed cottage")
	if c.is_empty():
		return
	var piece: Dictionary = c[1]
	var hz: float = (piece.size as Vector2).y * 0.5
	var hx: float = (piece.size as Vector2).x * 0.5
	var door_x: float = piece.door_x
	var in_dir := _dir(c, Vector2(0.0, -1.0))
	# Head on at the front wall, well away from the door: you stop outside it.
	var wall_x := door_x - 1.4 if door_x - 1.4 > -hx + 0.8 else door_x + 1.4
	var end := _walk(_at(c, wall_x, hz + 2.5), in_dir, 3.0)
	check(_local_z(c, end) > hz - 0.05, "you stop at the front wall (%.2f m out, its face at %.2f)" % [_local_z(c, end), hz])
	# In at the door: you are inside.
	var inside := _walk(_at(c, door_x, hz + 2.5), in_dir, 2.0)
	check(_local_z(c, inside) < hz - 0.8, "through the doorway you are inside (%.2f m, the front wall at %.2f)" % [_local_z(c, inside), hz])
	# And out through the back wall you can't go.
	var back := _walk(inside, in_dir, 3.0)
	check(_local_z(c, back) > -hz + 0.5, "the back wall stops you (%.2f m, the wall at %.2f)" % [_local_z(c, back), -hz])
	# A walker too (the Zombai walk round walls the same way).
	var w := _at(c, wall_x, hz + 1.0)
	for i in int(2.0 / GameConfig.TICK_DT):
		var at := w + Vector3(in_dir.x, 0.0, in_dir.y) * 1.2 * GameConfig.TICK_DT
		w = MoveSolids.settle(at, w.y, MoveSolids.WALKER_RADIUS)
	check(_local_z(c, w) > hz - 0.05, "a walker stops at the wall as well (%.2f m)" % _local_z(c, w))
	WorldGen.reset()


func test_an_arrow_stops_at_a_cottage_wall() -> void:
	_island()
	var c := _cottage()
	if c.is_empty():
		return
	var piece: Dictionary = c[1]
	var hz: float = (piece.size as Vector2).y * 0.5
	var hx: float = (piece.size as Vector2).x * 0.5
	var door_x: float = piece.door_x
	var wall_x := door_x - 1.4 if door_x - 1.4 > -hx + 0.8 else door_x + 1.4
	var from := _at(c, wall_x, hz + 6.0)
	var d := _dir(c, Vector2(0.0, -1.0))
	var stop := ArrowPath.stop(from, atan2(d.x, d.y), 20.0)
	check(stop < 6.5, "the arrow stops at the wall about 6 m off, not 20 m on (%.2f m)" % stop)
	WorldGen.reset()


## Every log hut's door, on the island players know: the lintel over it hangs at 1.66 m, lower
## than a body is tall, and used to stop you dead in the open doorway of every one of them.
func test_you_walk_in_at_every_log_huts_door() -> void:
	_island()
	var huts := 0
	var shut: Array = []
	for r in Ruins.all():
		if not RuinLayout.has_plan(str(r.kind)):
			continue
		for piece in RuinLayout.plan(r).pieces:
			if piece.piece != "hut":
				continue
			huts += 1
			var c := [r, piece]
			var hz: float = (piece.size as Vector2).y * 0.5
			var inside := _walk(_at(c, piece.door_x, hz + 1.5), _dir(c, Vector2(0.0, -1.0)), 1.0)
			if _local_z(c, inside) > hz - 0.8:
				shut.append("%s at %s" % [r.kind, str(r.pos)])
	check(huts >= 10, "the island has log huts to walk into (%d)" % huts)
	check(shut.is_empty(), "you walk in at every hut's door: %s" % str(shut))
	WorldGen.reset()


func test_you_duck_under_a_lintel_but_not_under_a_low_beam() -> void:
	WorldGen.reset()
	var beam := func(foot: float) -> Dictionary:
		var p := Vector3(20.0, 0.0, 20.0)
		p.y = Terrain.height(p.x, p.z) + foot + 0.13
		return {"name": "hut_log", "layer": "RuinRound", "xform": Transform3D(Basis.from_scale(Vector3(3.0, 0.26, 0.26)), p)}
	check(MoveSolids.ruin_part_box(beam.call(1.66)).is_empty(), "a hut's lintel: duck under it")
	check(not MoveSolids.ruin_part_box(beam.call(1.2)).is_empty(), "a beam at your chest still stops you")


## Every loot spot of every ruin and landing beach can be walked to from outside and searched
## with no wall between (loot_walk.gd). The live island at its full size.
func test_every_loot_spot_can_be_walked_to() -> void:
	_island()
	check(Ruins.all().any(func(r): return r.kind == "market_town"), "the island has a town to check")
	var bad := LootWalk.unreachable(Ruins.all())
	for s in BeachGen.loot_spots():
		if not LootWalk.new(s.pos, BEACH_OUT).can_reach(s.pos):
			bad.append("beach %s at %s" % [s.kind, str(s.pos)])
	check(bad.is_empty(), "every loot spot is in reach of somewhere you can walk to: %s" % str(bad))
	WorldGen.reset()


## The walk itself can tell: a crate boxed in on all four sides is out of reach, and one gap in
## the wall a body fits through (at an angle to the grid) lets you in.
func test_the_loot_walk_knows_a_closed_room_from_an_open_door() -> void:
	WorldGen.reset()
	var at := Vector2(30.0, 30.0)
	for gap in [0.0, 0.78]:
		var room: Array = []
		var turn := 0.4
		for i in 4:
			var ax := Vector2.from_angle(turn + PI * 0.5 * i)
			var out := ax.orthogonal()
			var c := at + out * 3.0
			if i > 0 or gap == 0.0:
				room.append(_box(c, ax, 3.1))
			else:
				for side in [-1.0, 1.0]:
					room.append(_box(c + ax * side * (3.1 + gap * 0.5) * 0.5, ax, (3.1 - gap * 0.5) * 0.5))
		MoveSolids.reset_world()
		MoveSolids.ensure()
		for s in room:
			MoveSolids._file(MoveSolids._grid, s, MoveSolids.CELL)
		var spot := Vector3(at.x, Terrain.height(at.x, at.y), at.y)
		check_eq(LootWalk.new(spot, 8.0).can_reach(spot), gap > 0.0, "a %.2f m gap" % gap)
	MoveSolids.reset_world()
	WorldGen.reset()


func _box(c: Vector2, ax: Vector2, half_long: float) -> Dictionary:
	var y := Terrain.height(c.x, c.y)
	return {"c": c, "ax": ax, "half": Vector2(half_long, 0.1), "y0": y - 1.0, "y1": y + 2.5, "top": false}
