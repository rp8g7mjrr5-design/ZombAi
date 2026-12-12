extends TestCase
## Gameplay: the flora's mossy boulders and lake-shore birches are solid (part 2 of the weekly
## review's "trees, boulders and the beach landmarks are solid"). Each one stops a traveller, a
## walker and an arrow (MoveSolids.flora_solids, from the shared FloraSpots roll the client
## draws); flowers, reeds and lily pads stay walk-through (palms: test_gameplay_solid_palms), and the flora itself is the
## same spot for spot. Puts the world back to Ashgrove.


## The first spot of `kind` standing clear of every other solid by `clear` metres on flat-ish
## ground (so a test walking at it from -x meets it and nothing else).
func _lone(kind: String, clear: float = 5.0) -> Dictionary:
	var others := MoveSolids.tree_solids() + MoveSolids.flora_solids()
	for sp in FloraSpots.spots():
		if str(sp.kind) != kind:
			continue
		var p: Vector3 = sp.pos
		var c := Vector2(p.x, p.z)
		var lonely := true
		for s in others:
			var d := (s.c as Vector2).distance_to(c)
			if d > 0.01 and d < clear:
				lonely = false
				break
		if not lonely:
			continue
		var flat := absf(Terrain.height(p.x - 4.0, p.z) - p.y) < 0.8 and absf(Terrain.height(p.x - 2.0, p.z) - p.y) < 0.5
		if flat and Terrain.height(p.x - 4.0, p.z) > Terrain.water_level():
			return sp
	return {}


func test_flora_parts_forwards_to_the_shared_roll() -> void:
	WorldGen.reset()
	var a := FloraParts.spots()
	var b := FloraSpots.spots()
	check(a.size() > 300, "Ashgrove keeps its flora (%d)" % a.size())
	check_eq(var_to_str(a), var_to_str(b), "FloraParts.spots is FloraSpots.spots, spot for spot")
	check_eq(FloraParts.BLOOMS.size(), FloraSpots.BLOOM_COUNT, "the roll picks from as many bloom colours as are drawn")
	check_eq(FloraParts.SEED_OFFSET, FloraSpots.SEED_OFFSET, "the same seed")


func test_boulders_and_birches_are_solid_and_the_rest_not() -> void:
	WorldGen.reset()
	var n := {"boulder": 0, "birch": 0}
	for sp in FloraSpots.spots():
		var box := MoveSolids.flora_box(sp)
		if n.has(str(sp.kind)):
			n[str(sp.kind)] += 1
			check(not box.is_empty(), "a %s is solid" % sp.kind)
		else:
			check(box.is_empty(), "a %s is walked through" % sp.kind)
	for k in ["flowers", "reeds", "lilies"]:
		check(MoveSolids.flora_box({"kind": k, "pos": Vector3.ZERO, "rot": 0.0, "scale": 1.0}).is_empty(), "%s are not solid" % k)
	check(n.boulder > 50 and n.birch > 50, "Ashgrove has boulders and birches (%d, %d)" % [n.boulder, n.birch])
	check_eq(MoveSolids.flora_solids().size(), n.boulder + n.birch, "one solid each")
	check(MoveSolids.all().size() >= MoveSolids.tree_solids().size() + n.boulder + n.birch + 1, "and they are in the solids every body walks round")


