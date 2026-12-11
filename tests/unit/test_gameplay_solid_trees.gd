extends TestCase
## Gameplay: the scatter forest's trees are solid (weekly review 2026-12-11, after the owner's
## "i can walk through this little town"). Every ash, pine and drowned snag has a trunk that
## stops a traveller, a walker and an arrow (MoveSolids.tree_solids, from the shared
## ForestScatter roll the client draws); the knee-high rocks are still stepped over, and the
## forest itself is the same tree for tree. Puts the world back to Ashgrove.


func _walk(from: Vector3, dir: Vector2, seconds: float) -> Vector3:
	var p := from
	for i in int(seconds / GameConfig.TICK_DT):
		p = Movement.step(p, dir, GameConfig.TICK_DT)
	return p


## The first tree of the scatter whose trunk stands clear of every other solid by `clear` metres
## on flat-ish ground (so a test walking at it meets this trunk and nothing else).
func _lone_tree(clear: float = 4.0) -> Dictionary:
	for it in ForestScatter.scatter():
		if not str(it.kind) in ["ash", "pine"]:
			continue
		var p: Vector3 = it.pos
		var lonely := true
		for it2 in ForestScatter.scatter():
			var q: Vector3 = it2.pos
			if q != p and Vector2(q.x - p.x, q.z - p.z).length() < clear:
				lonely = false
				break
		if lonely and absf(Terrain.height(p.x - 3.0, p.z) - Terrain.height(p.x, p.z)) < 0.6:
			return it
	return {}


func test_props_forwards_to_the_shared_roll() -> void:
	WorldGen.reset()
	var a := Props.scatter()
	var b := ForestScatter.scatter()
	check_eq(a.size(), b.size(), "Props.scatter is ForestScatter.scatter")
	check(a.size() > 1000, "Ashgrove keeps its forest (%d)" % a.size())
	check_eq(var_to_str(a), var_to_str(b), "the same forest, tree for tree")
	check_eq(Props.NODE_CLEARANCE, ForestScatter.NODE_CLEARANCE, "the same clearances")


func test_every_tree_has_a_trunk_and_rocks_none() -> void:
	WorldGen.reset()
	var trees := 0
	var rocks := 0
	for it in ForestScatter.scatter():
		var box := MoveSolids.tree_box(it)
		if str(it.kind) == "rock":
			rocks += 1
			check(box.is_empty(), "a knee-high rock is stepped over")
		else:
			trees += 1
			check(not box.is_empty(), "a %s has a trunk" % it.kind)
	check(rocks > 0 and trees > 0, "Ashgrove has both (%d trees, %d rocks)" % [trees, rocks])
	check_eq(MoveSolids.tree_solids().size(), trees, "one trunk per tree")
	check(MoveSolids.all().size() >= trees + 1, "and the trunks are in the solids every body walks round")


func test_a_trunk_is_as_thick_as_drawn() -> void:
	var ash := MoveSolids.tree_box({"pos": Vector3(10, 2, 10), "scale": 1.0, "kind": "ash", "rot": 0.7})
	var hx: float = (ash.half as Vector2).x
	# WorldBuilder.scatter_meshes: a six-sided trunk 0.36 m round at its foot. The box sits between
	# the six sides' flats (0.31 m) and corners (0.36 m), so you brush the bark.
	check(hx >= 0.36 * cos(PI / 6.0) * 0.95 and hx <= 0.36, "an ash's trunk box %.2f m half" % hx)
	check_near(float(ash.y1) - 2.0, 2.4, 0.001, "as tall as the trunk")
	var big := MoveSolids.tree_box({"pos": Vector3(10, 2, 10), "scale": 1.4, "kind": "pine", "rot": 0.0})
	check_near((big.half as Vector2).x, hx * 1.4, 0.001, "a bigger tree, a thicker trunk")
	var snag := MoveSolids.tree_box({"pos": Vector3(10, 2, 10), "scale": 1.0, "kind": "snag", "rot": 0.0})
	check((snag.half as Vector2).x < hx and float(snag.y1) - 2.0 > 2.4, "a snag is thinner and taller")


func test_you_stop_at_a_trunk_and_slide_round_it() -> void:
	WorldGen.reset()
	var it := _lone_tree()
	check(not it.is_empty(), "Ashgrove has a lone tree on gentle ground")
	if it.is_empty():
		return
	var t: Vector3 = it.pos
	var from := Vector3(t.x - 4.0, Terrain.height(t.x - 4.0, t.z), t.z)
	var box := MoveSolids.tree_box(it)
	var p := from
	var inside := 0
	for i in int(3.0 / GameConfig.TICK_DT):
		p = Movement.step(p, Vector2(1, 0), GameConfig.TICK_DT)
		if MoveSolids.overlaps(box, p):
			inside += 1
	check_eq(inside, 0, "walking straight at the trunk, you are never inside it")
	# A trunk is a turned square: dead on you either stop at it or are turned off your line round it.
	check(p.x < t.x or absf(p.z - t.z) > 0.5, "you go round the trunk, not through it (%s vs %s)" % [p, t])
	# Off-centre, you slide round it and carry on.
	var off := Vector3(t.x - 4.0, 0.0, t.z + 0.25)
	off.y = Terrain.height(off.x, off.z)
	var q := _walk(off, Vector2(1, 0), 4.0)
	check(q.x > t.x + 1.0, "a glancing walk slides round the trunk and goes on (%.2f)" % (q.x - t.x))
	# Standing where the trunk is puts you outside it.
	var out := MoveSolids.push_out(Vector3(t.x, t.y, t.z))
	check(not MoveSolids.overlaps(box, out), "a body inside a trunk is put outside it")


func test_an_arrow_stops_at_a_trunk() -> void:
	WorldGen.reset()
	var it := _lone_tree()
	if it.is_empty():
		return
	var t: Vector3 = it.pos
	var from := Vector3(t.x - 6.0, Terrain.height(t.x - 6.0, t.z), t.z)
	var yaw := atan2(1.0, 0.0) # facing +x
	var d := ArrowPath.stop(from, yaw, 20.0)
	check(d < 6.0 and d > 5.0, "the arrow stops at the bark, about 5.7 m off (%.2f)" % d)


func test_the_spawn_stays_free() -> void:
	WorldGen.reset()
	var sp := WorldGen.spawn_point()
	check(MoveSolids.push_out(sp).distance_to(sp) < 0.01, "no trunk at Ashgrove's spawn")
	WorldGen.configure(1126, 3000.0, 3)
	var n := MoveSolids.tree_solids().size()
	check(n > 3000, "the island's forest stands thousands of trunks (%d)" % n)
	var isp := WorldGen.spawn_point()
	check(MoveSolids.push_out(isp).distance_to(isp) < 0.01, "no trunk at the island's spawn")
	WorldGen.reset()