func test_a_boulder_is_as_big_as_drawn() -> void:
	var sp := {"kind": "boulder", "pos": Vector3(10, 2, 10), "rot": 0.0, "scale": 1.0, "tone": 0.2}
	var box := MoveSolids.flora_box(sp)
	var half: Vector2 = box.half
	# FloraParts.parts: a unit sphere squashed 1.9 x 1.2 x 1.6, so 0.95 by 0.8 half from above.
	check(half.x > 0.95 * 0.7 and half.x < 0.95, "as long as the rock (%.2f)" % half.x)
	check(half.y > 0.8 * 0.7 and half.y < 0.8, "and as deep (%.2f)" % half.y)
	var rock: Dictionary = FloraParts.parts(sp)[0]
	check_eq(str(rock.layer), "MossRocks", "the first part is the rock")
	var top := (rock.xform as Transform3D).origin.y + (rock.xform as Transform3D).basis.y.length() * 0.5
	check_near(float(box.y1), top, 0.01, "its top is the rock's top")
	check(float(box.y1) - 2.0 > MoveSolids.RUIN_MIN_TALL, "too tall to step over")
	var small := MoveSolids.flora_box({"kind": "boulder", "pos": Vector3(10, 2, 10), "rot": 0.0, "scale": 0.75})
	check(float(small.y1) - 2.0 > MoveSolids.RUIN_MIN_TALL, "even the smallest boulder (%.2f m)" % (float(small.y1) - 2.0))
	var turned := MoveSolids.flora_box({"kind": "boulder", "pos": Vector3(10, 2, 10), "rot": 0.9, "scale": 1.0})
	var rx: Vector3 = Basis(Vector3.UP, 0.9) * Vector3.RIGHT
	check((turned.ax as Vector2).distance_to(Vector2(rx.x, rx.z)) < 0.001, "turned the way it is drawn")


func test_you_stop_at_a_boulder_and_go_round_it() -> void:
	WorldGen.reset()
	var sp := _lone("boulder")
	check(not sp.is_empty(), "Ashgrove has a lone boulder on gentle ground")
	if sp.is_empty():
		return
	var b: Vector3 = sp.pos
	var box := MoveSolids.flora_box(sp)
	var p := Vector3(b.x - 4.0, Terrain.height(b.x - 4.0, b.z), b.z)
	var inside := 0
	for i in int(3.0 / GameConfig.TICK_DT):
		p = Movement.step(p, Vector2(1, 0), GameConfig.TICK_DT)
		if MoveSolids.overlaps(box, p):
			inside += 1
	check_eq(inside, 0, "walking straight at a boulder, you are never inside it")
	check(p.x < b.x or absf(p.z - b.z) > 0.6, "you go round it, not through it (%s vs %s)" % [p, b])
	var out := MoveSolids.push_out(b)
	check(not MoveSolids.overlaps(box, out), "a body inside a boulder is put outside it")
	check(MoveSolids.near(b).has(box), "a body by the boulder finds it in its cell")


func test_an_arrow_stops_at_a_boulder() -> void:
	WorldGen.reset()
	var sp := _lone("boulder")
	if sp.is_empty():
		return
	var b: Vector3 = sp.pos
	var from := Vector3(b.x - 6.0, Terrain.height(b.x - 6.0, b.z), b.z)
	var d := ArrowPath.stop(from, atan2(1.0, 0.0), 20.0)
	check(d < 6.0, "the arrow stops at the rock, not past it (%.2f)" % d)


func test_a_birch_stops_you() -> void:
	WorldGen.reset()
	var sp := _lone("birch", 3.0)
	check(not sp.is_empty(), "Ashgrove has a lone birch")
	if sp.is_empty():
		return
	var t: Vector3 = sp.pos
	var box := MoveSolids.flora_box(sp)
	var out := MoveSolids.push_out(t)
	check(not MoveSolids.overlaps(box, out), "a body inside a birch is put outside it")
	check(Vector2(out.x - t.x, out.z - t.z).length() > MoveSolids.BODY_RADIUS, "you stand off the bark (%.2f)" % Vector2(out.x - t.x, out.z - t.z).length())


func test_the_spawn_stays_free_on_the_island() -> void:
	WorldGen.configure(1126, 3000.0, 3)
	var n := MoveSolids.flora_solids().size()
	check(n > 500, "the island's flora stands hundreds of boulders and birches (%d)" % n)
	var isp := WorldGen.spawn_point()
	check(MoveSolids.push_out(isp).distance_to(isp) < 0.01, "nothing solid at the island's spawn")
	for l in WorldGen.landings():
		var p := Vector3(l.x, Terrain.height(l.x, l.y), l.y)
		check(MoveSolids.push_out(p).distance_to(p) < 0.01, "nor on a landing beach (%s)" % l)
	WorldGen.reset()
